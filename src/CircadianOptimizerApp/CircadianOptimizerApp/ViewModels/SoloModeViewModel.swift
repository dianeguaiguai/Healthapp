import Foundation
import SwiftUI
import Combine

// MARK: - Solo Mode View Model
/// Manages state and data for Solo mode insights
@MainActor
class SoloModeViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var weekData: WeekData?
    @Published var monthlyData: MonthlyData?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    // MARK: - Dependencies
    private let dataService = SoloModeDataService.shared
    private var cancellables = Set<AnyCancellable>()
    private var lastMonthlySync: Date?
    private var hasCheckedReinstall = false // Track if we've already checked for reinstall
    
    // MARK: - Monthly Data Cache
    /// Cache for monthly data: [monthKey: (data, lastUpdated, lastScoreTimestamp)]
    private var monthlyDataCache: [String: (data: MonthlyData, lastUpdated: Date, lastScoreTimestamp: Date?)] = [:]
    
    // MARK: - Initialization
    init() {
        // Load current week data on init
        loadCurrentWeekData()
        
        // Listen for energy state updates to refresh work energy calculations
        NotificationCenter.default.publisher(for: .energyStateUpdated)
            .debounce(for: .seconds(2), scheduler: DispatchQueue.main) // Debounce to avoid too frequent updates
            .sink { [weak self] _ in
                // Only refresh if we're viewing the current week (to avoid unnecessary refreshes)
                if let weekData = self?.weekData {
                    let calendar = Calendar.current
                    let today = Date()
                    let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today)) ?? today

                    // Check if current week includes today
                    if calendar.isDate(weekData.startDate, inSameDayAs: weekStart) {
                        // Refresh current week data to recalculate work energy
                        self?.loadCurrentWeekData()
                    }
                }
            }
            .store(in: &cancellables)

        // Immediately refresh when a recovery session ends
        NotificationCenter.default.publisher(for: Notification.Name("RecoverySessionCompleted"))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.loadCurrentWeekData() }
            .store(in: &cancellables)

        // Refresh when user logs water/coffee/meals so logbook chart updates immediately
        NotificationCenter.default.publisher(for: .healthActionsUpdated)
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self else { return }
                AppLogger.debug("🟡 [LOGBOOK_DEBUG] healthActionsUpdated received → loadCurrentWeekData()", category: .energy)
                self.loadCurrentWeekData()
                // Mirror weekly behavior: also refresh monthly if currently loaded
                if self.monthlyData != nil {
                    if let currentMonth = self.monthlyData?.month {
                        let key = self.monthKey(for: currentMonth)
                        self.invalidateMonthlyCache(monthKey: key)
                    }
                    self.loadCurrentMonthData()
                }
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Week Data
    
    /// Load week data starting from the specified date
    func loadWeekData(startDate: Date) {
        isLoading = true
        errorMessage = nil
        
        Task {
            let weekData = await dataService.getWeekData(startDate: startDate)
            await MainActor.run {
                self.weekData = weekData
                self.isLoading = false
            }
        }
    }
    
    /// Load current week data
    /// ✅ FIX: Show last 7 days with today always as the last day
    func loadCurrentWeekData() {
        AppLogger.debug("🟡 [LOGBOOK_DEBUG] loadCurrentWeekData() triggered — weekData will refresh", category: .energy)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        // Last 7 days: today is always the last day
        let lastSevenStart = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        loadWeekData(startDate: lastSevenStart)
    }
    
    /// Load previous week
    func loadPreviousWeek() {
        guard let currentWeek = weekData else { return }
        let calendar = Calendar.current
        if let previousWeekStart = calendar.date(byAdding: .day, value: -7, to: currentWeek.startDate) {
            loadWeekData(startDate: previousWeekStart)
        }
    }
    
    /// Load next week
    func loadNextWeek() {
        guard let currentWeek = weekData else { return }
        let calendar = Calendar.current
        if let nextWeekStart = calendar.date(byAdding: .day, value: 7, to: currentWeek.startDate) {
            loadWeekData(startDate: nextWeekStart)
        }
    }
    
    // MARK: - Monthly Data
    
    /// Load monthly data for the specified month
    func loadMonthlyData(month: Date, forceSync: Bool = false, forceRefresh: Bool = false) {
        isLoading = true
        errorMessage = nil
        
        Task {
            // Generate month key for caching
            let monthKey = await MainActor.run { self.monthKey(for: month) }
            
            // Check cache first (unless force refresh)
            let shouldRefresh = await MainActor.run { self.shouldRefreshMonthlyData(monthKey: monthKey, forceRefresh: forceRefresh) }
            
            let cached = await MainActor.run { self.monthlyDataCache[monthKey] }
            if !shouldRefresh, let cached = cached {
                // Use cached data - instant load
                await MainActor.run {
                    self.monthlyData = cached.data
                    self.isLoading = false
                    AppLogger.info("📊 [MONTHLY_CACHE] Loaded cached data for \(monthKey) (instant)", category: .energy)
                }
                
                // Still check for sync in background (but don't block)
                let shouldSync = await self.shouldSyncMonthlyData(forceSync: forceSync)
                if shouldSync {
                    Task.detached { [weak self] in
                        await self?.performMonthlySync()
                    }
                }
                return
            }
            
            // Cache invalid or doesn't exist - need to load fresh data
            AppLogger.info("📊 [MONTHLY_CACHE] Loading fresh data for \(monthKey)", category: .energy)
            
            // ✅ FIX: Only check for reinstall once, not on every month switch
            // After initial sync, data should be in local storage and available immediately
            let shouldSync = await self.shouldSyncMonthlyData(forceSync: forceSync)
            let needsReinstallCheck = await MainActor.run { !self.hasCheckedReinstall }
            
            if needsReinstallCheck {
                // First time: check for reinstall scenario
                await MainActor.run { self.hasCheckedReinstall = true }
                let isLikelyReinstall = await self.isLikelyReinstall()
                if isLikelyReinstall && shouldSync {
                    // Reinstall detected: wait for sync to complete before loading data
                    AppLogger.info("📥 [MONTHLY] Reinstall detected - waiting for CloudKit sync to complete...", category: .energy)
                    await self.performMonthlySync()
                    AppLogger.info("✅ [MONTHLY] CloudKit sync completed - loading monthly data", category: .energy)
                } else if shouldSync {
                    // Normal case: sync in background, don't block UI
                    Task.detached { [weak self] in
                        await self?.performMonthlySync()
                    }
                }
            } else if shouldSync {
                // Subsequent loads: sync in background only if needed (30 min cache)
                Task.detached { [weak self] in
                    await self?.performMonthlySync()
                }
            }
            
            // ✅ FIX: Load data immediately - it should be in local storage after first sync
            // Data is persisted in HistoricalEnergyScoreManager, so it should be available
            let monthlyData = await self.dataService.getMonthlyData(month: month)
            
            // Get latest score timestamp for cache invalidation tracking
            let latestScoreTimestamp = HistoricalEnergyScoreManager.shared.getLatestScoreTimestamp()
            
            await MainActor.run {
                self.monthlyData = monthlyData
                self.isLoading = false

                // Store in cache
                self.monthlyDataCache[monthKey] = (
                    data: monthlyData,
                    lastUpdated: Date(),
                    lastScoreTimestamp: latestScoreTimestamp
                )
                AppLogger.info("📊 [MONTHLY_CACHE] Cached data for \(monthKey) with \(monthlyData.weeks.flatMap { $0.days }.count) days", category: .energy)
            }
        }
    }
    
    /// Load current month data
    func loadCurrentMonthData() {
        let calendar = Calendar.current
        let today = Date()
        let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
        loadMonthlyData(month: monthStart)
    }
    
    /// Load previous month
    func loadPreviousMonth() {
        guard let currentMonth = monthlyData else { return }
        let calendar = Calendar.current
        if let previousMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth.month) {
            loadMonthlyData(month: previousMonth)
        }
    }
    
    /// Load next month
    func loadNextMonth() {
        guard let currentMonth = monthlyData else { return }
        let calendar = Calendar.current
        if let nextMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth.month) {
            loadMonthlyData(month: nextMonth)
        }
    }
    
    /// Check if can load previous month
    /// ✅ FIX: Simplified to avoid blocking main thread with synchronous getScores() calls
    /// Always allow navigation - let the data loading handle whether there's data to show
    func canLoadPreviousMonth() -> Bool {
        guard let currentMonth = monthlyData else { return false }
        
        let calendar = Calendar.current
        // Check if there's a previous month to navigate to
        guard let previousMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth.month) else {
            return false
        }
        
        // ✅ FIX: Always allow navigation - don't block on data checks
        // The monthly view will show empty days if there's no data, which is fine
        guard let onboardingDate = UserPreferencesManager.shared.onboardingCompletionDate else {
            return true // No onboarding restriction - allow all navigation
        }
        
        let onboardingMonth = calendar.dateComponents([.year, .month], from: onboardingDate)
        let previousMonthComponents = calendar.dateComponents([.year, .month], from: previousMonth)
        
        // Only block if previous month is clearly before onboarding (more than 1 month before)
        // Allow navigation if it's the same month as onboarding or later
        let isBeforeOnboarding = previousMonthComponents.year! < onboardingMonth.year! ||
                                (previousMonthComponents.year == onboardingMonth.year && previousMonthComponents.month! < onboardingMonth.month!)
        
        // ✅ FIX: Always allow navigation - user can see what data exists
        // If there's no data, the calendar will show empty days, which is acceptable
        return true
    }
    
    /// Check if can load next month (not future)
    func canLoadNextMonth() -> Bool {
        guard let currentMonth = monthlyData else { return false }
        let calendar = Calendar.current
        let today = Date()
        let todayMonth = calendar.dateComponents([.year, .month], from: today)
        let currentMonthComponents = calendar.dateComponents([.year, .month], from: currentMonth.month)
        
        return !(currentMonthComponents.year == todayMonth.year && currentMonthComponents.month == todayMonth.month)
    }
    
    // MARK: - Refresh
    
    /// Refresh all data
    func refresh() {
        if weekData != nil {
            loadCurrentWeekData()
        }
        if monthlyData != nil {
            // Force refresh by invalidating cache
            if let currentMonth = monthlyData?.month {
                let key = monthKey(for: currentMonth)
                invalidateMonthlyCache(monthKey: key)
            }
            loadCurrentMonthData()
        }
    }
    
    // MARK: - Monthly Data Cache Helpers
    
    /// Generate a cache key for a month (e.g., "2025-12")
    private func monthKey(for date: Date) -> String {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", components.year ?? 0, components.month ?? 0)
    }
    
    /// Check if monthly data should be refreshed based on cache state
    private func shouldRefreshMonthlyData(monthKey: String, forceRefresh: Bool = false) -> Bool {
        if forceRefresh {
            return true
        }
        
        // Check if cache exists
        guard let cached = monthlyDataCache[monthKey] else {
            return true // No cache, need to load
        }
        
        let now = Date()
        let calendar = Calendar.current
        let currentMonth = calendar.dateComponents([.year, .month], from: now)
        
        // Parse month key to determine if it's current, past, or future month
        let parts = monthKey.split(separator: "-")
        guard parts.count == 2,
              let year = Int(parts[0]),
              let month = Int(parts[1]) else {
            return true // Invalid key, refresh
        }
        
        let isCurrentMonth = currentMonth.year == year && currentMonth.month == month
        let isPastMonth = (year < currentMonth.year!) || (year == currentMonth.year! && month < currentMonth.month!)
        let isFutureMonth = (year > currentMonth.year!) || (year == currentMonth.year! && month > currentMonth.month!)
        
        // Check time-based cache validity
        let cacheAge = now.timeIntervalSince(cached.lastUpdated)
        let cacheThreshold: TimeInterval
        
        if isCurrentMonth {
            cacheThreshold = 60 * 60 // 1 hour for current month (data changes frequently)
        } else if isPastMonth {
            cacheThreshold = 60 * 60 * 24 // 24 hours for past months (data rarely changes)
        } else {
            // Future month - cache indefinitely (no data expected)
            return false // Cache is always valid for future months
        }
        
        if cacheAge > cacheThreshold {
            AppLogger.debug("📊 [MONTHLY_CACHE] Cache stale for \(monthKey): age=\(Int(cacheAge))s, threshold=\(Int(cacheThreshold))s", category: .energy)
            return true
        }
        
        // Check if new scores have been added since cache was created
        if let lastScoreTimestamp = HistoricalEnergyScoreManager.shared.getLatestScoreTimestamp() {
            if let cachedTimestamp = cached.lastScoreTimestamp {
                if lastScoreTimestamp > cachedTimestamp {
                    AppLogger.debug("📊 [MONTHLY_CACHE] New scores detected for \(monthKey): cached=\(cachedTimestamp), latest=\(lastScoreTimestamp)", category: .energy)
                    return true
                }
            } else {
                // Cache doesn't have timestamp, but we have scores now - refresh
                AppLogger.debug("📊 [MONTHLY_CACHE] Scores now available for \(monthKey) (was nil)", category: .energy)
                return true
            }
        }
        
        // Cache is valid
        AppLogger.debug("📊 [MONTHLY_CACHE] Using cached data for \(monthKey)", category: .energy)
        return false
    }
    
    /// Invalidate cache for a specific month or all months
    func invalidateMonthlyCache(monthKey: String? = nil) {
        if let key = monthKey {
            monthlyDataCache.removeValue(forKey: key)
            AppLogger.debug("📊 [MONTHLY_CACHE] Invalidated cache for \(key)", category: .energy)
        } else {
            monthlyDataCache.removeAll()
            AppLogger.debug("📊 [MONTHLY_CACHE] Invalidated all cache", category: .energy)
        }
    }
    
    // MARK: - Private Helpers
    
    private func performMonthlySync() async {
        // Merge sync to avoid blocking UI; errors are logged by services
        AppLogger.info("📥 [MONTHLY] Starting CloudKit sync...", category: .energy)
        await HistoricalEnergyScoreManager.shared.manualSyncWithCloudKit()
        await HistoricalHealthDataManager.shared.manualSyncWithCloudKit()
        HistoricalEnergyScoreManager.shared.validateDataIntegrity()
        HistoricalHealthDataManager.shared.validateDataIntegrity()
        
        await MainActor.run {
            self.lastMonthlySync = Date()
            
            // ✅ FIX: Invalidate cache for affected months after sync
            // Invalidate current month and previous month (most likely to have new data)
            let calendar = Calendar.current
            let today = Date()
            let currentMonthKey = self.monthKey(for: today)
            self.invalidateMonthlyCache(monthKey: currentMonthKey)
            
            if let previousMonth = calendar.date(byAdding: .month, value: -1, to: today) {
                let previousMonthKey = self.monthKey(for: previousMonth)
                self.invalidateMonthlyCache(monthKey: previousMonthKey)
            }
            
            // ✅ FIX: Always refresh monthly data after sync completes to show newly synced data
            // Reload the currently viewed month (or current month if none is loaded)
            let monthToReload: Date
            if let currentMonth = self.monthlyData?.month {
                monthToReload = currentMonth
                AppLogger.info("📥 [MONTHLY] Sync completed - refreshing currently viewed month: \(monthToReload)", category: .energy)
            } else {
                monthToReload = calendar.date(from: calendar.dateComponents([.year, .month], from: today)) ?? today
                AppLogger.info("📥 [MONTHLY] Sync completed - refreshing current month: \(monthToReload)", category: .energy)
            }
            
            Task {
                let refreshedData = await self.dataService.getMonthlyData(month: monthToReload)
                let latestScoreTimestamp = HistoricalEnergyScoreManager.shared.getLatestScoreTimestamp()
                let monthKey = self.monthKey(for: monthToReload)
                
                await MainActor.run {
                    self.monthlyData = refreshedData

                    // Update cache with fresh data
                    self.monthlyDataCache[monthKey] = (
                        data: refreshedData,
                        lastUpdated: Date(),
                        lastScoreTimestamp: latestScoreTimestamp
                    )
                    AppLogger.info("✅ [MONTHLY] Monthly data refreshed after sync - \(refreshedData.weeks.flatMap { $0.days }.count) days with data", category: .energy)
                }
            }
        }
    }
    
    private func shouldSyncMonthlyData(forceSync: Bool) async -> Bool {
        if forceSync { return true }
        return await MainActor.run {
            guard let last = lastMonthlySync else { return true }
            return Date().timeIntervalSince(last) > 60 * 30 // 30 minutes
        }
    }
    
    /// Detect if this is likely a reinstall scenario
    /// Returns true if local data is very limited (suggesting we're waiting for CloudKit sync)
    private func isLikelyReinstall() async -> Bool {
        // Check if CloudKit is available
        let cloudKitService = CloudKitService.shared
        do {
            let accountStatus = try await cloudKitService.checkAccountStatus()
            guard accountStatus == .available else {
                // CloudKit not available, can't be reinstall
                return false
            }
        } catch {
            // Can't check CloudKit status, assume not reinstall
            return false
        }
        
        // Check if local data is very limited (only 1-2 days)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today) ?? today
        
        // Count local scores across recent days
        let todayScores = HistoricalEnergyScoreManager.shared.getScores(for: today)
        let yesterdayScores = HistoricalEnergyScoreManager.shared.getScores(for: yesterday)
        let twoDaysAgoScores = HistoricalEnergyScoreManager.shared.getScores(for: twoDaysAgo)
        let totalRecentScores = todayScores.count + yesterdayScores.count + twoDaysAgoScores.count
        
        // If we have very little local data (< 3 days worth) and CloudKit is available,
        // this is likely a reinstall where we need to wait for sync
        if totalRecentScores < 72 { // Less than 3 full days of data (24 hours * 3 days)
            AppLogger.info("📥 [MONTHLY] Likely reinstall detected: CloudKit available but only \(totalRecentScores) local scores found (across 3 days)", category: .energy)
            return true
        }
        
        return false
    }
}

