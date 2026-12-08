import Foundation
import SwiftUI
import UIKit

// MARK: - Family Mode View Model
/// Manages state and data for Family mode
@MainActor
class FamilyModeViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var familyMembers: [FamilyMemberActivity] = []
    @Published var challenges: [FamilyChallenge] = []
    @Published var pendingInvites: [FamilyInvite] = []
    @Published var showInviteModal: Bool = false
    @Published var showInviteAcceptance: Bool = false
    @Published var showCreateChallengeModal: Bool = false
    @Published var pendingInvite: FamilyInvite?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    /// When true, CloudKit sync is skipped (set after leaving family to prevent re-download)
    private var skipCloudSync: Bool = false
    
    // MARK: - Dependencies
    private let familyService = FamilyModeService.shared
    private let cloudSyncService = CloudSyncService.shared
    private let qrCodeService = QRCodeService.shared
    private let sharingService = FamilySharingService.shared
    
    // Cached managers to avoid redundant instantiation (they load data from UserDefaults in init)
    private lazy var focusBlockManager = FocusBlockManager()
    private lazy var recoveryTrackingService = RecoveryTrackingService()
    
    /// Stored observer tokens so they can be removed in deinit
    private var activityObserver: NSObjectProtocol?
    private var syncCompletedObserver: NSObjectProtocol?
    private var syncNeededObserver: NSObjectProtocol?
    private var appForegroundObserver: NSObjectProtocol?
    
    /// Fallback periodic sync while Family view is visible
    private var periodicSyncTask: Task<Void, Never>?
    private var isFamilyViewVisible = false
    private var lastSyncRequestAt: Date?
    
    // MARK: - Initialization
    init() {
        // Clean up any duplicate invites before loading
        familyService.cleanupDuplicateInvites()
        // Don't call loadFamilyData() here - let the view control when to load
        setupCloudKitSync()
        
        // Listen for activity updates to recalculate challenges
        activityObserver = NotificationCenter.default.addObserver(
            forName: .familyMemberActivityUpdated,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.recalculateAllChallenges()
            }
        }
        
        // Reload from local storage after push-triggered sync completes
        syncCompletedObserver = NotificationCenter.default.addObserver(
            forName: .familyDataSyncCompleted,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, !self.skipCloudSync else { return }
                let members = self.familyService.getFamilyMembers()
                let challenges = self.familyService.getChallenges()
                let invites = self.familyService.getInvites().filter { $0.status == .pending }
                self.familyMembers = members
                self.challenges = challenges
                self.pendingInvites = invites
                self.lastSyncRequestAt = Date()
                self.recalculateAllChallenges()
            }
        }
        
        // Request sync when family notifications indicate new remote data
        syncNeededObserver = NotificationCenter.default.addObserver(
            forName: .familyDataSyncNeeded,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.triggerSyncIfNeeded(trigger: "notification", minimumInterval: 5)
            }
        }
        
        // Catch up after app comes back to foreground
        appForegroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.triggerSyncIfNeeded(trigger: "foreground", minimumInterval: 30)
            }
        }
    }
    
    deinit {
        periodicSyncTask?.cancel()
        periodicSyncTask = nil
        if let observer = activityObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = syncCompletedObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = syncNeededObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = appForegroundObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    // MARK: - CloudKit Setup
    
    private func setupCloudKitSync() {
        // Set up CloudKit subscriptions on first launch
        Task {
            do {
                try await cloudSyncService.setupSubscriptions()
            } catch {
                AppLogger.error("[FamilyMode] Failed to set up CloudKit subscriptions: \(error)", category: .general)
            }
        }
    }
    
    // MARK: - Family Members
    
    /// Family tab became visible.
    func handleFamilyViewAppeared() {
        isFamilyViewVisible = true
        startPeriodicSync()
        
        if familyMembers.isEmpty {
            loadFamilyData()
        } else {
            recalculateAllChallenges()
            Task { @MainActor in
                await triggerSyncIfNeeded(trigger: "viewAppear", minimumInterval: 60)
            }
        }
    }
    
    /// Family tab became hidden.
    func handleFamilyViewDisappeared() {
        isFamilyViewVisible = false
        stopPeriodicSync()
    }
    
    /// Load all family data (with CloudKit sync)
    func loadFamilyData() {
        // Load local data immediately and update current user metrics
        // CloudKit sync happens AFTER current user data is updated (inside loadLocalDataImmediately)
        loadLocalDataImmediately()
    }
    
    /// Load local data immediately without waiting for CloudKit
    private func loadLocalDataImmediately() {
        // Clean up duplicates before loading
        var members = familyService.getFamilyMembers()
        // Ensure cleanup is applied
        members = familyService.cleanupDuplicateMembers(members)
        
        let challenges = familyService.getChallenges()
        let invites = familyService.getInvites().filter { $0.status == .pending }
        
        AppLogger.info("[FamilyMode] loadLocalDataImmediately - Found \(members.count) members (after cleanup), \(challenges.count) challenges", category: .general)
        
        // Debug: Log member data
        for member in members {
            AppLogger.info("[FamilyMode] Member: \(member.name) - water: \(member.waterCount)ml, meals: \(member.mealCount), exercise: \(member.exerciseMinutes)min, sleep: \(member.sleepHours)h", category: .general)
        }
        
        // Show local data immediately
        self.familyMembers = members
        self.pendingInvites = invites
        self.isLoading = false
        
        // DON'T calculate progress here - member data might have zeros
        // Just show challenges as-is for now (they'll be recalculated after member data is updated)
        self.challenges = challenges
        AppLogger.info("[FamilyMode] Set challenges to UI (before recalculation) - count: \(challenges.count)", category: .general)
        
        // Debug: Log initial challenge progress values
        for challenge in challenges {
            AppLogger.info("[FamilyMode] Challenge '\(challenge.title)': progress=\(challenge.progress), progressPercentage=\(challenge.progressPercentage)%, target=\(challenge.targetValue), participants=\(challenge.participants)", category: .general)
        }
        
        // Update current user data in background (non-blocking)
        Task {
            let today = Calendar.current.startOfDay(for: Date())
            let dayData = await SoloModeDataService.shared.getDayData(for: today)
            
            // Parallelize all async operations
            async let exerciseMinutes = getExerciseMinutes(for: today)
            async let sleepHours = getSleepHours(for: today)
            async let lightMinutes = getLightMinutes(for: today)
            async let movementMinutes = getMovementMinutes(for: today)
            async let focusMinutes = getFocusMinutes(for: today)
            async let recoveryMinutes = getRecoveryMinutes(for: today)
            async let coffeeCount = getCoffeeCount(for: today)
            
            let (ex, sl, li, mo, fo, re, co) = await (exerciseMinutes, sleepHours, lightMinutes, movementMinutes, focusMinutes, recoveryMinutes, coffeeCount)
            
            AppLogger.info("[FamilyMode] Updated member metrics - exercise: \(ex)min, sleep: \(sl)h, water: \(dayData.waterCount)ml, meals: \(dayData.mealCount), coffee: \(co)", category: .general)
            
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let sleepTime = UserPreferencesManager.shared.sleepTime
            
            if let currentUserIndex = members.firstIndex(where: { $0.isCurrentUser }) {
                // Update existing current user in-place
                members[currentUserIndex].energyCurve = dayData.energyData
                members[currentUserIndex].activities = dayData.actions
                members[currentUserIndex].totalActivities = dayData.actions.count
                members[currentUserIndex].waterCount = dayData.waterCount
                members[currentUserIndex].mealCount = dayData.mealCount
                members[currentUserIndex].workoutCount = dayData.workoutCount
                members[currentUserIndex].exerciseMinutes = ex
                members[currentUserIndex].sleepHours = sl
                members[currentUserIndex].lightMinutes = li
                members[currentUserIndex].movementMinutes = mo
                members[currentUserIndex].focusMinutes = fo
                members[currentUserIndex].recoveryMinutes = re
                members[currentUserIndex].coffeeCount = co
                members[currentUserIndex].wakeTime = wakeTime
                members[currentUserIndex].sleepTime = sleepTime
                members[currentUserIndex].timeZoneIdentifier = TimeZone.current.identifier
                
                familyService.saveFamilyMembers(members)
            } else {
                // Create current user if doesn't exist
                let currentUserId = UserPreferencesManager.shared.userId
                let currentUserName = UserPreferencesManager.shared.userName.isEmpty ? "You" : UserPreferencesManager.shared.userName
                
                let currentUser = FamilyMemberActivity(
                    id: currentUserId,
                    name: currentUserName,
                    avatar: "👤",
                    email: nil,
                    relationship: "You",
                    isCurrentUser: true,
                    energyCurve: dayData.energyData,
                    activities: dayData.actions,
                    totalActivities: dayData.actions.count,
                    waterCount: dayData.waterCount,
                    mealCount: dayData.mealCount,
                    workoutCount: dayData.workoutCount,
                    exerciseMinutes: ex,
                    sleepHours: sl,
                    lightMinutes: li,
                    movementMinutes: mo,
                    focusMinutes: fo,
                    recoveryMinutes: re,
                    coffeeCount: co,
                    wakeTime: wakeTime,
                    sleepTime: sleepTime,
                    needsNudge: nil,
                    colorName: "blue",
                    timeZoneIdentifier: TimeZone.current.identifier
                )
                members.insert(currentUser, at: 0)
                familyService.addFamilyMember(currentUser)
            }
            
            await MainActor.run {
                AppLogger.info("[FamilyMode] Updating familyMembers with \(members.count) members (after async data load)", category: .general)
                self.familyMembers = members
                
                // Debug: Log updated member data
                for member in members {
                    AppLogger.info("[FamilyMode] Updated Member: \(member.name) - water: \(member.waterCount)ml, meals: \(member.mealCount), exercise: \(member.exerciseMinutes)min, sleep: \(member.sleepHours)h", category: .general)
                }
                
                // Recalculate challenges again with updated member data
                AppLogger.info("[FamilyMode] Calling recalculateAllChallenges() with \(members.count) members", category: .general)
                self.recalculateAllChallenges()
            }
            
            // Now that current user data is saved locally, sync with CloudKit
            // This ensures CloudKit gets the latest current user metrics
            await syncInBackground(trigger: "postLocalUpdate")
        }
    }
    
    /// Sync with CloudKit in background with timeout
    private func syncInBackground(trigger: String) async {
        // Skip sync if user just left the family (prevents re-downloading cleared data)
        guard !skipCloudSync else {
            AppLogger.info("[FamilyMode] Skipping CloudKit sync (skipCloudSync is set)", category: .general)
            return
        }
        
        do {
            try await withTimeout(seconds: 15) {
                try await self.cloudSyncService.syncFamilyData(trigger: trigger)
            }
            
            // Don't reload if leave happened during sync
            guard !skipCloudSync else {
                AppLogger.info("[FamilyMode] Skipping post-sync reload (user left family during sync)", category: .general)
                return
            }
            
            // Reload local state after sync (remote members may have updated data)
            await MainActor.run {
                let members = familyService.getFamilyMembers()
                let challenges = familyService.getChallenges()
                let invites = familyService.getInvites().filter { $0.status == .pending }
                
                self.familyMembers = members
                self.challenges = challenges
                self.pendingInvites = invites
                
                AppLogger.info("[FamilyMode] Post-sync update (\(trigger)): \(members.count) members, \(challenges.count) challenges, \(invites.count) pending invites", category: .general)
                
                // Recalculate challenges with potentially updated remote member data
                self.recalculateAllChallenges()
            }
        } catch {
            // Silently fail - local data is already shown
            AppLogger.warning("[FamilyMode] Background sync failed (\(trigger)): \(error)", category: .general)
        }
    }
    
    private func triggerSyncIfNeeded(trigger: String, minimumInterval: TimeInterval) async {
        guard !skipCloudSync else { return }
        guard isFamilyViewVisible else { return }
        guard !cloudSyncService.isSyncing else { return }
        
        let now = Date()
        if let requestedAt = lastSyncRequestAt, now.timeIntervalSince(requestedAt) < minimumInterval {
            return
        }
        if let lastCloudSync = cloudSyncService.lastSyncDate, now.timeIntervalSince(lastCloudSync) < minimumInterval {
            return
        }
        
        lastSyncRequestAt = now
        await syncInBackground(trigger: trigger)
    }
    
    private func startPeriodicSync() {
        guard periodicSyncTask == nil else { return }
        
        periodicSyncTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 180_000_000_000) // 3 minutes
                guard let self = self else { return }
                await self.triggerSyncIfNeeded(trigger: "periodic", minimumInterval: 120)
            }
        }
    }
    
    private func stopPeriodicSync() {
        periodicSyncTask?.cancel()
        periodicSyncTask = nil
    }
    
    /// Timeout helper for async operations
    private func withTimeout<T>(seconds: TimeInterval, operation: @escaping () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask {
                try await operation()
            }
            
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                throw TimeoutError()
            }
            
            guard let result = try await group.next() else {
                throw TimeoutError()
            }
            
            group.cancelAll()
            return result
        }
    }
    
    private struct TimeoutError: Error {}
    
    /// Manually sync with CloudKit
    func syncWithCloud() async {
        isLoading = true
        await syncInBackground(trigger: "manualRefresh")
        isLoading = false
    }
    
    /// Invite a new family member
    /// Returns the created invite with token for sharing
    @discardableResult
    func inviteMember(email: String, name: String, relationship: String) -> FamilyInvite? {
        // Normalize email to lowercase for consistency
        let normalizedEmail = email.lowercased().trimmingCharacters(in: .whitespaces)
        
        // Proactive check: Prevent creating invite for your own email
        if let currentUserEmail = UserPreferencesManager.shared.userEmail,
           normalizedEmail == currentUserEmail.lowercased() {
            AppLogger.warning("[FamilyModeViewModel] Attempted to create self-invite for email: \(normalizedEmail)", category: .general)
            errorMessage = "You cannot invite yourself"
            return nil
        }
        
        // Create invite record
        let currentUserId = UserPreferencesManager.shared.userId
        let currentUserName = UserPreferencesManager.shared.userName.isEmpty ? "Someone" : UserPreferencesManager.shared.userName

        let invite = FamilyInvite(
            inviterId: currentUserId,
            inviterName: currentUserName,
            inviteeEmail: normalizedEmail,  // Store normalized email
            inviteeName: name,
            relationship: relationship
        )

        // Store invite locally (will sync to CloudKit later)
        familyService.createInvite(invite)

        // Ensure family zone exists and attach the CKShare URL to this invite.
        Task {
            do {
                if !FamilyZoneManager.shared.hasFamilyZone() {
                    _ = try await FamilyZoneManager.shared.createFamilyZone()
                }

                // Force-refresh and mirror current user's snapshot into the shared zone.
                await familyService.refreshCurrentUserSnapshotAndMirror(force: true)

                if let shareURL = FamilyZoneManager.shared.getShareURL() {
                    let updatedInvite = FamilyInvite(
                        id: invite.id,
                        inviterId: invite.inviterId,
                        inviterName: invite.inviterName,
                        inviteeEmail: invite.inviteeEmail,
                        inviteeName: invite.inviteeName,
                        relationship: invite.relationship,
                        status: .pending,
                        createdAt: invite.createdAt,
                        respondedAt: nil,
                        inviteToken: invite.inviteToken,
                        shareURLString: shareURL.absoluteString
                    )
                    familyService.updateInvite(updatedInvite)
                }
            } catch {
                AppLogger.warning("[FamilyModeViewModel] Failed to create/attach family zone share URL: \(error)", category: .general)
            }
        }

        // Don't create member until invite is accepted
        // This fixes the premature member creation issue

        // Return invite for sharing
        return invite
    }
    
    /// Accept a family invite
    func acceptInvite(_ invite: FamilyInvite) async {
        // Re-enable CloudKit sync (user is joining/re-joining a family)
        skipCloudSync = false
        
        // Update invite status
        let updatedInvite = FamilyInvite(
            id: invite.id,
            inviterId: invite.inviterId,
            inviterName: invite.inviterName,
            inviteeEmail: invite.inviteeEmail,
            inviteeName: invite.inviteeName,
            relationship: invite.relationship,
            status: .accepted,
            createdAt: invite.createdAt,
            respondedAt: Date(),
            inviteToken: invite.inviteToken,
            shareURLString: invite.shareURLString
        )

        familyService.updateInvite(updatedInvite)

        // Accept the CKShare-protected family zone before we rely on zone-backed sync.
        if !FamilyZoneManager.shared.hasFamilyZone(),
           let shareURLString = invite.shareURLString,
           let shareURL = URL(string: shareURLString) {
            do {
                try await FamilyZoneManager.shared.acceptShare(from: shareURL)
            } catch {
                AppLogger.warning("[FamilyModeViewModel] Failed to accept family zone share: \(error)", category: .general)
            }
        }

        // Now create the family member upon acceptance
        var energyPoints: [EnergyPoint] = []
        for hour in 0..<24 {
            energyPoints.append(EnergyPoint(hour: hour, energy: 50.0))
        }

        let colors = ["blue", "purple", "pink", "green", "orange", "red", "cyan"]
        let colorName = colors[familyMembers.count % colors.count]

        // Prevent creating current user as a member (from self-invites)
        let currentUserId = UserPreferencesManager.shared.userId
        if invite.inviterId == currentUserId {
            AppLogger.warning("[FamilyMode] Attempted to accept invite from self, skipping member creation", category: .general)
        } else {
            let inviterMember = FamilyMemberActivity(
                id: invite.inviterId,
                name: invite.inviterName,
                avatar: "👤",
                email: nil, // Will be populated from CloudKit
                relationship: invite.relationship,
                isCurrentUser: false,
                energyCurve: energyPoints,
                activities: [],
                totalActivities: 0,
                waterCount: 0,
                mealCount: 0,
                workoutCount: 0,
                exerciseMinutes: 0,
                sleepHours: 0.0,
                lightMinutes: 0,
                movementMinutes: 0,
                focusMinutes: 0,
                recoveryMinutes: 0,
                coffeeCount: 0,
                wakeTime: nil,
                sleepTime: nil,
                colorName: colorName
            )

            familyService.addFamilyMember(inviterMember)
        }
        
        // Build the joiner's current-user record and write it to the shared zone
        // so the inviter's zone subscription fires and they can discover this user.
        Task {
            let currentUserId = UserPreferencesManager.shared.userId
            var currentUser = familyMembers.first(where: { $0.isCurrentUser })
            
            if currentUser == nil {
                let today = Calendar.current.startOfDay(for: Date())
                let dayData = await SoloModeDataService.shared.getDayData(for: today)
                
                async let exerciseMinutes = getExerciseMinutes(for: today)
                async let sleepHours = getSleepHours(for: today)
                async let lightMinutes = getLightMinutes(for: today)
                async let movementMinutes = getMovementMinutes(for: today)
                async let focusMinutes = getFocusMinutes(for: today)
                async let recoveryMinutes = getRecoveryMinutes(for: today)
                async let coffeeCount = getCoffeeCount(for: today)
                
                let (ex, sl, li, mo, fo, re, co) = await (exerciseMinutes, sleepHours, lightMinutes, movementMinutes, focusMinutes, recoveryMinutes, coffeeCount)
                
                currentUser = FamilyMemberActivity(
                    id: currentUserId,
                    name: UserPreferencesManager.shared.userName.isEmpty ? "You" : UserPreferencesManager.shared.userName,
                    avatar: "👤",
                    email: nil,
                    relationship: "You",
                    isCurrentUser: true,
                    energyCurve: dayData.energyData,
                    activities: dayData.actions,
                    totalActivities: dayData.actions.count,
                    waterCount: dayData.waterCount,
                    mealCount: dayData.mealCount,
                    workoutCount: dayData.workoutCount,
                    exerciseMinutes: ex,
                    sleepHours: sl,
                    lightMinutes: li,
                    movementMinutes: mo,
                    focusMinutes: fo,
                    recoveryMinutes: re,
                    coffeeCount: co,
                    wakeTime: UserPreferencesManager.shared.wakeTime,
                    sleepTime: UserPreferencesManager.shared.sleepTime,
                    needsNudge: nil,
                    colorName: "blue",
                    timeZoneIdentifier: TimeZone.current.identifier
                )
                
                if let user = currentUser {
                    familyService.addFamilyMember(user)
                }
            }
            
            // Write the joiner's own SharedFamilyMember record to the shared zone
            // so the inviter's zone subscription fires and they discover this user.
            if let user = currentUser {
                do {
                    try await CloudKitService.shared.saveFamilyZoneMember(user)
                    AppLogger.info("[FamilyMode] Wrote joiner's SharedFamilyMember to family zone", category: .general)
                } catch {
                    AppLogger.warning("[FamilyMode] Failed to write joiner's SharedFamilyMember to zone: \(error)", category: .general)
                }
            }
        }
        
        loadFamilyData()
    }
    
    /// Decline a family invite
    func declineInvite(_ invite: FamilyInvite) async {
        // Update invite status
        let updatedInvite = FamilyInvite(
            id: invite.id,
            inviterId: invite.inviterId,
            inviterName: invite.inviterName,
            inviteeEmail: invite.inviteeEmail,
            inviteeName: invite.inviteeName,
            relationship: invite.relationship,
            status: .declined,
            createdAt: invite.createdAt,
            respondedAt: Date(),
            inviteToken: invite.inviteToken,
            shareURLString: invite.shareURLString
        )
        
        familyService.updateInvite(updatedInvite)
    }
    
    /// Fetch invite by token (for deep linking)
    func fetchInviteByToken(_ token: String) -> FamilyInvite? {
        return familyService.getInviteByToken(token)
    }
    
    /// Handle invite token from deep link or notification
    func handleInviteToken(_ token: String) {
        AppLogger.info("[FamilyModeViewModel] Handling invite token: \(token)", category: .general)

        // First try to get from local storage
        if let invite = familyService.getInviteByToken(token) {
            AppLogger.info("[FamilyModeViewModel] Found invite locally", category: .general)

            // Check if this is a self-invite (user scanning their own QR code)
            // Compare both userId AND email for robustness
            let currentUserId = UserPreferencesManager.shared.userId
            let isOwnInvite = invite.inviterId == currentUserId
            let isOwnEmail: Bool = {
                if let currentUserEmail = UserPreferencesManager.shared.userEmail,
                   !currentUserEmail.isEmpty {
                    return invite.inviteeEmail.lowercased() == currentUserEmail.lowercased()
                }
                return false
            }()
            
            if isOwnInvite || isOwnEmail {
                AppLogger.warning("[FamilyModeViewModel] Self-invite detected - user trying to invite themselves (userId match: \(isOwnInvite), email match: \(isOwnEmail))", category: .general)
                DeepLinkManager.shared.handleInviteFetchFailure(
                    NSError(domain: "InviteError", code: 400, userInfo: [NSLocalizedDescriptionKey: "You cannot invite yourself"])
                )
                return
            }

            AppLogger.info("[FamilyModeViewModel] Valid invite found, showing acceptance", category: .general)
            DeepLinkManager.shared.handleInviteFetchSuccess(invite)
            pendingInvite = invite
            AppLogger.info("[FamilyModeViewModel] Setting showInviteAcceptance = true", category: .general)
            showInviteAcceptance = true
            AppLogger.info("[FamilyModeViewModel] showInviteAcceptance is now: \(showInviteAcceptance)", category: .general)
            return
        }

        AppLogger.info("[FamilyModeViewModel] Invite not found locally, fetching from CloudKit", category: .general)

        // If not found locally, sync invites first, then try CloudKit lookup
        Task {
            // First, try syncing invites to ensure we have the latest data
            do {
                try await cloudSyncService.syncInvites()
                AppLogger.info("[FamilyModeViewModel] Synced invites, checking local storage again", category: .general)
                
                // Check local storage again after sync
                if let invite = familyService.getInviteByToken(token) {
                    await MainActor.run {
                        AppLogger.info("[FamilyModeViewModel] Found invite locally after sync", category: .general)
                        
                        // Check if this is a self-invite
                        if self.isSelfInvite(invite) {
                            DeepLinkManager.shared.handleInviteFetchFailure(
                                NSError(domain: "InviteError", code: 400, userInfo: [NSLocalizedDescriptionKey: "You cannot invite yourself"])
                            )
                            return
                        }
                        
                        AppLogger.info("[FamilyModeViewModel] Valid invite found after sync, showing acceptance", category: .general)
                        DeepLinkManager.shared.handleInviteFetchSuccess(invite)
                        pendingInvite = invite
                        showInviteAcceptance = true
                        // Update pending invites list
                        self.pendingInvites = familyService.getInvites().filter { $0.status == .pending }
                    }
                    return
                }
            } catch {
                AppLogger.warning("[FamilyModeViewModel] Failed to sync invites: \(error), continuing with direct CloudKit lookup", category: .general)
            }
            
            // If still not found after sync, try direct CloudKit lookup
            do {
                if let invite = try await CloudKitService.shared.fetchInviteByToken(token) {
                    await MainActor.run {
                        AppLogger.info("[FamilyModeViewModel] Found invite in CloudKit (direct lookup)", category: .general)
                        
                        // Save invite locally for future lookups (update if exists, create if new)
                        let existingInvites = familyService.getInvites()
                        if existingInvites.contains(where: { $0.id == invite.id }) {
                            familyService.updateInvite(invite)
                            AppLogger.info("[FamilyModeViewModel] Updated existing invite in local storage", category: .general)
                        } else {
                            familyService.createInvite(invite)
                            AppLogger.info("[FamilyModeViewModel] Saved new invite to local storage", category: .general)
                        }

                        // Check if this is a self-invite
                        if self.isSelfInvite(invite) {
                            DeepLinkManager.shared.handleInviteFetchFailure(
                                NSError(domain: "InviteError", code: 400, userInfo: [NSLocalizedDescriptionKey: "You cannot invite yourself"])
                            )
                            return
                        }

                        AppLogger.info("[FamilyModeViewModel] Valid invite from CloudKit, showing acceptance", category: .general)
                        DeepLinkManager.shared.handleInviteFetchSuccess(invite)
                        pendingInvite = invite
                        AppLogger.info("[FamilyModeViewModel] Setting showInviteAcceptance = true (CloudKit)", category: .general)
                        showInviteAcceptance = true
                        AppLogger.info("[FamilyModeViewModel] showInviteAcceptance is now: \(showInviteAcceptance)", category: .general)
                        // Update pending invites list
                        self.pendingInvites = familyService.getInvites().filter { $0.status == .pending }
                    }
                } else {
                    await MainActor.run {
                        AppLogger.warning("[FamilyModeViewModel] Invite not found in CloudKit", category: .general)
                        DeepLinkManager.shared.handleInviteFetchFailure(
                            NSError(domain: "InviteError", code: 404, userInfo: [NSLocalizedDescriptionKey: "Invite not found"])
                        )
                    }
                }
            } catch {
                await MainActor.run {
                    AppLogger.error("[FamilyModeViewModel] Error fetching invite from CloudKit: \(error)", category: .general)
                    DeepLinkManager.shared.handleInviteFetchFailure(error)
                }
                AppLogger.error("[FamilyMode] Failed to fetch invite from CloudKit: \(error)", category: .general)
            }
        }
    }
    
    /// Send a nudge to a family member
    @Published var nudgeConfirmationMessage: String?
    
    func sendNudge(to memberId: String, type: HealthActionType) {
        let memberName = familyMembers.first(where: { $0.id == memberId })?.name ?? "member"
        familyService.sendNudge(to: memberId, type: type)
        nudgeConfirmationMessage = "Nudge sent to \(memberName)!"
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.nudgeConfirmationMessage = nil
        }
        
        loadFamilyData()
    }
    
    /// Remove a family member
    func removeFamilyMember(memberId: String) {
        familyService.removeFamilyMember(memberId: memberId)
        loadFamilyData()
    }
    
    /// Leave the family (remove current user from family)
    func leaveFamily() {
        // Prevent CloudKit sync from re-downloading family data
        skipCloudSync = true
        
        // Use the dedicated leave method that properly clears all data
        // and removes current user from CloudKit
        familyService.leaveFamilyCompletely()
        
        // Update ViewModel state directly - do NOT call loadFamilyData()
        // because that triggers a CloudKit sync which would re-download everything
        let freshCurrentUser = familyService.getFamilyMembers() // Returns just [currentUser] after leave
        self.familyMembers = freshCurrentUser
        self.challenges = []
        self.pendingInvites = []
        
        AppLogger.info("[FamilyMode] Current user left the family - UI cleared (\(freshCurrentUser.count) members)", category: .general)
    }
    
    // MARK: - Challenges
    
    /// Create a new family challenge
    func createChallenge(
        title: String,
        description: String,
        emoji: String,
        challengeType: ChallengeType,
        targetValue: Int,
        targetType: ChallengeTargetType? = nil,
        participants: [String],
        endDate: Date
    ) {
        let resolvedTargetType = targetType ?? (challengeType.isStreakType ? .streak : .count)
        
        let newChallenge = FamilyChallenge(
            title: title,
            description: description,
            emoji: emoji,
            challengeType: challengeType,
            targetValue: targetValue,
            targetType: resolvedTargetType,
            progress: 0.0,
            progressPercentage: 0,
            participants: participants,
            endDate: endDate
        )
        
        AppLogger.info("[FamilyMode] Creating challenge '\(title)' with 0% initial progress", category: .general)
        
        familyService.createChallenge(newChallenge)
        loadFamilyData() // This will recalculate all challenges (but new one stays at 0% until next update)
    }
    
    /// Recalculate progress for all challenges based on current member activities
    func recalculateAllChallenges() {
        AppLogger.info("[FamilyMode] recalculateAllChallenges() called - familyMembers.count: \(familyMembers.count), challenges.count: \(challenges.count)", category: .general)
        
        let calculator = ChallengeProgressCalculator.shared
        
        // Get fresh challenges from service to ensure we only recalculate existing ones
        // This prevents trying to update challenges that were just deleted
        var localChallenges = familyService.getChallenges()
        AppLogger.info("[FamilyMode] Got \(localChallenges.count) challenges from service", category: .general)
        
        // Filter out expired challenges and mark them as complete
        let now = Date()
        let expiredChallenges = localChallenges.filter { $0.endDate < now }
        if !expiredChallenges.isEmpty {
            AppLogger.info("[FamilyMode] Found \(expiredChallenges.count) expired challenges, archiving them", category: .general)
            for expired in expiredChallenges {
                familyService.removeChallenge(challengeId: expired.id)
            }
            localChallenges = localChallenges.filter { $0.endDate >= now }
        }
        
        var updatedChallenges: [FamilyChallenge] = []
        
        for challenge in localChallenges {
            AppLogger.info("[FamilyMode] Calculating progress for challenge: \(challenge.title) (type: \(challenge.challengeType.rawValue), target: \(challenge.targetValue), participants: \(challenge.participants.count))", category: .general)
            
            // Debug: Log participating members
            let participatingMembers = familyMembers.filter { challenge.participants.contains($0.id) }
            AppLogger.info("[FamilyMode] Participating members for \(challenge.title): \(participatingMembers.map { "\($0.name) (id:\($0.id), water:\($0.waterCount), exercise:\($0.exerciseMinutes))" }.joined(separator: ", "))", category: .general)
            AppLogger.info("[FamilyMode] Challenge participant IDs: \(challenge.participants), Available member IDs: \(familyMembers.map { $0.id })", category: .general)
            
            let updated = calculator.calculateProgress(
                for: challenge,
                members: familyMembers
            )
            
            AppLogger.info("[FamilyMode] Calculated progress for \(challenge.title): \(updated.progressPercentage)% (progress: \(updated.progress), target: \(challenge.targetValue))", category: .general)
            
            updatedChallenges.append(updated)
            
            // Update in service (this saves to UserDefaults and CloudKit)
            familyService.updateChallengeProgress(
                challengeId: challenge.id,
                progress: updated.progress
            )
        }
        
        // Update the published property to trigger UI refresh
        AppLogger.info("[FamilyMode] Setting challenges to UI (after recalculation) - count: \(updatedChallenges.count)", category: .general)
        
        // Debug: Log final challenge progress values
        for challenge in updatedChallenges {
            AppLogger.info("[FamilyMode] Final challenge '\(challenge.title)': progress=\(challenge.progress), progressPercentage=\(challenge.progressPercentage)%, target=\(challenge.targetValue)", category: .general)
        }
        
        challenges = updatedChallenges
        AppLogger.info("[FamilyMode] Challenges array updated in ViewModel", category: .general)
    }
    
    /// Update challenge progress
    func updateChallengeProgress(challengeId: String, progress: Double) {
        familyService.updateChallengeProgress(challengeId: challengeId, progress: progress)
        loadFamilyData()
    }
    
    /// Remove a challenge
    func removeChallenge(challengeId: String) {
        familyService.removeChallenge(challengeId: challengeId)
        loadFamilyData()
    }
    
    /// Delete a challenge
    func deleteChallenge(_ challenge: FamilyChallenge) {
        // familyService.removeChallenge already handles family-zone deletion
        // and writes a tombstone so sync won't re-add it.
        familyService.removeChallenge(challengeId: challenge.id)
        challenges.removeAll { $0.id == challenge.id }
    }
    
    /// Clear all family members (except current user)
    func clearAllFamilyMembers() {
        familyService.clearAllFamilyMembers()
        loadFamilyData()
    }
    
    /// Clear all challenges
    func clearAllChallenges() {
        familyService.clearAllChallenges()
        loadFamilyData()
    }
    
    // MARK: - Modal Management
    
    func presentInviteModal() {
        showInviteModal = true
    }
    
    func dismissInviteModal() {
        showInviteModal = false
    }

    // MARK: - Simplified Invite (No email/name required)
    
    // MARK: - Direct Invite (no stored record needed)
    
    /// Current user's ID and name for invite URLs
    var currentUserId: String { UserPreferencesManager.shared.userId }
    var currentUserName: String {
        UserPreferencesManager.shared.userName.isEmpty ? "You" : UserPreferencesManager.shared.userName
    }
    
    /// Create a CloudKit invite record and return its opaque token for use in QR/share URLs.
    func prepareInvite() async throws -> String {
        let shareURLString = FamilyZoneManager.shared.getShareURL()?.absoluteString
        let invite = FamilyInvite(
            inviterId: currentUserId,
            inviterName: currentUserName,
            inviteeEmail: "",
            relationship: "Family",
            shareURLString: shareURLString
        )
        try await CloudKitService.shared.createInvite(invite)
        return invite.inviteToken
    }

    /// Generate QR code image for an invite token
    func generateInviteQRCode(token: String) -> UIImage? {
        return qrCodeService.generateInviteQRCode(token: token)
    }

    /// Get the invite URL string for a given token
    func getInviteURL(token: String) -> String {
        return qrCodeService.createTokenInviteURL(token: token)
    }

    /// Create shareable content (message + QR image) for a given token
    func createShareableContent(token: String) -> [Any] {
        let qrImage = generateInviteQRCode(token: token)
        let inviteURL = getInviteURL(token: token)
        let message = """
        \(currentUserName) invited you to join their family on CircadianOptimizer!

        Open this link in the app: \(inviteURL)

        Or scan the QR code with your camera or in-app scanner.
        """
        var items: [Any] = [message]
        if let img = qrImage { items.append(img) }
        return items
    }
    
    /// Handle a direct join request (from new URL format: circadianoptimizer://join?id=...&name=...)
    /// Creates a transient FamilyInvite in memory and shows the acceptance sheet — nothing stored.
    func handleDirectJoinRequest(inviterId: String, inviterName: String, shareURLString: String? = nil) {
        let currentUserId = UserPreferencesManager.shared.userId
        
        // Self-invite check
        if inviterId == currentUserId {
            AppLogger.warning("[FamilyMode] Self-invite detected via direct join", category: .general)
            DeepLinkManager.shared.handleInviteFetchFailure(
                NSError(domain: "InviteError", code: 400, userInfo: [NSLocalizedDescriptionKey: "You cannot invite yourself"])
            )
            return
        }
        
        // Check if this person is already a family member
        if familyMembers.contains(where: { $0.id == inviterId }) {
            AppLogger.info("[FamilyMode] \(inviterName) is already a family member", category: .general)
            DeepLinkManager.shared.handleInviteFetchFailure(
                NSError(domain: "InviteError", code: 409, userInfo: [NSLocalizedDescriptionKey: "\(inviterName) is already in your family"])
            )
            return
        }
        
        // Create a transient invite object (not stored anywhere)
        let invite = FamilyInvite(
            inviterId: inviterId,
            inviterName: inviterName,
            inviteeEmail: "",
            inviteeName: nil,
            relationship: "Family",
            shareURLString: shareURLString
        )
        
        AppLogger.info("[FamilyMode] Showing join request from \(inviterName)", category: .general)
        DeepLinkManager.shared.handleInviteFetchSuccess(invite)
        pendingInvite = invite
        showInviteAcceptance = true
    }

    // MARK: - Legacy Invite Helpers (for pending invites sheet)
    
    /// Create shareable content for an existing FamilyInvite (legacy pending invites)
    func createShareableContent(for invite: FamilyInvite) -> [Any] {
        let qrImage = qrCodeService.generateQRCode(for: invite)
        let url = qrCodeService.getCustomSchemeURL(for: invite)
        let message = "\(invite.inviterName) invited you to join their family on CircadianOptimizer!\n\nOpen this link: \(url)"
        var items: [Any] = [message]
        if let img = qrImage { items.append(img) }
        return items
    }
    
    // MARK: - Pending Invite Management

    /// Cancel a pending invite — removes locally and deletes from CloudKit
    func cancelInvite(_ invite: FamilyInvite) {
        // 1. Mark as declined locally (immediate UI update)
        let cancelledInvite = FamilyInvite(
            id: invite.id,
            inviterId: invite.inviterId,
            inviterName: invite.inviterName,
            inviteeEmail: invite.inviteeEmail,
            inviteeName: invite.inviteeName,
            relationship: invite.relationship,
            status: .declined,
            createdAt: invite.createdAt,
            respondedAt: Date(),
            inviteToken: invite.inviteToken,
            shareURLString: invite.shareURLString
        )
        familyService.updateInvite(cancelledInvite)
        
        // 2. Immediately remove from the published pending list (no need to wait for full reload)
        pendingInvites.removeAll { $0.id == invite.id }
        
        // 3. Delete from CloudKit so it doesn't come back after reinstall
        Task {
            do {
                try await CloudKitService.shared.deleteInvite(token: invite.inviteToken)
                AppLogger.info("[FamilyMode] Cancelled invite deleted from CloudKit (token: \(invite.inviteToken))", category: .general)
            } catch {
                AppLogger.warning("[FamilyMode] Failed to delete cancelled invite from CloudKit: \(error)", category: .general)
            }
            // Also remove from local storage entirely now that it's gone from cloud
            familyService.removeInvite(inviteId: invite.id)
        }
    }
    
    // MARK: - Self-Invite Detection
    
    /// Check if an invite is a self-invite (user trying to invite themselves)
    /// Compares both userId and email for robustness
    private func isSelfInvite(_ invite: FamilyInvite) -> Bool {
        let currentUserId = UserPreferencesManager.shared.userId
        let isOwnInvite = invite.inviterId == currentUserId
        let isOwnEmail: Bool = {
            if let currentUserEmail = UserPreferencesManager.shared.userEmail,
               !currentUserEmail.isEmpty {
                return invite.inviteeEmail.lowercased() == currentUserEmail.lowercased()
            }
            return false
        }()
        
        if isOwnInvite || isOwnEmail {
            AppLogger.warning("[FamilyModeViewModel] Self-invite detected (userId match: \(isOwnInvite), email match: \(isOwnEmail))", category: .general)
            return true
        }
        return false
    }
    
    // MARK: - Helper Methods for Metrics
    
    /// Get exercise minutes for a specific day
    private func getExerciseMinutes(for date: Date) async -> Int {
        let dayStart = Calendar.current.startOfDay(for: date)
        let dayEnd = Calendar.current.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        
        let sessions = ExerciseTrackingManager.shared.exerciseSessions.filter { session in
            session.startDate >= dayStart && session.startDate < dayEnd
        }
        
        return sessions.reduce(0) { $0 + $1.durationMinutes }
    }
    
    /// Get sleep hours for a specific day
    private func getSleepHours(for date: Date) async -> Double {
        // Get actual sleep data from HealthKit
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        
        // Try to get from HealthKitManager's daily sleep data
        let healthKitManager = HealthKitManager.shared
        if let sleepRecord = healthKitManager.dailySleepData.first(where: { record in
            calendar.isDate(record.date, inSameDayAs: dayStart)
        }) {
            let hours = sleepRecord.duration / 3600.0
            AppLogger.info("[FamilyMode] getSleepHours: Found HealthKit data - \(String(format: "%.2f", hours))h for \(dayStart)", category: .general)
            return hours
        }
        
        // Fallback to UserPreferencesManager
        let hours = UserPreferencesManager.shared.hoursOfSleep
        AppLogger.info("[FamilyMode] getSleepHours: Using preference - \(String(format: "%.2f", hours))h for \(dayStart)", category: .general)
        return hours
    }
    
    /// Get light exposure minutes for a specific day
    /// Currently returns 0 - light exposure tracking requires ambient light sensor or manual logging.
    /// Placeholder for future implementation when light sensor API becomes available.
    private func getLightMinutes(for date: Date) async -> Int {
        // Light exposure tracking is not yet supported by HealthKit or device sensors.
        // Future options:
        // 1. Manual "went outside" logging from user
        // 2. Location-based estimation (outdoors = light exposure)
        // 3. Screen Time API integration (inverse: less screen = more light)
        return 0
    }
    
    /// Get post-meal movement minutes for a specific day
    /// Currently returns 0 - requires correlating meal times with step/movement data.
    /// Placeholder for future HealthKit walking data correlation.
    private func getMovementMinutes(for date: Date) async -> Int {
        // Post-meal movement tracking requires:
        // 1. Correlating meal timestamps with HealthKit step data
        // 2. Detecting walking activity within 30min of meals
        // Future: Use HealthKit CMPedometer or HKQuantityType.stepCount
        return 0
    }
    
    /// Get focus minutes for a specific day
    private func getFocusMinutes(for date: Date) async -> Int {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        
        var totalMinutes = 0
        
        // Get from FocusBlockManager (excluding exercise and recovery, which are tracked separately)
        let todayFocusBlocks = focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: dayStart) &&
            block.type != .exercise &&
            block.type != .recovery
        }
        
        for block in todayFocusBlocks {
            // Use actualDuration if available (completed early/late), otherwise use planned duration
            let blockMinutes = Int((block.actualDuration ?? block.duration) / 60)
            totalMinutes += blockMinutes
        }
        
        AppLogger.info("[FamilyMode] getFocusMinutes: \(totalMinutes)min for \(dayStart)", category: .general)
        return totalMinutes
    }
    
    /// Get recovery minutes for a specific day
    private func getRecoveryMinutes(for date: Date) async -> Int {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        
        var totalMinutes = 0
        
        // Get from RecoveryTrackingService
        let recoverySessions = recoveryTrackingService.recoveryHistory
            .filter { session in
                guard let startTime = session.actualStartTime ?? session.respondedAt else { return false }
                return startTime >= dayStart && startTime < dayEnd &&
                       (session.userResponse == .started || session.userResponse == .completed)
            }
        
        for session in recoverySessions {
            if let actualDuration = session.actualDuration {
                totalMinutes += Int(actualDuration / 60.0)
            } else if let startTime = session.actualStartTime ?? session.respondedAt,
                      let completedAt = session.completedAt {
                let duration = completedAt.timeIntervalSince(startTime)
                totalMinutes += Int(duration / 60.0)
            } else {
                totalMinutes += 20 // Default 20 min
            }
        }
        
        // Add recovery from FocusBlocks
        let recoveryBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= dayStart && block.startTime < dayEnd && block.type == .recovery
        }
        
        for block in recoveryBlocks {
            let duration = (block.actualDuration ?? block.duration) / 60.0
            totalMinutes += Int(duration)
        }
        
        AppLogger.info("[FamilyMode] getRecoveryMinutes: \(totalMinutes)min for \(dayStart)", category: .general)
        return totalMinutes
    }
    
    /// Get coffee count for a specific day
    private func getCoffeeCount(for date: Date) async -> Int {
        return CoffeeManager.shared.getCoffeeLogs(for: date).count
    }

    /// Resend an invite (updates timestamp)
    func resendInvite(_ invite: FamilyInvite) {
        let updatedInvite = FamilyInvite(
            id: invite.id,
            inviterId: invite.inviterId,
            inviterName: invite.inviterName,
            inviteeEmail: invite.inviteeEmail,
            inviteeName: invite.inviteeName,
            relationship: invite.relationship,
            status: .pending,
            createdAt: Date(), // Update timestamp
            respondedAt: nil,
            inviteToken: invite.inviteToken,
            shareURLString: invite.shareURLString
        )

        familyService.updateInvite(updatedInvite)
        loadFamilyData() // Refresh with updated timestamp
    }
}

