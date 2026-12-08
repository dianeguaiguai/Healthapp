import SwiftUI
import UserNotifications

// MARK: - Debug Menu View
/// Temporary debug menu for Phase 1 testing
/// Remove this file after Phase 1 validation is complete
struct DebugMenuView: View {
    @ObservedObject private var featureFlags = PermissionFeatureFlags.shared
    @State private var inspectionResult: String = ""
    @State private var showInspectionResult = false
    @State private var publicDBPurgeResult: String?
    @State private var isPurgingPublicDB = false

    var body: some View {
        NavigationView {
            List {
                Section("Energy System Status") {
                    HStack {
                        Text("🔬 Scientific Energy System")
                        Spacer()
                        Text("ENABLED")
                            .foregroundColor(.green)
                            .fontWeight(.semibold)
                    }
                    
                    Text("Scientific system uses interference model (Borbély) instead of additive modifiers")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("Scientific system is now hardcoded for all users")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Section("Onboarding Testing") {
                    Button("🔄 Reset Onboarding") {
                        resetOnboarding()
                    }
                    .foregroundColor(.orange)
                    
                    Button("🧪 Test Onboarding with Scientific System") {
                        testOnboardingWithScientificSystem()
                    }
                    .foregroundColor(.blue)
                    
                    Text("Enable scientific system above, then reset onboarding to test")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Section("Permission System Controls") {
                    Toggle("Enable New Permission System", isOn: $featureFlags.useNewPermissionSystem)
                        .onChange(of: featureFlags.useNewPermissionSystem) { _, enabled in
                            AppLogger.info("[DEBUG] New permission system \(enabled ? "enabled" : "disabled")", category: .permissions)
                        }

                    Toggle("Enable Permission Gate", isOn: $featureFlags.enablePermissionGate)
                        .onChange(of: featureFlags.enablePermissionGate) { _, enabled in
                            AppLogger.info("[DEBUG] Permission gate \(enabled ? "enabled" : "disabled")", category: .permissions)
                        }

                    HStack {
                        Text("Rollout %:")
                        Spacer()
                        Text("\(featureFlags.rolloutPercentage)%")
                            .foregroundColor(.secondary)
                    }

                    Button("🚨 Emergency Rollback") {
                        featureFlags.rollbackAllFlags()
                        AppLogger.warning("[DEBUG] Emergency rollback executed", category: .permissions)
                    }
                    .foregroundColor(.red)
                }

                Section("Energy Debugging") {
                    Button("🔍 Clear Historical Scores & Show Calculations") {
                        clearHistoricalScoresForDebugging()
                    }
                    .foregroundColor(.purple)

                    Text("Clears stored historical scores to trigger detailed Scientific calculation logging on next chart view")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Button("📊 Inspect Wednesday's Data") {
                        inspectWednesdaysData()
                    }
                    .foregroundColor(.blue)
                    
                    Text("Logs Wednesday's energy scores and actions to console for alignment debugging")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if !inspectionResult.isEmpty {
                        Button("📋 View Last Inspection Result") {
                            showInspectionResult = true
                        }
                        .foregroundColor(.green)
                    }
                    
                    Button("Log Today's CloudKit Actions") {
                        logTodaysCloudKitActions()
                    }
                    Button("Log Today's Focus Blocks") {
                        logTodaysFocusBlocks()
                    }
                }
                
                Section("CloudKit Maintenance") {
                    Button("🧹 Cleanup Duplicate Records") {
                        cleanupDuplicateRecords()
                    }
                    .foregroundColor(.orange)
                    
                    Text("Removes duplicate health actions from CloudKit. Groups actions by timestamp and keeps the one with the most complete metadata.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("Quick Tests") {
                    Button("Test Feature Flags") {
                        testFeatureFlags()
                    }

                    Button("Test Audit Logger") {
                        testAuditLogger()
                    }

                    Button("Test Interceptor") {
                        testInterceptor()
                    }
                }

                Section("Notification Testing") {
                    Button("🧪 Test Notification (5 sec)") {
                        testNotification()
                    }
                    .foregroundColor(.blue)

                    Button("⚡ Instant Test (1 sec)") {
                        scheduleInstantTest()
                    }
                    .foregroundColor(.green)

                    Button("📊 Debug Pending Notifications") {
                        debugNotifications()
                    }
                    .foregroundColor(.orange)

                    Button("🔄 Re-schedule Smart Notifications") {
                        rescheduleNotifications()
                    }
                    .foregroundColor(.green)

                    Button("🗑️ Clear All Notifications") {
                        clearAllNotifications()
                    }
                    .foregroundColor(.red)

                    Button("💧 Test Hydration Scheduling") {
                        testHydrationScheduling()
                    }
                    .foregroundColor(.cyan)
                }
                
                Section("Family Mode") {
                    Button("🗑️ Clear All Family Members") {
                        clearAllFamilyMembers()
                    }
                    .foregroundColor(.red)
                    
                    Text("Removes all family members except current user (from local storage and CloudKit)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Button("🗑️ Clear All Challenges") {
                        clearAllChallenges()
                    }
                    .foregroundColor(.red)
                    
                    Text("Removes all challenges (from local storage and CloudKit)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Button {
                        purgePublicDatabase()
                    } label: {
                        HStack {
                            if isPurgingPublicDB {
                                ProgressView()
                                    .padding(.trailing, 4)
                            }
                            Text("☢️ Purge ALL Public DB Records")
                        }
                    }
                    .foregroundColor(.red)
                    .disabled(isPurgingPublicDB)
                    
                    Text("Deletes your records from CloudKit public database. Active record types: FamilyInvite. Legacy types removed in the CKShare migration are also cleaned up: FamilyMemberSync, FamilyJoin, PublicNudge, PublicChallenge. Only records you created can be deleted.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if let result = publicDBPurgeResult {
                        Text(result)
                            .font(.caption)
                            .foregroundColor(result.contains("Error") ? .red : .green)
                    }
                }
            }
            .navigationTitle("Debug Menu")
            .sheet(isPresented: $showInspectionResult) {
                NavigationView {
                    ScrollView {
                        Text(inspectionResult)
                            .font(.system(.body, design: .monospaced))
                            .padding()
                    }
                    .navigationTitle("Wednesday's Data Inspection")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("Done") {
                                showInspectionResult = false
                            }
                        }
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("Copy") {
                                UIPasteboard.general.string = inspectionResult
                            }
                        }
                    }
                }
            }
        }
    }

    private func testFeatureFlags() {
        let flags = PermissionFeatureFlags.shared
        print("=== Feature Flags Test ===")
        print("Default state:", flags.useNewPermissionSystem) // Should be false
        print("Rollout percentage:", flags.rolloutPercentage) // Should be 0

        // Test enabling
        flags.enableAllFeatures()
        print("After enable all:", flags.useNewPermissionSystem) // Should be true
        print("Rollout percentage:", flags.rolloutPercentage) // Should be 100

        // Test rollback
        flags.rollbackAllFlags()
        print("After rollback:", flags.useNewPermissionSystem) // Should be false
        print("Rollout percentage:", flags.rolloutPercentage) // Should be 0
        print("=== Test Complete ===")
    }

    private func testAuditLogger() {
        let logger = PermissionAuditLogger.shared
        print("=== Audit Logger Test ===")

        logger.clearAllEvents()
        logger.logPermissionRequest(.healthKit, from: .onboarding)
        logger.logPermissionResult(.healthKit, granted: true)

        let events = logger.getSessionEvents()
        print("Events logged:", events.count) // Should be 2

        let successRate = logger.getPermissionSuccessRate(for: .healthKit)
        print("HealthKit success rate:", successRate) // Should be 1.0
        print("=== Test Complete ===")
    }

    private func testInterceptor() {
        let interceptor = PermissionRequestInterceptor.shared
        print("=== Interceptor Test ===")

        interceptor.clearInterceptedRequests()

        // Authorized request
        interceptor.interceptHealthKitRequest(
            sourceFile: "/path/to/PermissionsStepView.swift",
            sourceLine: 67
        )

        // Unauthorized request
        interceptor.interceptCalendarRequest(
            sourceFile: "/path/to/SomeRandomView.swift",
            sourceLine: 123
        )

        let ratio = interceptor.getAuthorizationRatio()
        print("Authorization ratio:", ratio) // Should show 1 authorized, 1 unauthorized
        print("=== Test Complete ===")
    }

    // MARK: - Notification Testing Methods

    private func testNotification() {
        AppLogger.info("[DEBUG] Scheduling test notification in 5 seconds...", category: .general)
        NotificationManager.shared.scheduleTestNotification()

        // Also schedule one for immediate testing if app goes to background
        let content = UNMutableNotificationContent()
        content.title = "🚀 Background Test"
        content.body = "This notification tests background delivery. Minimize the app to see it!"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        let request = UNNotificationRequest(identifier: "background_test", content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                AppLogger.error("[DEBUG] Failed to schedule background test: \(error)", category: .general)
            } else {
                AppLogger.info("[DEBUG] Background test scheduled for 10 seconds", category: .general)
            }
        }
    }

    private func debugNotifications() {
        AppLogger.info("[DEBUG] Debugging pending notifications...", category: .general)
        NotificationManager.shared.debugPendingNotifications()
    }

    private func rescheduleNotifications() {
        AppLogger.info("[DEBUG] Re-scheduling smart notifications...", category: .general)
        NotificationManager.shared.scheduleSmartNotifications()
    }

    private func clearAllNotifications() {
        AppLogger.info("[DEBUG] Clearing all notifications...", category: .general)
        NotificationManager.shared.clearAllNotifications()
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        AppLogger.success("[DEBUG] All notifications cleared", category: .general)
    }

    private func scheduleInstantTest() {
        AppLogger.info("[DEBUG] Scheduling instant test notification in 1 second...", category: .general)

        let content = UNMutableNotificationContent()
        content.title = "⚡ Instant Test"
        content.body = "If you see this, notifications are working! Time: \(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "instant_test", content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                AppLogger.error("[DEBUG] Failed to schedule instant test: \(error)", category: .general)
            } else {
                AppLogger.success("[DEBUG] ⚡ Instant test scheduled - should appear in 1 second!", category: .general)
            }
        }
    }

    private func testHydrationScheduling() {
        AppLogger.info("[DEBUG] Testing hydration reminder scheduling...", category: .general)

        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime

        let formatter = DateFormatter()
        formatter.timeStyle = .short

        AppLogger.info("[DEBUG] Wake time: \(formatter.string(from: wakeTime))", category: .general)
        AppLogger.info("[DEBUG] Sleep time: \(formatter.string(from: sleepTime))", category: .general)

        // Re-schedule hydration reminders (force for debug)
        HydrationManager.shared.forceScheduleHydrationReminders()

        // Debug all hydration notifications specifically
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let hydrationRequests = requests.filter { $0.identifier.hasPrefix("hydration_reminder_") }

            AppLogger.info("[DEBUG] 💧 Found \(hydrationRequests.count) hydration notifications", category: .general)

            for (index, request) in hydrationRequests.prefix(5).enumerated() {
                let content = request.content
                var scheduledTime = "Unknown"

                if let trigger = request.trigger as? UNCalendarNotificationTrigger {
                    let components = trigger.dateComponents
                    if let date = Calendar.current.nextDate(after: Date(), matching: components, matchingPolicy: .nextTime) {
                        scheduledTime = formatter.string(from: date)
                    }
                }

                AppLogger.info("[DEBUG]   \(index + 1). \(content.title) at \(scheduledTime)", category: .general)
            }

            if hydrationRequests.count > 5 {
                AppLogger.info("[DEBUG]   ... and \(hydrationRequests.count - 5) more", category: .general)
            }
        }
    }
    
    // MARK: - Onboarding Testing Methods
    
    private func resetOnboarding() {
        AppLogger.info("[DEBUG] Resetting onboarding state...", category: .general)
        
        let prefs = UserPreferencesManager.shared
        prefs.hasCompletedOnboarding = false
        prefs.isFirstTime = true
        prefs.currentStep = 0
        prefs.onboardingCompletionDate = nil
        prefs.hasGeneratedMagicMoment = false
        prefs.hasCreatedFirstFocusBlock = false
        
        // Clear onboarding health habits data
        UserDefaults.standard.removeObject(forKey: "onboardingHealthHabits.v1")
        
        // Clear baseline energy scores
        HistoricalEnergyScoreManager.shared.clearAllScores()
        
        AppLogger.success("[DEBUG] ✅ Onboarding reset complete. Restart app to see onboarding flow.", category: .general)
    }
    
    private func testOnboardingWithScientificSystem() {
        AppLogger.info("[DEBUG] Setting up onboarding test with scientific system...", category: .general)
        
        // 1. Enable scientific system
        // ✅ PHASE 1: Scientific system is already hardcoded to true
        // No need to get engine - it's already enabled
        
        AppLogger.info("[DEBUG] ✅ Scientific energy system enabled", category: .general)
        
        // 2. Reset onboarding
        resetOnboarding()
        
        AppLogger.success("[DEBUG] 🧪 Ready to test! Restart the app to begin onboarding with scientific system.", category: .general)
        AppLogger.info("[DEBUG] Look for '🔬 [SCIENTIFIC]' logs during baseline generation", category: .general)
    }
    
    // MARK: - Family Mode Methods
    
    private func clearAllFamilyMembers() {
        AppLogger.info("[DEBUG] Clearing all family members...", category: .general)
        FamilyModeService.shared.clearAllFamilyMembers()
        AppLogger.success("[DEBUG] All family members cleared (current user kept)", category: .general)
    }
    
    private func clearAllChallenges() {
        AppLogger.info("[DEBUG] Clearing all challenges...", category: .general)
        FamilyModeService.shared.clearAllChallenges()
        AppLogger.success("[DEBUG] All challenges cleared", category: .general)
    }
    
    private func purgePublicDatabase() {
        isPurgingPublicDB = true
        publicDBPurgeResult = nil
        
        Task {
            do {
                let count = try await CloudKitService.shared.purgeAllPublicDatabaseRecords()
                await MainActor.run {
                    publicDBPurgeResult = "Deleted \(count) records from public DB"
                    isPurgingPublicDB = false
                }
                AppLogger.success("[DEBUG] Purged \(count) records from public database", category: .general)
            } catch {
                await MainActor.run {
                    publicDBPurgeResult = "Error: \(error.localizedDescription)"
                    isPurgingPublicDB = false
                }
                AppLogger.error("[DEBUG] Failed to purge public database: \(error)", category: .general)
            }
        }
    }

    // MARK: - Energy Debugging Methods

    private func clearHistoricalScoresForDebugging() {
        AppLogger.info("[DEBUG] 🔍 Clearing historical scores for detailed calculation logging...", category: .energy)

        // Clear all historical scores
        HistoricalEnergyScoreManager.shared.clearAllScores()

        // Also clear energy caches to force fresh calculations
        let energyService = PerformanceOptimizedUnifiedEnergyService.shared
        energyService.invalidateCache()

        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        energyScoringEngine.invalidateAllCaches()

        AppLogger.success("[DEBUG] ✅ Historical scores cleared. Next chart view will show detailed Scientific calculation logs.", category: .energy)
        AppLogger.info("[DEBUG] 💡 Look for these logs in the chart:", category: .energy)
        AppLogger.info("[DEBUG]   🐛 [ENERGY_DEBUG] ═══ HISTORICAL ENERGY CALCULATION", category: .energy)
        AppLogger.info("[DEBUG]   🔬 [SCIENTIFIC] ========== CALCULATION START", category: .energy)
        AppLogger.info("[DEBUG]   🔬 [SCIENTIFIC] 📊 PILLAR X (Y):", category: .energy)
        AppLogger.info("[DEBUG]   🔬 [SCIENTIFIC] ✅ OUTPUT: Final Score", category: .energy)
    }
    
    private func cleanupDuplicateRecords() {
        AppLogger.info("[DEBUG] 🧹 Duplicate cleanup info...", category: .energy)
        
        // ✅ NOTE: Duplicate records are now handled automatically via deduplication logic
        // in FABTimelineCard and DailyDetailCard. No manual cleanup needed.
        // The deduplication groups actions by timestamp and only counts unique records.
        
        AppLogger.info("[DEBUG] ℹ️ Duplicate records in CloudKit are automatically deduplicated when displaying data.", category: .energy)
        AppLogger.info("[DEBUG] ℹ️ Views (FABTimelineCard, DailyDetailCard) handle duplicates gracefully.", category: .energy)
        AppLogger.info("[DEBUG] ℹ️ No manual cleanup needed - deduplication happens at display time.", category: .energy)
        
        AppLogger.success("[DEBUG] ✅ Duplicate handling is automatic. Check logs above for details.", category: .energy)
    }
    
    private func logTodaysCloudKitActions() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let actions = HistoricalHealthDataManager.shared.getActions(for: today)
        
        guard !actions.isEmpty else {
            AppLogger.info("[DEBUG] No CloudKit actions for today", category: .energy)
            return
        }
        
        let grouped = Dictionary(grouping: actions, by: { $0.type })
        for (type, acts) in grouped {
            let entries = acts.sorted(by: { $0.timestamp < $1.timestamp }).map { a -> String in
                let t = DateFormatterCache.shortTime.string(from: a.timestamp)
                let dur = a.metadata?["duration"] ?? "n/a"
                
                // ✅ FIX: For sleep actions, show whether it's bedtime or wake time
                if type == .sleep {
                    let isStart = a.metadata?["isStart"] == "true"
                    let actionType = isStart ? "bedtime" : "wake"
                    return "\(t) [\(actionType)] dur=\(dur)"
                }
                
                return "\(t) dur=\(dur)"
            }
            AppLogger.info("[DEBUG] Actions \(type.rawValue): \(entries)", category: .energy)
        }
    }
    
    private func logTodaysFocusBlocks() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let blocks = FocusBlockManager().focusBlocks.filter { calendar.isDate($0.startTime, inSameDayAs: today) }
        
        guard !blocks.isEmpty else {
            AppLogger.info("[DEBUG] No FocusBlockManager blocks for today", category: .energy)
            return
        }
        
        for block in blocks.sorted(by: { $0.startTime < $1.startTime }) {
            let start = DateFormatterCache.shortTime.string(from: block.startTime)
            let dur = Int((block.actualDuration ?? block.duration) / 60)
            AppLogger.info("[DEBUG] Block '\(block.title)' type=\(block.type) start=\(start) dur=\(dur)m", category: .energy)
        }
    }
    
    private func inspectWednesdaysData() {
        var result = ""
        let calendar = Calendar.current
        let today = Date()
        
        // Find Wednesday (yesterday or 2 days ago)
        var wednesday: Date?
        for daysAgo in 1...7 {
            if let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) {
                let weekday = calendar.component(.weekday, from: date)
                // Sunday = 1, Monday = 2, ..., Wednesday = 4
                if weekday == 4 {
                    wednesday = date
                    break
                }
            }
        }
        
        guard let wed = wednesday else {
            let errorMsg = "❌ Could not find Wednesday"
            result = errorMsg
            print(errorMsg)
            AppLogger.error(errorMsg, category: .energy)
            inspectionResult = result
            showInspectionResult = true
            return
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateKey = formatter.string(from: wed)
        
        // Use both print() and AppLogger to ensure logs are visible
        let separator = "═══════════════════════════════════════"
        result += separator + "\n"
        result += "🔍 INSPECTING WEDNESDAY'S DATA: \(dateKey)\n"
        result += separator + "\n\n"
        
        print(separator)
        print("🔍 INSPECTING WEDNESDAY'S DATA: \(dateKey)")
        print(separator)
        AppLogger.info(separator, category: .energy)
        AppLogger.info("🔍 INSPECTING WEDNESDAY'S DATA: \(dateKey)", category: .energy)
        AppLogger.info(separator, category: .energy)
        
        // Inspect Energy Scores
        let energyScores = HistoricalEnergyScoreManager.shared.getScores(for: wed)
        let scoresMsg = "📊 ENERGY SCORES (\(energyScores.count) total):"
        result += scoresMsg + "\n"
        print(scoresMsg)
        AppLogger.info(scoresMsg, category: .energy)
        
        if energyScores.isEmpty {
            let warning = "⚠️ No energy scores found for Wednesday!"
            result += warning + "\n"
            print(warning)
            AppLogger.warning(warning, category: .energy)
        } else {
            let sortedScores = energyScores.sorted { $0.hour < $1.hour }
            for score in sortedScores {
                let scoreMsg = "  Hour \(score.hour): Score \(String(format: "%.2f", score.energyScore)) (method: \(score.calculationMethod ?? "unknown"))"
                result += scoreMsg + "\n"
                print(scoreMsg)
                AppLogger.info(scoreMsg, category: .energy)
            }
            
            // Check for gaps
            let hours = Set(sortedScores.map { $0.hour })
            let missingHours = (0..<24).filter { !hours.contains($0) }
            if !missingHours.isEmpty {
                let warning = "⚠️ Missing hours: \(missingHours)"
                result += warning + "\n"
                print(warning)
                AppLogger.warning(warning, category: .energy)
            } else {
                let success = "✅ All 24 hours present"
                result += success + "\n"
                print(success)
                AppLogger.info(success, category: .energy)
            }
        }
        
        result += "\n"
        
        // Inspect Health Actions
        let actions = HistoricalHealthDataManager.shared.getHealthActions(for: wed)
        let actionsMsg = "🎯 HEALTH ACTIONS (\(actions.count) total):"
        result += actionsMsg + "\n"
        print(actionsMsg)
        AppLogger.info(actionsMsg, category: .energy)
        
        if actions.isEmpty {
            let warning = "⚠️ No health actions found for Wednesday!"
            result += warning + "\n"
            print(warning)
            AppLogger.warning(warning, category: .energy)
        } else {
            let sortedActions = actions.sorted { $0.time < $1.time }
            for action in sortedActions {
                let hour = Int(action.time)
                let minute = Int((action.time - Double(hour)) * 60)
                let actionMsg = "  \(action.type.rawValue): Time \(String(format: "%.2f", action.time)) (hour: \(hour), min: \(minute)) - Icon: \(action.icon)"
                result += actionMsg + "\n"
                print(actionMsg)
                AppLogger.info(actionMsg, category: .energy)
            }
        }
        
        result += "\n"
        
        // Check alignment
        let alignmentMsg = "🔗 ALIGNMENT CHECK:"
        result += alignmentMsg + "\n"
        print(alignmentMsg)
        AppLogger.info(alignmentMsg, category: .energy)
        
        let energyHours = Set(energyScores.map { $0.hour })
        let actionHours = Set(actions.map { Int($0.time) })
        let energyOnly = energyHours.subtracting(actionHours)
        let actionOnly = actionHours.subtracting(energyHours)
        if !energyOnly.isEmpty {
            let warning = "⚠️ Energy scores without actions at hours: \(Array(energyOnly).sorted())"
            result += warning + "\n"
            print(warning)
            AppLogger.warning(warning, category: .energy)
        }
        if !actionOnly.isEmpty {
            let warning = "⚠️ Actions without energy scores at hours: \(Array(actionOnly).sorted())"
            result += warning + "\n"
            print(warning)
            AppLogger.warning(warning, category: .energy)
        }
        if energyOnly.isEmpty && actionOnly.isEmpty {
            let success = "✅ Energy scores and actions are aligned (same hours)"
            result += success + "\n"
            print(success)
            AppLogger.info(success, category: .energy)
        }
        
        result += "\n"
        
        // Check if energy data is sparse (would cause misalignment with current drawing code)
        let sortedScores = energyScores.sorted { $0.hour < $1.hour }
        if !sortedScores.isEmpty {
            let firstHour = sortedScores.first!.hour
            let lastHour = sortedScores.last!.hour
            let expectedCount = lastHour - firstHour + 1
            let actualCount = sortedScores.count
            
            let analysisMsg = "📐 DATA STRUCTURE ANALYSIS:"
            result += analysisMsg + "\n"
            print(analysisMsg)
            AppLogger.info(analysisMsg, category: .energy)
            
            let firstLastMsg = "  First hour: \(firstHour), Last hour: \(lastHour)"
            result += firstLastMsg + "\n"
            print(firstLastMsg)
            AppLogger.info(firstLastMsg, category: .energy)
            
            let countMsg = "  Expected count (if dense): \(expectedCount), Actual count: \(actualCount)"
            result += countMsg + "\n"
            print(countMsg)
            AppLogger.info(countMsg, category: .energy)
            
            if actualCount < expectedCount {
                let warning1 = "⚠️ SPARSE DATA DETECTED! This will cause misalignment with current drawing code."
                let warning2 = "⚠️ The energy curve uses array indices, but actions use hour values."
                result += warning1 + "\n"
                result += warning2 + "\n"
                print(warning1)
                print(warning2)
                AppLogger.warning(warning1, category: .energy)
                AppLogger.warning(warning2, category: .energy)
            } else if firstHour != 0 {
                let warning = "⚠️ Data doesn't start at hour 0 (starts at \(firstHour))"
                result += warning + "\n"
                print(warning)
                AppLogger.warning(warning, category: .energy)
            } else {
                let success = "✅ Data structure looks correct (dense, starts at 0)"
                result += success + "\n"
                print(success)
                AppLogger.info(success, category: .energy)
            }
        }
        
        result += "\n" + separator
        print(separator)
        AppLogger.info(separator, category: .energy)
        
        // Store result and show sheet
        inspectionResult = result
        showInspectionResult = true
    }
}

#Preview {
    DebugMenuView()
}