import Foundation
import CloudKit

// MARK: - Historical Energy Score Storage
struct HistoricalEnergyScore: Codable {
    let date: Date
    let hour: Int
    let energyScore: Double
    let timestamp: Date
    let calculationMethod: String? // Track which system was used: "Scientific" or "TCM"
    
    var dateKey: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current // Use device timezone for consistency
        return formatter.string(from: date)
    }
    
    // Backward compatibility: older scores may not have calculationMethod
    init(date: Date, hour: Int, energyScore: Double, timestamp: Date, calculationMethod: String? = nil) {
        self.date = date
        self.hour = hour
        self.energyScore = energyScore
        self.timestamp = timestamp
        self.calculationMethod = calculationMethod
    }
}

// MARK: - Historical Energy Score Manager
/// Manages storage and retrieval of historical energy scores
/// Stores calculated energy scores by date and hour for chart visualization
class HistoricalEnergyScoreManager {
    static let shared = HistoricalEnergyScoreManager()
    
    private let storageKey = "historicalEnergyScores.v1"
    private let cloudKitSyncKey = "historicalEnergyScoresCloudKitSynced.v1"
    private var scores: [String: [HistoricalEnergyScore]] = [:] // [dateKey: [scores]]
    private let queue = DispatchQueue(label: "com.circadianoptimizer.historicalEnergyScores", attributes: .concurrent)
    private let cloudKitService = CloudKitService.shared

    // ✅ Cleanup suppression flag to prevent data loss during recovery operations
    private var cleanupSuppressed = false

    /// Temporarily suppress cleanup during data recovery operations
    private func suppressCleanup() {
        cleanupSuppressed = true
        AppLogger.info("📊 [HISTORICAL] Energy scores cleanup suppressed during data recovery", category: .energy)
    }

    /// Re-enable cleanup after data recovery operations complete
    private func resumeCleanup() {
        cleanupSuppressed = false
        AppLogger.info("📊 [HISTORICAL] Energy scores cleanup resumed after data recovery", category: .energy)
    }

    private init() {
        // ✅ FIX: Load scores synchronously on init (before queue operations)
        // This ensures data is available immediately
        let loadedData = UserDefaults.standard.data(forKey: storageKey)
        if let data = loadedData {
            do {
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .iso8601
                let loadedScores = try decoder.decode([String: [HistoricalEnergyScore]].self, from: data)
                // Set initial scores synchronously (will be filtered/updated on queue later)
                queue.async(flags: .barrier) { [weak self] in
                    self?.scores = loadedScores
                    AppLogger.info("📊 [HISTORICAL] Initialized with \(loadedScores.count) dateKeys from UserDefaults", category: .energy)
                }
            } catch {
                AppLogger.error("Failed to load initial scores: \(error)", category: .energy)
            }
        }
        
        // Load and filter scores properly (async, but data is already in memory)
        loadScores()
        
        // Delay CloudKit sync until app is fully active to avoid TCC privacy violations
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            Task {
                await self.syncWithCloudKit()
            }
        }
    }

    // ✅ PHASE 1: Force migration to Scientific-only scores
    func forceMigrationToScientificOnly() {
        queue.async(flags: .barrier) {
            AppLogger.info("🔄 [PHASE_1] Forcing migration to Scientific-only historical scores...", category: .energy)
            self.loadScores() // Reload and apply migration filters
            AppLogger.info("✅ [PHASE_1] Migration completed - all historical scores now use Scientific method", category: .energy)
        }
    }
    
    // MARK: - Storage Operations
    
    func storeScore(_ score: HistoricalEnergyScore) {
        queue.async(flags: .barrier) {
            // ✅ TIMEZONE FIX: Normalize date to start of day in current timezone before storing
            let calendar = Calendar.current
            let timezone = TimeZone.current
            let normalizedDate = calendar.startOfDay(for: score.date)
            
            // Create normalized score with date normalized to current timezone
            let normalizedScore = HistoricalEnergyScore(
                date: normalizedDate,
                hour: score.hour,
                energyScore: score.energyScore,
                timestamp: score.timestamp,
                calculationMethod: score.calculationMethod
            )
            
            #if DEBUG
            if normalizedDate != score.date {
                AppLogger.debug("🌍 [TIMEZONE] Normalized date from \(score.date) to \(normalizedDate) in timezone \(timezone.identifier) for hour \(score.hour)", category: .energy)
            }
            #endif
            
            let dateKey = normalizedScore.dateKey
            if self.scores[dateKey] == nil {
                self.scores[dateKey] = []
            }
            
            // ✅ FIX: For past hours of today, preserve CloudKit scores after reinstall
            // Don't overwrite CloudKit data with recalculated scores
            let today = calendar.startOfDay(for: Date())
            let scoreDate = normalizedDate
            let isToday = calendar.isDate(scoreDate, inSameDayAs: today)
            let currentHour = calendar.component(.hour, from: Date())
            let isPastHour = isToday && normalizedScore.hour < currentHour
            
            if isPastHour {
                // For past hours of today, check if we already have a score (from CloudKit)
                if let existingScore = self.scores[dateKey]?.first(where: { $0.hour == normalizedScore.hour }) {
                    // We already have a score for this past hour - preserve it
                    // This prevents overwriting CloudKit data after reinstall
                    AppLogger.debug("📊 [HISTORICAL] Preserving existing score for past hour \(normalizedScore.hour) of today (existing timestamp: \(existingScore.timestamp), new timestamp: \(normalizedScore.timestamp))", category: .energy)
                    return // Don't overwrite - preserve CloudKit data
                }
            }
            
            // Remove existing score for same hour on same date
            self.scores[dateKey]?.removeAll { $0.hour == normalizedScore.hour }
            
            // Add normalized score
            self.scores[dateKey]?.append(normalizedScore)
            
            #if DEBUG
            AppLogger.debug("🌍 [TIMEZONE] Stored score for dateKey \(dateKey), hour \(normalizedScore.hour) in timezone \(timezone.identifier)", category: .energy)
            #endif

            // Keep only last 30 days
            if !self.cleanupSuppressed {
                self.cleanupOldScores()
            } else {
                AppLogger.debug("📊 [HISTORICAL] Skipping cleanup for storeScore - suppressed during recovery", category: .energy)
            }

            // Save to persistence
            self.saveScores()
            
            // Sync to CloudKit in background (non-blocking, failures are acceptable)
            Task {
                do {
                    try await self.cloudKitService.saveHistoricalEnergyScore(normalizedScore)
                } catch let error as CKError {
                    // After retries are exhausted, log as warning (not error) since we tried multiple times
                    if error.code == .serverRecordChanged {
                        AppLogger.warning("Failed to sync energy score to CloudKit after retries (conflict): \(error.localizedDescription)", category: .energy)
                    } else {
                        AppLogger.warning("Failed to sync energy score to CloudKit: \(error.localizedDescription)", category: .energy)
                    }
                } catch {
                    AppLogger.warning("Failed to sync energy score to CloudKit: \(error.localizedDescription)", category: .energy)
                }
            }
        }
    }
    
    func getScore(for date: Date, hour: Int) -> HistoricalEnergyScore? {
        // ✅ TIMEZONE FIX: Normalize date to start of day in current timezone BEFORE generating dateKey
        let calendar = Calendar.current
        let timezone = TimeZone.current
        let normalizedDate = calendar.startOfDay(for: date)
        let dateKey = HistoricalEnergyScore(date: normalizedDate, hour: hour, energyScore: 0, timestamp: Date()).dateKey
        let targetDate = normalizedDate
        
        #if DEBUG
        AppLogger.debug("🌍 [TIMEZONE] getScore - Requested date: \(date), normalized: \(normalizedDate), timezone: \(timezone.identifier), hour: \(hour)", category: .energy)
        #endif
        
        return queue.sync {
            guard let score = scores[dateKey]?.first(where: { $0.hour == hour }) else {
                #if DEBUG
                AppLogger.debug("🌍 [TIMEZONE] getScore - No score found for dateKey \(dateKey), hour \(hour)", category: .energy)
                #endif
                return nil
            }
            // ✅ Validate that the score's date matches the requested date (same day)
            let scoreDate = Calendar.current.startOfDay(for: score.date)
            guard scoreDate == targetDate else {
                AppLogger.debug("📊 [HISTORICAL] Rejecting score for hour \(hour): date mismatch (requested: \(dateKey), score date: \(score.dateKey))", category: .energy)
                return nil
            }
            
            #if DEBUG
            AppLogger.debug("🌍 [TIMEZONE] getScore - Found score for hour \(hour), date: \(score.date) in timezone \(timezone.identifier)", category: .energy)
            #endif
            
            return score
        }
    }
    
    func getScores(for date: Date) -> [HistoricalEnergyScore] {
        // ✅ TIMEZONE FIX: Normalize date to start of day in current timezone BEFORE generating dateKey
        // This ensures dateKey matches what was stored (which uses TimeZone.current)
        let calendar = Calendar.current
        let timezone = TimeZone.current
        let normalizedDate = calendar.startOfDay(for: date)
        let dateKey = HistoricalEnergyScore(date: normalizedDate, hour: 0, energyScore: 0, timestamp: Date()).dateKey
        let targetDate = normalizedDate
        
        #if DEBUG
        AppLogger.debug("🌍 [TIMEZONE] getScores - Requested date: \(date), normalized: \(normalizedDate), timezone: \(timezone.identifier), dateKey: \(dateKey)", category: .energy)
        #endif
        
        return queue.sync {
            // ✅ DEBUG: Always log when lookup fails (not just in debug mode) to help diagnose persistence issues
            let availableKeys = Array(scores.keys).sorted()
            if !availableKeys.isEmpty && !availableKeys.contains(dateKey) {
                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "yyyy-MM-dd"
                dateFormatter.timeZone = timezone
                AppLogger.warning("⚠️ [HISTORICAL] getScores() - dateKey '\(dateKey)' not found for date \(dateFormatter.string(from: date)) in timezone \(timezone.identifier). Dictionary has \(scores.count) dateKeys. Available keys: \(Array(availableKeys.prefix(20)))", category: .energy)
            } else if scores.isEmpty {
                AppLogger.warning("⚠️ [HISTORICAL] getScores() - scores dictionary is empty! This should not happen after CloudKit sync.", category: .energy)
            }

            guard let scoreList = scores[dateKey] else {
                return []
            }

            // ✅ Validate that all scores' dates match the requested date (same day)
            let filteredScores = scoreList.filter { score in
                let scoreDate = Calendar.current.startOfDay(for: score.date)
                return scoreDate == targetDate
            }
            
            if !filteredScores.isEmpty {
                AppLogger.debug("✅ [HISTORICAL] getScores() - Found \(filteredScores.count) scores for dateKey '\(dateKey)' in timezone \(timezone.identifier)", category: .energy)
            } else {
                #if DEBUG
                AppLogger.debug("🌍 [TIMEZONE] getScores() - No scores found for dateKey '\(dateKey)' after filtering in timezone \(timezone.identifier)", category: .energy)
                #endif
            }

            return filteredScores
        }
    }
    
    /// Get the latest timestamp from all stored scores
    /// Used to detect if new scores have been added since cache was created
    func getLatestScoreTimestamp() -> Date? {
        return queue.sync {
            var latestTimestamp: Date?
            for scoreList in scores.values {
                for score in scoreList {
                    if latestTimestamp == nil || score.timestamp > latestTimestamp! {
                        latestTimestamp = score.timestamp
                    }
                }
            }
            return latestTimestamp
        }
    }
    
    /// Clear all stored historical energy scores (for debugging/testing)
    func clearAllScores() {
        queue.async(flags: .barrier) {
            self.scores = [:]
            DispatchQueue.main.async {
                UserDefaults.standard.removeObject(forKey: self.storageKey)
                AppLogger.info("✅ Cleared all historical energy scores", category: .energy)
            }
        }
    }
    
    private func cleanupOldScores() {
        // Keep data since onboarding, not just 30 days
        guard let onboardingDate = UserPreferencesManager.shared.onboardingCompletionDate else {
            // Fallback to 30 days if no onboarding date
            let cutoffDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.timeZone = TimeZone.current
            let cutoffKey = formatter.string(from: cutoffDate)

            // ✅ DEBUG: Log cleanup decision
            let beforeCount = scores.count
            let allKeys = Array(scores.keys).sorted()
            let affectedKeys = scores.keys.filter { $0 < cutoffKey }
            AppLogger.debug("📊 [HISTORICAL] Cleanup: cutoff=\(cutoffKey), all keys: \(allKeys)", category: .energy)
            AppLogger.debug("📊 [HISTORICAL] Cleanup: removing \(affectedKeys.count) old keys: \(affectedKeys.sorted())", category: .energy)

            // ✅ SAFETY: Preserve at least last 7 days regardless of 30-day fallback
            let safetyDate = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
            let safetyKey = formatter.string(from: safetyDate)
            let finalCutoffKey = min(cutoffKey, safetyKey)

            AppLogger.debug("📊 [HISTORICAL] Cleanup: safety cutoff=\(safetyKey), final cutoff=\(finalCutoffKey)", category: .energy)

            scores = scores.filter { key, _ in
                key >= finalCutoffKey
            }

            let afterCount = scores.count
            AppLogger.debug("📊 [HISTORICAL] Cleanup: \(beforeCount) -> \(afterCount) keys remaining", category: .energy)
            return
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        let onboardingKey = formatter.string(from: onboardingDate)

        // ✅ DEBUG: Log cleanup decision for onboarding date
        let beforeCount = scores.count
        let allKeys = Array(scores.keys).sorted()
        let affectedKeys = scores.keys.filter { $0 < onboardingKey }
        AppLogger.debug("📊 [HISTORICAL] Cleanup: onboarding cutoff=\(onboardingKey), all keys: \(allKeys)", category: .energy)
        AppLogger.debug("📊 [HISTORICAL] Cleanup: removing \(affectedKeys.count) old keys: \(affectedKeys.sorted())", category: .energy)

        // ✅ SAFETY: Preserve at least last 7 days regardless of onboarding date
        let safetyDate = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let safetyKey = formatter.string(from: safetyDate)
        let finalCutoffKey = min(onboardingKey, safetyKey)

        AppLogger.debug("📊 [HISTORICAL] Cleanup: safety cutoff=\(safetyKey), final cutoff=\(finalCutoffKey)", category: .energy)

        scores = scores.filter { key, _ in
            key >= finalCutoffKey
        }

        let afterCount = scores.count
        AppLogger.debug("📊 [HISTORICAL] Cleanup: \(beforeCount) -> \(afterCount) keys remaining: \(Array(scores.keys).sorted())", category: .energy)
    }
    
    private func loadScores() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            AppLogger.debug("📊 [HISTORICAL] No stored historical energy scores found in UserDefaults", category: .energy)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var loadedScores = try decoder.decode([String: [HistoricalEnergyScore]].self, from: data)
            
            // ✅ DEBUG: Log initial state before filtering
            let initialTotalScores = loadedScores.values.reduce(0) { $0 + $1.count }
            let initialDateKeys = Array(loadedScores.keys).sorted()
            AppLogger.info("📊 [HISTORICAL] Loading scores from UserDefaults: \(initialTotalScores) total scores across \(initialDateKeys.count) dates", category: .energy)
            AppLogger.debug("📊 [HISTORICAL] Initial dateKeys: \(initialDateKeys)", category: .energy)
            
            // ✅ PHASE 1 MIGRATION: Clear all non-Scientific scores (legacy + mitochondrial)
            // ✅ FIX: Preserve CloudKit scores that don't have calculationMethod
            // CloudKit-synced scores are historical data and should be preserved even if method is missing
            // Only filter out scores with explicit "Mitochondrial" method or scores that are clearly legacy
            var hasLegacyScores = false
            var totalLegacyCount = 0
            var preservedScoresWithoutMethod = 0
            let today = Calendar.current.startOfDay(for: Date())
            
            for (dateKey, scoreList) in loadedScores {
                let beforeCount = scoreList.count
                
                // ✅ DEBUG: Log score methods for this dateKey
                let methodsCount = Dictionary(grouping: scoreList, by: { $0.calculationMethod ?? "nil" })
                AppLogger.debug("📊 [HISTORICAL] DateKey \(dateKey): \(beforeCount) scores - Methods: \(methodsCount.mapValues { $0.count })", category: .energy)
                
                // Filter out scores with "Mitochondrial" method
                // Preserve scores without method if they appear to be historical/CloudKit data (date is before today)
                let filtered = scoreList.filter { score in
                    guard let method = score.calculationMethod else {
                        // No method: preserve if it's historical data (likely from CloudKit)
                        let scoreDate = Calendar.current.startOfDay(for: score.date)
                        let isHistorical = scoreDate < today
                        if !isHistorical {
                            AppLogger.debug("📊 [HISTORICAL] Filtering out recent score without method: dateKey=\(dateKey), date=\(score.date)", category: .energy)
                        }
                        return isHistorical // Historical scores without method are preserved
                    }
                    // Filter out "Mitochondrial" method, keep "Scientific"
                    if method == "Mitochondrial" {
                        AppLogger.debug("📊 [HISTORICAL] Filtering out Mitochondrial score: dateKey=\(dateKey)", category: .energy)
                        return false
                    }
                    return method == "Scientific"
                }
                
                // ✅ FIX: Update preserved scores without method to have "Scientific" method
                // This ensures they pass future filters and are properly categorized
                let updatedFiltered = filtered.map { score -> HistoricalEnergyScore in
                    if score.calculationMethod == nil {
                        // Count preserved scores
                        preservedScoresWithoutMethod += 1
                        AppLogger.debug("📊 [HISTORICAL] Preserving historical score without method: dateKey=\(dateKey), hour=\(score.hour), date=\(score.date)", category: .energy)
                        // Create new score with "Scientific" method
                        return HistoricalEnergyScore(
                            date: score.date,
                            hour: score.hour,
                            energyScore: score.energyScore,
                            timestamp: score.timestamp,
                            calculationMethod: "Scientific"
                        )
                    }
                    return score
                }
                
                let afterCount = updatedFiltered.count
                if beforeCount > afterCount {
                    hasLegacyScores = true
                    totalLegacyCount += (beforeCount - afterCount)
                    AppLogger.debug("📊 [HISTORICAL] DateKey \(dateKey): Filtered \(beforeCount) -> \(afterCount) scores (removed \(beforeCount - afterCount))", category: .energy)
                } else if beforeCount < afterCount {
                    AppLogger.warning("📊 [HISTORICAL] DateKey \(dateKey): Score count increased? \(beforeCount) -> \(afterCount)", category: .energy)
                } else if !updatedFiltered.isEmpty && updatedFiltered.count == filtered.count {
                    // Scores were preserved and updated
                    AppLogger.debug("📊 [HISTORICAL] DateKey \(dateKey): Preserved \(afterCount) scores (updated method for historical scores)", category: .energy)
                }
                
                // Update the list (even if count didn't change, to add method to preserved scores)
                if !updatedFiltered.isEmpty {
                    loadedScores[dateKey] = updatedFiltered
                } else {
                    AppLogger.debug("📊 [HISTORICAL] DateKey \(dateKey): All scores filtered out, removing dateKey", category: .energy)
                }
            }
            
            // Remove empty date entries
            let beforeDateKeyCount = loadedScores.count
            loadedScores = loadedScores.filter { !$0.value.isEmpty }
            let afterDateKeyCount = loadedScores.count
            
            // ✅ DEBUG: Log final state
            let finalTotalScores = loadedScores.values.reduce(0) { $0 + $1.count }
            let finalDateKeys = Array(loadedScores.keys).sorted()
            AppLogger.info("📊 [HISTORICAL] After filtering: \(finalTotalScores) total scores across \(finalDateKeys.count) dates (removed \(beforeDateKeyCount - afterDateKeyCount) empty dateKeys)", category: .energy)
            AppLogger.debug("📊 [HISTORICAL] Final dateKeys: \(finalDateKeys)", category: .energy)
            
            // ✅ FIX: Merge loaded scores with existing in-memory scores instead of replacing
            // This prevents data loss when switching months - preserve in-memory data that might not be in UserDefaults yet
            queue.async(flags: .barrier) { [weak self] in
                guard let self = self else { return }
                
                // Merge: Keep existing scores, add/update from loaded scores
                // This ensures we don't lose data that's in memory but not yet saved to UserDefaults
                let existingKeys = Set(self.scores.keys)
                let loadedKeys = Set(loadedScores.keys)
                let keysToAdd = loadedKeys.subtracting(existingKeys)
                let keysToUpdate = loadedKeys.intersection(existingKeys)
                
                // Add new keys from loaded data
                for key in keysToAdd {
                    self.scores[key] = loadedScores[key]
                }
                
                // Update existing keys (merge scores, keeping both)
                for key in keysToUpdate {
                    if let existingScores = self.scores[key], let loadedScoresForKey = loadedScores[key] {
                        // Merge: combine both lists, removing duplicates by hour
                        var mergedScores = existingScores
                        for loadedScore in loadedScoresForKey {
                            // Remove existing score for same hour, then add loaded score
                            mergedScores.removeAll { $0.hour == loadedScore.hour }
                            mergedScores.append(loadedScore)
                        }
                        self.scores[key] = mergedScores
                    } else {
                        self.scores[key] = loadedScores[key]
                    }
                }
                
                AppLogger.info("📊 [HISTORICAL] Merged scores: \(existingKeys.count) existing keys, \(keysToAdd.count) new keys added, \(keysToUpdate.count) keys updated. Total: \(self.scores.count) dateKeys", category: .energy)
                
                if hasLegacyScores {
                    AppLogger.info("✅ Loaded historical energy scores for \(self.scores.count) days (cleared \(totalLegacyCount) legacy/non-Scientific scores, preserved \(preservedScoresWithoutMethod) historical scores without method)", category: .energy)
                    // Save the cleaned scores (with preserved scores now having method set)
                    if !self.scores.isEmpty {
                        self.saveScores()
                    }
                } else if preservedScoresWithoutMethod > 0 {
                    AppLogger.info("✅ Loaded historical energy scores for \(self.scores.count) days (preserved and updated \(preservedScoresWithoutMethod) historical scores without method)", category: .energy)
                    // Save the updated scores (with method now set)
                    if !self.scores.isEmpty {
                        self.saveScores()
                    }
                } else {
                    AppLogger.info("✅ Loaded historical energy scores for \(self.scores.count) days", category: .energy)
                }
            }
        } catch {
            AppLogger.error("Failed to load historical energy scores: \(error)", category: .energy)
            queue.async(flags: .barrier) { [weak self] in
                self?.scores = [:]
            }
        }
    }
    
    private func saveScores() {
        DispatchQueue.global(qos: .utility).async {
            do {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                let data = try encoder.encode(self.scores)
                
                DispatchQueue.main.async {
                    UserDefaults.standard.set(data, forKey: self.storageKey)
                    AppLogger.debug("💾 Saved historical energy scores", category: .energy)
                }
            } catch {
                AppLogger.error("Failed to save historical energy scores: \(error)", category: .energy)
            }
        }
    }
    
    // MARK: - CloudKit Sync
    
    /// Sync with CloudKit: download from iCloud and merge with local data
    private func syncWithCloudKit() async {
        // ✅ Suppress cleanup during entire sync operation to preserve historical data
        suppressCleanup()

        // Check if CloudKit is available
        do {
            let accountStatus = try await cloudKitService.checkAccountStatus()
            guard accountStatus == .available else {
                AppLogger.debug("CloudKit not available, skipping sync", category: .energy)
                return
            }
        } catch {
            AppLogger.error("Failed to check CloudKit account status: \(error)", category: .energy)
            return
        }
        
        // Check if we've already synced (migration)
        let hasSynced = UserDefaults.standard.bool(forKey: cloudKitSyncKey)
        
        if !hasSynced {
            // First time: upload existing local data to CloudKit
            await uploadLocalDataToCloudKit()
            UserDefaults.standard.set(true, forKey: cloudKitSyncKey)
        }
        
        // Download from CloudKit and merge
        await downloadFromCloudKit()

        // ✅ Resume cleanup after sync operation completes
        resumeCleanup()
    }
    
    /// Upload existing local data to CloudKit (one-time migration)
    private func uploadLocalDataToCloudKit() async {
        AppLogger.info("📤 Uploading local historical energy scores to iCloud...", category: .energy)
        
        let allScores = queue.sync {
            return scores.values.flatMap { $0 }
        }
        
        guard !allScores.isEmpty else {
            AppLogger.debug("No local energy scores to upload", category: .energy)
            return
        }
        
        var uploadedCount = 0
        for score in allScores {
            do {
                try await cloudKitService.saveHistoricalEnergyScore(score)
                uploadedCount += 1
            } catch {
                AppLogger.error("Failed to upload energy score: \(error)", category: .energy)
            }
        }
        
        AppLogger.info("✅ Uploaded \(uploadedCount) historical energy scores to iCloud", category: .energy)
    }
    
    /// Download from CloudKit and merge with local data
    private func downloadFromCloudKit() async {
        AppLogger.info("📥 Downloading historical energy scores from iCloud...", category: .energy)
        
        do {
            let cloudScores = try await cloudKitService.fetchAllHistoricalEnergyScores()
            
            guard !cloudScores.isEmpty else {
                AppLogger.debug("No energy scores found in iCloud", category: .energy)
                return
            }
            
            // Merge with local data (CloudKit takes precedence for conflicts)
            // Capture cloudScores to avoid Sendable issues
            let scoresToMerge = cloudScores

            // ✅ DEBUG: Log what we're about to merge
            AppLogger.info("📊 [HISTORICAL] Merging \(scoresToMerge.count) scores from CloudKit...", category: .energy)
            let dateKeysFromCloud = Set(scoresToMerge.map { $0.dateKey }).sorted()
            AppLogger.info("📊 [HISTORICAL] CloudKit dateKeys: \(dateKeysFromCloud)", category: .energy)
            
            // ✅ DEBUG: Log score count per dateKey
            let scoresByDate = Dictionary(grouping: scoresToMerge, by: { $0.dateKey })
            for (dateKey, scores) in scoresByDate.sorted(by: { $0.key < $1.key }) {
                AppLogger.info("📊 [HISTORICAL] CloudKit dateKey \(dateKey): \(scores.count) scores (hours: \(scores.map { $0.hour }.sorted()))", category: .energy)
            }

            queue.async(flags: .barrier) { [weak self] in
                guard let self = self else { return }
                var mergedCount = 0
                var dateKeyCount: [String: Int] = [:]
                var scoresWithMethodSet = 0

                for cloudScore in scoresToMerge {
                    // ✅ FIX: Use the dateKey from the cloudScore, but verify it matches normalized date
                    // This ensures consistency between storage and lookup
                    let cloudDateKey = cloudScore.dateKey
                    let normalizedCloudDate = Calendar.current.startOfDay(for: cloudScore.date)
                    let verifiedDateKey = HistoricalEnergyScore(date: normalizedCloudDate, hour: 0, energyScore: 0, timestamp: Date()).dateKey
                    
                    // Use verified dateKey (should match cloudDateKey, but verify)
                    let dateKey = verifiedDateKey
                    if cloudDateKey != verifiedDateKey {
                        AppLogger.warning("⚠️ [HISTORICAL] DateKey mismatch for cloudScore: cloudKey=\(cloudDateKey), verifiedKey=\(verifiedDateKey), date=\(cloudScore.date)", category: .energy)
                    }
                    
                    dateKeyCount[dateKey, default: 0] += 1

                    if self.scores[dateKey] == nil {
                        self.scores[dateKey] = []
                    }

                    // Remove existing score for same hour on same date
                    self.scores[dateKey]?.removeAll { $0.hour == cloudScore.hour }

                    // ✅ FIX: Preserve CloudKit scores by setting calculationMethod if missing
                    // This ensures CloudKit-synced scores pass the filter in loadScores()
                    // Also ensure the date is normalized to match lookup behavior
                    let scoreToAdd: HistoricalEnergyScore
                    if cloudScore.calculationMethod == nil {
                        // Create new score with "Scientific" method and normalized date
                        scoreToAdd = HistoricalEnergyScore(
                            date: normalizedCloudDate, // Use normalized date for consistency
                            hour: cloudScore.hour,
                            energyScore: cloudScore.energyScore,
                            timestamp: cloudScore.timestamp,
                            calculationMethod: "Scientific"
                        )
                        scoresWithMethodSet += 1
                    } else {
                        // Even if method exists, normalize the date
                        if Calendar.current.startOfDay(for: cloudScore.date) != normalizedCloudDate {
                            scoreToAdd = HistoricalEnergyScore(
                                date: normalizedCloudDate,
                                hour: cloudScore.hour,
                                energyScore: cloudScore.energyScore,
                                timestamp: cloudScore.timestamp,
                                calculationMethod: cloudScore.calculationMethod
                            )
                        } else {
                            scoreToAdd = cloudScore
                        }
                    }

                    // Add cloud score (with method set if it was missing)
                    self.scores[dateKey]?.append(scoreToAdd)
                    mergedCount += 1
                }
                
                if scoresWithMethodSet > 0 {
                    AppLogger.info("📊 [HISTORICAL] Set calculationMethod='Scientific' for \(scoresWithMethodSet) CloudKit scores that were missing it", category: .energy)
                }

                // ✅ DEBUG: Log merge results
                AppLogger.info("📊 [HISTORICAL] Merge summary: \(dateKeyCount)", category: .energy)
                let finalKeys = Array(self.scores.keys).sorted()
                AppLogger.info("📊 [HISTORICAL] Total available dateKeys after merge: \(finalKeys) (count: \(finalKeys.count))", category: .energy)
                
                // ✅ DEBUG: Verify the merged data is actually in the dictionary
                for (key, count) in dateKeyCount.sorted(by: { $0.key < $1.key }) {
                    if let actualScores = self.scores[key] {
                        if actualScores.count != count {
                            AppLogger.warning("⚠️ [HISTORICAL] Mismatch for \(key): expected \(count) scores, found \(actualScores.count)", category: .energy)
                        }
                    } else {
                        AppLogger.error("❌ [HISTORICAL] dateKey \(key) missing from scores dictionary after merge!", category: .energy)
                    }
                }

                // ✅ SKIP CLEANUP during CloudKit sync to preserve ALL historical data
                // Cleanup will only run during regular operations (storeScore), not during data recovery
                AppLogger.info("📊 [HISTORICAL] Skipping cleanup during CloudKit sync to preserve all historical data", category: .energy)

                // ✅ FIX: Save merged data synchronously to ensure it's persisted before monthly view reads it
                // This prevents race conditions where monthly view reads from UserDefaults before save completes
                // Use a semaphore to wait for save completion (avoiding deadlock from main.sync in async context)
                let saveSemaphore = DispatchSemaphore(value: 0)
                var saveError: Error?
                
                do {
                    let encoder = JSONEncoder()
                    encoder.dateEncodingStrategy = .iso8601
                    let data = try encoder.encode(self.scores)
                    
                    // Save on main queue and signal completion
                    DispatchQueue.main.async {
                        UserDefaults.standard.set(data, forKey: self.storageKey)
                        AppLogger.info("💾 [HISTORICAL] Saved \(self.scores.count) dateKeys to UserDefaults (synchronous save after CloudKit merge)", category: .energy)
                        saveSemaphore.signal()
                    }
                    
                    // Wait for save to complete (with timeout to avoid infinite wait)
                    let timeout = DispatchTime.now() + .seconds(5)
                    if saveSemaphore.wait(timeout: timeout) == .timedOut {
                        AppLogger.warning("⚠️ [HISTORICAL] Save operation timed out, but continuing", category: .energy)
                    }
                } catch {
                    saveError = error
                    AppLogger.error("Failed to encode historical energy scores after CloudKit merge: \(error)", category: .energy)
                    saveSemaphore.signal() // Signal to continue even on error
                }
                
                if saveError != nil {
                    // Fallback to async save
                    self.saveScores()
                }

                AppLogger.info("✅ Merged \(mergedCount) energy scores from iCloud", category: .energy)

                // ✅ VALIDATION: Log final state after merge and cleanup
                DispatchQueue.main.async {
                    self.validateDataIntegrity()
                }
            }
        } catch {
            AppLogger.error("Failed to download energy scores from CloudKit: \(error)", category: .energy)
        }
    }
    
    /// Manually trigger CloudKit sync (for testing or user-initiated sync)
    func manualSyncWithCloudKit() async {
        await syncWithCloudKit()
    }

    /// Force full re-sync from CloudKit (clears local data first)
    func forceResyncFromCloudKit() async {
        AppLogger.info("🔄 [HISTORICAL] Force re-sync: Clearing local scores and re-downloading from CloudKit", category: .energy)

        // Clear local data
        queue.async(flags: .barrier) {
            self.scores = [:]
            self.saveScores()
        }

        // Reset sync flag to force re-download
        UserDefaults.standard.set(false, forKey: cloudKitSyncKey)

        // Re-sync everything
        await syncWithCloudKit()

        AppLogger.info("✅ [HISTORICAL] Force re-sync completed", category: .energy)
    }

    /// Validate data integrity and log current state (for debugging)
    func validateDataIntegrity() {
        queue.sync {
            let totalScores = scores.values.reduce(0) { $0 + $1.count }
            let dateKeys = Array(scores.keys).sorted()
            let today = Date()
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            formatter.timeZone = TimeZone.current
            let todayKey = formatter.string(from: today)

            AppLogger.info("📊 [VALIDATION] Historical Energy Scores State:", category: .energy)
            AppLogger.info("📊 [VALIDATION] - Total dates: \(scores.count)", category: .energy)
            AppLogger.info("📊 [VALIDATION] - Total scores: \(totalScores)", category: .energy)
            AppLogger.info("📊 [VALIDATION] - Today's key: \(todayKey)", category: .energy)
            AppLogger.info("📊 [VALIDATION] - Available date keys: \(dateKeys)", category: .energy)
            AppLogger.info("📊 [VALIDATION] - Has today's data: \(scores[todayKey] != nil)", category: .energy)

            if let todaysScores = scores[todayKey] {
                AppLogger.info("📊 [VALIDATION] - Today's score count: \(todaysScores.count)", category: .energy)
            }
        }
    }
}

