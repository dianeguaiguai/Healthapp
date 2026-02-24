import Foundation
import Combine

// MARK: - Coffee Manager
// Handles coffee intake tracking

class CoffeeManager: ObservableObject {
    // MARK: - Singleton
    static let shared = CoffeeManager()
    
    // MARK: - Published Properties
    @Published private(set) var coffeeLogs: [CoffeeLog] = []
    @Published private(set) var todayCount: Int = 0
    
    // MARK: - Constants
    private let saveKey = "coffeeLogs.v1"
    private let lastResetDateKey = "coffeeLastResetDate.v1"
    private let maxStorageDays = 30 // Keep 30 days of coffee logs
    private var resetTimer: Timer?
    
    // MARK: - Initialization
    private init() {
        loadCoffeeLogs() // This already calls updateTodayCount()
        cleanupOldLogs()
        updateTodayCount() // Ensure count is correct after cleanup
        checkAndResetIfNeeded()
        setupMidnightResetTimer()
    }
    
    // MARK: - Persistence Methods
    
    private func loadCoffeeLogs() {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            AppLogger.debug("No saved coffee logs found", category: .health)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            coffeeLogs = try decoder.decode([CoffeeLog].self, from: data)
            AppLogger.info("Loaded \(coffeeLogs.count) coffee logs", category: .health)
        } catch {
            AppLogger.error("Error loading coffee logs: \(error)", category: .health)
            coffeeLogs = []
        }
        updateTodayCount()
    }
    
    private func saveCoffeeLogs() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(coffeeLogs)
            UserDefaults.standard.set(data, forKey: saveKey)
            AppLogger.debug("Saved \(coffeeLogs.count) coffee logs", category: .health)
        } catch {
            AppLogger.error("Error saving coffee logs: \(error)", category: .health)
        }
    }
    
    private func cleanupOldLogs() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -maxStorageDays, to: Date()) ?? Date()
        let initialCount = coffeeLogs.count
        coffeeLogs.removeAll { log in
            log.timestamp < cutoffDate
        }
        
        if coffeeLogs.count != initialCount {
            AppLogger.info("Cleaned up \(initialCount - coffeeLogs.count) old coffee logs", category: .health)
            saveCoffeeLogs()
        }
    }
    
    private func updateTodayCount() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        todayCount = coffeeLogs.filter { calendar.isDate($0.timestamp, inSameDayAs: today) }.count
    }
    
    /// Check if we've crossed into a new day and reset if needed
    private func checkAndResetIfNeeded(async: Bool = false) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        let lastResetDate: Date
        if let savedDate = UserDefaults.standard.object(forKey: lastResetDateKey) as? Date {
            lastResetDate = calendar.startOfDay(for: savedDate)
        } else {
            lastResetDate = today
            UserDefaults.standard.set(today, forKey: lastResetDateKey)
        }
        
        // Check if day actually changed - if not, no update needed
        let dayChanged = !calendar.isDate(lastResetDate, inSameDayAs: today)
        
        if !dayChanged {
            // Same day - no update needed, just return
            return
        }
        
        // Day changed - need to update
        if async {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                AppLogger.info("🔄 [COFFEE] Day changed - resetting daily coffee count at midnight", category: .health)
                UserDefaults.standard.set(today, forKey: self.lastResetDateKey)
                self.updateTodayCount()
            }
        } else {
            AppLogger.info("🔄 [COFFEE] Day changed - resetting daily coffee count at midnight", category: .health)
            UserDefaults.standard.set(today, forKey: lastResetDateKey)
            updateTodayCount()
        }
    }
    
    private func setupMidnightResetTimer() {
        resetTimer?.invalidate()
        
        resetTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            self?.checkAndResetIfNeeded()
        }
        
        AppLogger.debug("Set up midnight reset timer for coffee", category: .health)
    }
    
    func checkForDayChange() {
        checkAndResetIfNeeded()
    }
    
    // MARK: - Public Methods
    
    /// Log coffee intake
    /// - Parameters:
    ///   - timestamp: Optional timestamp for the coffee log (defaults to now)
    ///   - blockId: Optional focus block ID if logged during a focus block
    func logCoffee(timestamp: Date = Date(), blockId: UUID? = nil) {
        let duringFocusBlock = blockId != nil
        
        let log = CoffeeLog(
            timestamp: timestamp,
            duringFocusBlock: duringFocusBlock,
            blockId: blockId
        )
        
        // ✅ OPTIMISTIC UI: Update immediately
        coffeeLogs.append(log)
        updateTodayCount()
        
        AppLogger.info("Logged coffee (total today: \(todayCount))", category: .health)
        
        // Store in historical database
        HistoricalHealthDataManager.shared.storeCoffeeAction(date: timestamp)
        
        // ✅ Invalidate energy cache immediately
        invalidateEnergyCache()
        
        // ✅ Save asynchronously in background (non-blocking)
        Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            self.saveCoffeeLogs()
        }
        
        // Provide haptic feedback
        HapticManager.shared.playSuccess()
    }
    
    /// Invalidate energy cache when coffee is logged
    private func invalidateEnergyCache() {
        Task { @MainActor in
            // ✅ PHASE 3: Invalidate only Scientific energy caches (Scientific system is the only method)
            PerformanceOptimizedUnifiedEnergyService.shared.invalidateCache()

            // ✅ FIX: Also invalidate EnergyScoringEngine cache to trigger UI updates
            let hour = Calendar.current.component(.hour, from: Date())
            AppLogger.info("☕ [ENERGY_CACHE] Coffee logged → Invalidating Scientific energy cache for hour \(hour)", category: .energy)
            let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
                energyProfileManager: EnergyDataManager.shared,
                healthKitManager: HealthKitManager.shared
            )
            energyScoringEngine.invalidateCache(for: hour)
            
            // Trigger energy score refresh (non-blocking)
            let _ = await PerformanceOptimizedUnifiedEnergyService.shared.getCurrentEnergyScore(energyDisplayMode: true)
        }
    }
    
    /// Get today's coffee count
    /// - Returns: Number of coffees logged today
    func getTodayCoffeeCount() -> Int {
        checkAndResetIfNeeded(async: true)
        return todayCount
    }
    
    /// Get coffee logs for a specific date
    /// - Parameter date: The date to query
    /// - Returns: Array of coffee logs for that date
    func getCoffeeLogs(for date: Date) -> [CoffeeLog] {
        let calendar = Calendar.current
        return coffeeLogs.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
    }
    
    /// Check if user has had coffee within the impact window (last 3 hours)
    /// - Parameter time: Time to check from (defaults to now)
    /// - Returns: True if coffee was logged within 3 hours
    func hasCoffeeInImpactWindow(at time: Date = Date()) -> Bool {
        let threeHoursAgo = time.addingTimeInterval(-TimeInterval(CoffeeConstants.impactWindowHours * 3600))
        return coffeeLogs.contains { $0.timestamp >= threeHoursAgo }
    }
    
    /// Get optimal coffee timing window
    /// - Returns: Tuple of (startTime, endTime) for optimal coffee window
    func getOptimalCoffeeWindow() -> (start: Date, end: Date)? {
        let calendar = Calendar.current
        let now = Date()
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let sleepTime = UserPreferencesManager.shared.sleepTime
        
        // Start: 1.5 hours after wake
        guard let startTime = calendar.date(byAdding: .hour, value: CoffeeConstants.optimalWindowStartHours, to: wakeTime),
              let adjustedStart = calendar.date(byAdding: .minute, value: 30, to: startTime) else {
            return nil
        }
        
        // End: 6 hours before sleep
        guard let endTime = calendar.date(byAdding: .hour, value: CoffeeConstants.optimalWindowEndHours, to: sleepTime) else {
            return nil
        }
        
        return (adjustedStart, endTime)
    }
}

