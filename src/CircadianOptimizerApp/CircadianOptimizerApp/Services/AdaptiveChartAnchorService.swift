import Foundation

/// Computes a stable, user-reachable chart normalization anchor.
/// The anchor tracks high historical performance slowly so 100% feels achievable
/// without shifting dramatically from one day to the next.
final class AdaptiveChartAnchorService {
    static let shared = AdaptiveChartAnchorService()

    private let anchorStorageKey = "adaptiveChartAnchor.v1"
    private let computedAtStorageKey = "adaptiveChartAnchorComputedAt.v1"
    private let lock = NSLock()

    private var cachedAnchor: Double
    private var cachedLatestScoreTimestamp: Date?
    private var lastComputationAt: Date

    private init() {
        let savedAnchor = UserDefaults.standard.double(forKey: anchorStorageKey)
        self.cachedAnchor = savedAnchor > 0 ? savedAnchor : AppConstants.EnergyScoring.chartNormalizationAnchor

        let savedComputedAt = UserDefaults.standard.object(forKey: computedAtStorageKey) as? Date
        self.lastComputationAt = savedComputedAt ?? .distantPast
    }

    func currentAnchor() -> Double {
        guard AppConstants.EnergyScoring.adaptiveChartAnchorEnabled else {
            return AppConstants.EnergyScoring.chartNormalizationAnchor
        }

        let manager = HistoricalEnergyScoreManager.shared
        let latestTimestamp = manager.getLatestScoreTimestamp()

        lock.lock()
        defer { lock.unlock() }

        // Fast path: no new data and recently computed.
        if latestTimestamp == cachedLatestScoreTimestamp,
           Date().timeIntervalSince(lastComputationAt) < 300 {
            return cachedAnchor
        }

        let targetAnchor = computeTargetAnchor()
        let alpha = AppConstants.EnergyScoring.adaptiveAnchorSmoothingAlpha
        let smoothed = cachedAnchor + alpha * (targetAnchor - cachedAnchor)
        let clamped = clamp(
            smoothed,
            min: AppConstants.EnergyScoring.adaptiveAnchorMin,
            max: AppConstants.EnergyScoring.adaptiveAnchorMax
        )

        cachedAnchor = clamped
        cachedLatestScoreTimestamp = latestTimestamp
        lastComputationAt = Date()

        UserDefaults.standard.set(clamped, forKey: anchorStorageKey)
        UserDefaults.standard.set(lastComputationAt, forKey: computedAtStorageKey)

        #if DEBUG
        AppLogger.debug(
            "📊 [ANCHOR_ADAPTIVE] target=\(String(format: "%.2f", targetAnchor)) smoothed=\(String(format: "%.2f", clamped))",
            category: .energy
        )
        #endif

        return clamped
    }

    private func computeTargetAnchor() -> Double {
        let manager = HistoricalEnergyScoreManager.shared
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        var samples: [Double] = []
        let windowDays = AppConstants.EnergyScoring.adaptiveAnchorWindowDays

        for dayOffset in 0..<windowDays {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let dayScores = manager.getScores(for: date)

            // Use active/daytime hours only to avoid sleep-floor bias.
            for score in dayScores where score.hour >= 6 && score.hour < 22 {
                let value = score.energyScore
                if value.isFinite && value > 0.5 {
                    samples.append(value)
                }
            }
        }

        guard samples.count >= AppConstants.EnergyScoring.adaptiveAnchorMinSamples else {
            return AppConstants.EnergyScoring.chartNormalizationAnchor
        }

        let percentile = AppConstants.EnergyScoring.adaptiveAnchorPercentile
        return percentileValue(samples, p: percentile)
    }

    private func percentileValue(_ values: [Double], p: Double) -> Double {
        guard !values.isEmpty else { return AppConstants.EnergyScoring.chartNormalizationAnchor }
        let sorted = values.sorted()
        let clampedP = max(0.0, min(1.0, p))
        let position = Double(sorted.count - 1) * clampedP
        let lowerIndex = Int(floor(position))
        let upperIndex = Int(ceil(position))

        if lowerIndex == upperIndex {
            return sorted[lowerIndex]
        }

        let lowerValue = sorted[lowerIndex]
        let upperValue = sorted[upperIndex]
        let fraction = position - Double(lowerIndex)
        return lowerValue + (upperValue - lowerValue) * fraction
    }
}

