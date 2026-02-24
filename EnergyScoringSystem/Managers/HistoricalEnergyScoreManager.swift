import Foundation

// MARK: - Historical Energy Score Storage
struct HistoricalEnergyScore: Codable {
    let date: Date
    let hour: Int
    let energyScore: Double
    let timestamp: Date
    
    var dateKey: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

// MARK: - Historical Energy Score Manager
/// Manages storage and retrieval of historical energy scores
/// Stores calculated energy scores by date and hour for chart visualization
class HistoricalEnergyScoreManager {
    static let shared = HistoricalEnergyScoreManager()
    
    private let storageKey = "historicalEnergyScores.v1"
    private var scores: [String: [HistoricalEnergyScore]] = [:] // [dateKey: [scores]]
    private let queue = DispatchQueue(label: "com.circadianoptimizer.historicalEnergyScores", attributes: .concurrent)
    
    private init() {
        loadScores()
    }
    
    // MARK: - Storage Operations
    
    func storeScore(_ score: HistoricalEnergyScore) {
        queue.async(flags: .barrier) {
            let dateKey = score.dateKey
            if self.scores[dateKey] == nil {
                self.scores[dateKey] = []
            }
            
            // Remove existing score for same hour on same date
            self.scores[dateKey]?.removeAll { $0.hour == score.hour }
            
            // Add new score
            self.scores[dateKey]?.append(score)
            
            // Keep only last 30 days
            self.cleanupOldScores()
            
            // Save to persistence
            self.saveScores()
        }
    }
    
    func getScore(for date: Date, hour: Int) -> HistoricalEnergyScore? {
        let dateKey = HistoricalEnergyScore(date: date, hour: hour, energyScore: 0, timestamp: Date()).dateKey
        return queue.sync {
            return scores[dateKey]?.first { $0.hour == hour }
        }
    }
    
    func getScores(for date: Date) -> [HistoricalEnergyScore] {
        let dateKey = HistoricalEnergyScore(date: date, hour: 0, energyScore: 0, timestamp: Date()).dateKey
        return queue.sync {
            return scores[dateKey] ?? []
        }
    }
    
    private func cleanupOldScores() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let cutoffKey = formatter.string(from: cutoffDate)
        
        scores = scores.filter { key, _ in
            key >= cutoffKey
        }
    }
    
    private func loadScores() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            AppLogger.debug("No stored historical energy scores found", category: .energy)
            return
        }
        
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            scores = try decoder.decode([String: [HistoricalEnergyScore]].self, from: data)
            AppLogger.info("✅ Loaded historical energy scores for \(scores.count) days", category: .energy)
        } catch {
            AppLogger.error("Failed to load historical energy scores: \(error)", category: .energy)
            scores = [:]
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
}

