import Foundation
import CloudKit

private let _dateKeyFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.timeZone = TimeZone.current
    return f
}()

// MARK: - Historical Energy Score Storage
struct HistoricalEnergyScore: Codable {
    let date: Date
    let hour: Int
    let energyScore: Double
    let timestamp: Date
    let calculationMethod: String? // Track which system was used: "Scientific" or "TCM"

    var dateKey: String { _dateKeyFormatter.string(from: date) }
    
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
    private var lastCleanupDate: Date = .distantPast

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
            let calendar = Calendar.current
            let normalizedDate = calendar.startOfDay(for: score.date)
            
            // Create normalized score with date normalized to current timezone
            let normalizedScore = HistoricalEnergyScore(
                date: normalizedDate,
                hour: score.hour,
                energyScore: score.energyScore,
                timestamp: score.timestamp,
                calculationMethod: score.calculationMethod
            )
            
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
                if self.scores[dateKey]?.first(where: { $0.hour == normalizedScore.hour }) != nil {
                    return
                }
            }
            
            // Remove existing score for same hour on same date
            self.scores[dateKey]?.removeAll { $0.hour == normalizedScore.hour }
            
            self.scores[dateKey]?.append(normalizedScore)

            self.cleanupOldScores()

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
        let calendar = Calendar.current
        let normalizedDate = calendar.startOfDay(for: date)
        let dateKey = HistoricalEnergyScore(date: normalizedDate, hour: hour, energyScore: 0, timestamp: Date()).dateKey
        let targetDate = normalizedDate
        
        return queue.sync {
            guard let score = scores[dateKey]?.first(where: { $0.hour == hour }) else {
                return nil
            }
            let scoreDate = Calendar.current.startOfDay(for: score.date)
            guard scoreDate == targetDate else { return nil }
            return score
        }
    }
    
    func getScores(for date: Date) -> [HistoricalEnergyScore] {
        let calendar = Calendar.current
        let normalizedDate = calendar.startOfDay(for: date)
        let dateKey = HistoricalEnergyScore(date: normalizedDate, hour: 0, energyScore: 0, timestamp: Date()).dateKey
        let targetDate = normalizedDate
        
        return queue.sync {
            guard let scoreList = scores[dateKey] else {
                return []
            }
            return scoreList.filter { score in
                Calendar.current.startOfDay(for: score.date) == targetDate
            }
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
        let now = Date()
        guard now.timeIntervalSince(lastCleanupDate) > 3600 else { return }
        lastCleanupDate = now

        // 365-day rolling window preserves CloudKit-synced historical data.
        // Previous onboardingDate-based cutoff destroyed data from reinstalls/new devices.
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -365, to: now) ?? now
        let cutoffKey = _dateKeyFormatter.string(from: cutoffDate)

        let removedKeys = scores.keys.filter { $0 < cutoffKey }.sorted()
        scores = scores.filter { key, _ in key >= cutoffKey }

        if !removedKeys.isEmpty {
            AppLogger.debug("[SYNC_DIAG] cleanupOldScores evicted \(removedKeys.count) keys | remaining=\(scores.count) cutoff=\(cutoffKey)", category: .energy)
        }
    }
    
    private func loadScores() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            var loadedScores = try decoder.decode([String: [HistoricalEnergyScore]].self, from: data)
            
            // PHASE 1 MIGRATION: filter non-Scientific scores, preserve CloudKit historical data
            var hasLegacyScores = false
            var totalLegacyCount = 0
            var preservedScoresWithoutMethod = 0
            let today = Calendar.current.startOfDay(for: Date())
            
            for (dateKey, scoreList) in loadedScores {
                let beforeCount = scoreList.count
                
                let filtered = scoreList.filter { score in
                    guard let method = score.calculationMethod else {
                        let scoreDate = Calendar.current.startOfDay(for: score.date)
                        return scoreDate < today
                    }
                    if method == "Mitochondrial" { return false }
                    return method == "Scientific"
                }
                
                let updatedFiltered = filtered.map { score -> HistoricalEnergyScore in
                    if score.calculationMethod == nil {
                        preservedScoresWithoutMethod += 1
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
                }
                
                if !updatedFiltered.isEmpty {
                    loadedScores[dateKey] = updatedFiltered
                }
            }
            
            loadedScores = loadedScores.filter { !$0.value.isEmpty }
            
            // Merge loaded scores with existing in-memory scores to prevent data loss
            queue.async(flags: .barrier) { [weak self] in
                guard let self = self else { return }
                
                let existingKeys = Set(self.scores.keys)
                let loadedKeys = Set(loadedScores.keys)
                let keysToAdd = loadedKeys.subtracting(existingKeys)
                let keysToUpdate = loadedKeys.intersection(existingKeys)
                
                for key in keysToAdd {
                    self.scores[key] = loadedScores[key]
                }
                
                for key in keysToUpdate {
                    if let existingScores = self.scores[key], let loadedScoresForKey = loadedScores[key] {
                        var mergedScores = existingScores
                        for loadedScore in loadedScoresForKey {
                            mergedScores.removeAll { $0.hour == loadedScore.hour }
                            mergedScores.append(loadedScore)
                        }
                        self.scores[key] = mergedScores
                    } else {
                        self.scores[key] = loadedScores[key]
                    }
                }
                
                AppLogger.info("[SYNC_DIAG] loadScores merged: \(keysToAdd.count) new + \(keysToUpdate.count) updated = \(self.scores.count) total keys", category: .energy)
                
                if hasLegacyScores || preservedScoresWithoutMethod > 0 {
                    if !self.scores.isEmpty {
                        self.saveScores()
                    }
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
                }
            } catch {
                AppLogger.error("Failed to save historical energy scores: \(error)", category: .energy)
            }
        }
    }
    
    // MARK: - CloudKit Sync
    
    /// Sync with CloudKit: download from iCloud and merge with local data
    private func syncWithCloudKit() async {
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
        
        await downloadFromCloudKit()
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
        do {
            var totalMerged = 0

            try await cloudKitService.fetchAllHistoricalEnergyScores { [weak self] batchScores in
                guard let self = self, !batchScores.isEmpty else { return }

                self.queue.async(flags: .barrier) { [weak self] in
                    guard let self = self else { return }
                    var mergedCount = 0

                    for cloudScore in batchScores {
                        let normalizedCloudDate = Calendar.current.startOfDay(for: cloudScore.date)
                        let dateKey = HistoricalEnergyScore(date: normalizedCloudDate, hour: 0, energyScore: 0, timestamp: Date()).dateKey

                        if self.scores[dateKey] == nil {
                            self.scores[dateKey] = []
                        }

                        self.scores[dateKey]?.removeAll { $0.hour == cloudScore.hour }

                        let scoreToAdd: HistoricalEnergyScore
                        if cloudScore.calculationMethod == nil {
                            scoreToAdd = HistoricalEnergyScore(
                                date: normalizedCloudDate,
                                hour: cloudScore.hour,
                                energyScore: cloudScore.energyScore,
                                timestamp: cloudScore.timestamp,
                                calculationMethod: "Scientific"
                            )
                        } else if Calendar.current.startOfDay(for: cloudScore.date) != normalizedCloudDate {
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

                        self.scores[dateKey]?.append(scoreToAdd)
                        mergedCount += 1
                    }

                    totalMerged += mergedCount

                    // Save after each batch (async)
                    self.saveScores()
                }
            }

            // After all batches: final sync save and validation
            queue.async(flags: .barrier) { [weak self] in
                guard let self = self else { return }

                AppLogger.info("[SYNC_DIAG] CloudKit energy score download complete: merged \(totalMerged) scores, \(self.scores.count) total keys", category: .energy)

                // Final synchronous save to ensure data is persisted before monthly view reads it
                let saveSemaphore = DispatchSemaphore(value: 0)
                var saveError: Error?

                do {
                    let encoder = JSONEncoder()
                    encoder.dateEncodingStrategy = .iso8601
                    let data = try encoder.encode(self.scores)

                    DispatchQueue.main.async {
                        UserDefaults.standard.set(data, forKey: self.storageKey)
                        saveSemaphore.signal()
                    }

                    let timeout = DispatchTime.now() + .seconds(5)
                    if saveSemaphore.wait(timeout: timeout) == .timedOut {
                        AppLogger.warning("[SYNC_DIAG] Save operation timed out after CloudKit merge", category: .energy)
                    }
                } catch {
                    saveError = error
                    AppLogger.error("Failed to encode historical energy scores after CloudKit merge: \(error)", category: .energy)
                    saveSemaphore.signal()
                }

                if saveError != nil {
                    self.saveScores()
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

    func validateDataIntegrity() {
        queue.sync {
            let totalScores = scores.values.reduce(0) { $0 + $1.count }
            let todayKey = _dateKeyFormatter.string(from: Date())
            AppLogger.info("[SYNC_DIAG] HESM state: \(scores.count) keys, \(totalScores) scores, today(\(todayKey))=\(scores[todayKey]?.count ?? 0)", category: .energy)
        }
    }
}

