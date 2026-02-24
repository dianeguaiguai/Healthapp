import Foundation
import WidgetKit

// MARK: - Widget Data Model (Widget Extension Only)
struct WidgetEnergyData: Codable {
    let energyPercentage: Int
    let energyScore: Double
    let energyColor: String
    let lastUpdated: Date
    let isInFocusBlock: Bool
    let focusBlockTitle: String?
    let focusBlockStartTime: Date?
    let focusBlockDuration: TimeInterval?

    // Widget display metrics
    let timingScore: Double          // Circadian alignment score (0-1)
    let batteryDepletion: Double     // Battery depletion percentage (0-100, 0=full, 100=empty)
    let sparkTrend: Double           // Energy trend (-1 to 1)
    let sparkPercentage: Double      // Spark/motivation percentage (0-100)
    let currentHour: Int             // Current hour for timing ring color
    let mascotExpression: String     // Mascot emoji/expression
    let motivationalMessage: String  // Motivational text

    var focusTimeRemaining: TimeInterval? {
        guard let startTime = focusBlockStartTime,
              let duration = focusBlockDuration else { return nil }

        let elapsed = Date().timeIntervalSince(startTime)
        let remaining = duration - elapsed
        return max(0, remaining)
    }

    var focusProgressPercentage: Double {
        guard let startTime = focusBlockStartTime,
              let duration = focusBlockDuration,
              duration > 0 else { return 0 }

        let elapsed = Date().timeIntervalSince(startTime)
        return min(1.0, max(0.0, elapsed / duration))
    }

    func toWidgetEntry() -> EnergyWidgetEntry {
        return EnergyWidgetEntry(
            date: Date(),
            energyPercentage: energyPercentage,
            energyScore: energyScore,
            energyColor: energyColor,
            isInFocusBlock: isInFocusBlock,
            focusBlockTitle: focusBlockTitle,
            focusTimeRemaining: focusTimeRemaining,
            focusTotalDuration: focusBlockDuration,
            timingScore: timingScore,
            batteryDepletion: batteryDepletion,
            sparkTrend: sparkTrend,
            sparkPercentage: sparkPercentage,
            currentHour: currentHour,
            mascotExpression: mascotExpression,
            motivationalMessage: motivationalMessage,
            focusProgressPercentage: focusProgressPercentage
        )
    }

    // CodingKeys for backward compatibility — new fields are optional with defaults
    enum CodingKeys: String, CodingKey {
        case energyPercentage, energyScore, energyColor, lastUpdated
        case isInFocusBlock, focusBlockTitle, focusBlockStartTime, focusBlockDuration
        case timingScore, batteryDepletion, sparkTrend, sparkPercentage, currentHour
        case mascotExpression, motivationalMessage
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        energyPercentage = try container.decode(Int.self, forKey: .energyPercentage)
        energyScore = try container.decode(Double.self, forKey: .energyScore)
        energyColor = try container.decode(String.self, forKey: .energyColor)
        lastUpdated = try container.decode(Date.self, forKey: .lastUpdated)
        isInFocusBlock = try container.decode(Bool.self, forKey: .isInFocusBlock)
        focusBlockTitle = try container.decodeIfPresent(String.self, forKey: .focusBlockTitle)
        focusBlockStartTime = try container.decodeIfPresent(Date.self, forKey: .focusBlockStartTime)
        focusBlockDuration = try container.decodeIfPresent(TimeInterval.self, forKey: .focusBlockDuration)
        timingScore = try container.decodeIfPresent(Double.self, forKey: .timingScore) ?? 0.75
        batteryDepletion = try container.decodeIfPresent(Double.self, forKey: .batteryDepletion) ?? 50.0
        sparkTrend = try container.decodeIfPresent(Double.self, forKey: .sparkTrend) ?? 0.0
        sparkPercentage = try container.decodeIfPresent(Double.self, forKey: .sparkPercentage) ?? 50.0
        currentHour = try container.decodeIfPresent(Int.self, forKey: .currentHour) ?? Calendar.current.component(.hour, from: Date())
        mascotExpression = try container.decodeIfPresent(String.self, forKey: .mascotExpression) ?? "😊"
        motivationalMessage = try container.decodeIfPresent(String.self, forKey: .motivationalMessage) ?? "Good vibes!"
    }

    init(
        energyPercentage: Int,
        energyScore: Double,
        energyColor: String,
        lastUpdated: Date,
        isInFocusBlock: Bool,
        focusBlockTitle: String? = nil,
        focusBlockStartTime: Date? = nil,
        focusBlockDuration: TimeInterval? = nil,
        timingScore: Double = 0.75,
        batteryDepletion: Double = 50.0,
        sparkTrend: Double = 0.0,
        sparkPercentage: Double = 50.0,
        currentHour: Int? = nil,
        mascotExpression: String? = nil,
        motivationalMessage: String? = nil
    ) {
        self.energyPercentage = energyPercentage
        self.energyScore = energyScore
        self.energyColor = energyColor
        self.lastUpdated = lastUpdated
        self.isInFocusBlock = isInFocusBlock
        self.focusBlockTitle = focusBlockTitle
        self.focusBlockStartTime = focusBlockStartTime
        self.focusBlockDuration = focusBlockDuration
        self.timingScore = timingScore
        self.batteryDepletion = batteryDepletion
        self.sparkTrend = sparkTrend
        self.sparkPercentage = sparkPercentage
        self.currentHour = currentHour ?? Calendar.current.component(.hour, from: Date())
        self.mascotExpression = mascotExpression ?? "😊"
        self.motivationalMessage = motivationalMessage ?? "Good vibes!"
    }
}

// MARK: - Widget Data Reader (Widget Extension Only)
class WidgetDataReader {
    static let shared = WidgetDataReader()
    private let suiteName = "group.com.CircadianOptimizerApp.shared"
    private let energyDataKey = "widgetEnergyData"

    private init() {}

    func loadWidgetEnergyData() -> WidgetEnergyData? {
        guard let sharedDefaults = UserDefaults(suiteName: suiteName) else {
            print("📡 [WIDGET_READ] ❌ Cannot access UserDefaults (suite: \(suiteName))")
            return nil
        }
        
        guard let data = sharedDefaults.data(forKey: energyDataKey) else {
            print("📡 [WIDGET_READ] ⚠️ No data found for key '\(energyDataKey)' — widget will show empty state")
            return nil
        }

        do {
            let widgetData = try JSONDecoder().decode(WidgetEnergyData.self, from: data)
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            print("📡 [WIDGET_READ] ✅ Loaded widget data — Energy: \(widgetData.energyPercentage)% (score: \(String(format: "%.2f", widgetData.energyScore))), Spark: \(String(format: "%.0f", widgetData.sparkPercentage))%, Color: \(widgetData.energyColor), LastUpdated: \(formatter.string(from: widgetData.lastUpdated)), Focus: \(widgetData.isInFocusBlock ? (widgetData.focusBlockTitle ?? "Unknown") : "none")")
            return widgetData
        } catch {
            print("📡 [WIDGET_READ] ❌ Error decoding widget energy data: \(error) — data size: \(data.count) bytes")
            return nil
        }
    }
}
