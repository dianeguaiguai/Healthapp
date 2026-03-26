import Foundation
import WidgetKit

// MARK: - Shared Data Model (Main App Only)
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
    let sparkTrend: Double           // Energy trend (-1 to 1, negative = falling, positive = rising)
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
}

// MARK: - Widget Data Manager (Main App Only)
class SharedWidgetDataManager {
    static let shared = SharedWidgetDataManager()
    private let suiteName = "group.com.CircadianOptimizerApp.shared"
    private let energyDataKey = "widgetEnergyData"

    private init() {}

    func updateWidgetEnergyData(
        energyPercentage: Int,
        energyScore: Double,
        energyColor: String,
        isInFocusBlock: Bool = false,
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
        AppLogger.info("📡 [WIDGET_WRITE] updateWidgetEnergyData called — energyPercentage: \(energyPercentage)%, energyScore: \(String(format: "%.2f", energyScore)), color: \(energyColor), batteryDep: \(String(format: "%.0f", batteryDepletion))%, sparkPct: \(String(format: "%.0f", sparkPercentage))%, focusBlock: \(isInFocusBlock ? (focusBlockTitle ?? "Unknown") : "none")", category: .energy)
        
        guard let sharedDefaults = UserDefaults(suiteName: suiteName) else {
            AppLogger.error("📡 [WIDGET_WRITE] ❌ Failed to access shared UserDefaults (suite: \(suiteName))", category: .energy)
            return
        }

        let finalCurrentHour = currentHour ?? Calendar.current.component(.hour, from: Date())
        let finalMascotExpression = mascotExpression ?? determineMascotExpression(
            energyScore: energyScore,
            isInFocus: isInFocusBlock
        )
        let finalMotivationalMessage = motivationalMessage ?? generateMotivationalMessage(
            energyScore: energyScore,
            isInFocus: isInFocusBlock,
            sparkTrend: sparkTrend
        )

        let widgetData = WidgetEnergyData(
            energyPercentage: energyPercentage,
            energyScore: energyScore,
            energyColor: energyColor,
            lastUpdated: Date(),
            isInFocusBlock: isInFocusBlock,
            focusBlockTitle: focusBlockTitle,
            focusBlockStartTime: focusBlockStartTime,
            focusBlockDuration: focusBlockDuration,
            timingScore: timingScore,
            batteryDepletion: batteryDepletion,
            sparkTrend: sparkTrend,
            sparkPercentage: sparkPercentage,
            currentHour: finalCurrentHour,
            mascotExpression: finalMascotExpression,
            motivationalMessage: finalMotivationalMessage
        )

        do {
            let data = try JSONEncoder().encode(widgetData)
            sharedDefaults.set(data, forKey: energyDataKey)
            sharedDefaults.synchronize() // Force immediate write

            // Trigger widget refresh
            WidgetCenter.shared.reloadTimelines(ofKind: "EnergyWidget")

            AppLogger.info("📡 [WIDGET_WRITE] ✅ Widget data written successfully — Energy: \(energyPercentage)% (score: \(String(format: "%.2f", energyScore))), Color: \(energyColor), Focus: \(isInFocusBlock ? "Active (\(focusBlockTitle ?? "Unknown"))" : "None"), Timing: \(String(format: "%.2f", timingScore)), Spark: \(String(format: "%.2f", sparkTrend)), Hour: \(finalCurrentHour), Mascot: \(finalMascotExpression), Message: \(finalMotivationalMessage), Data size: \(data.count) bytes", category: .energy)
            
            // Verify the write by reading back
            if let readBack = sharedDefaults.data(forKey: energyDataKey) {
                AppLogger.info("📡 [WIDGET_WRITE] ✅ Verified: data readable from UserDefaults (\(readBack.count) bytes)", category: .energy)
            } else {
                AppLogger.error("📡 [WIDGET_WRITE] ⚠️ Write verification FAILED — data not readable after write!", category: .energy)
            }
        } catch {
            AppLogger.error("📡 [WIDGET_WRITE] ❌ Error encoding widget energy data: \(error)", category: .energy)
        }
    }

    // MARK: - Kawaii Helper Methods

    private func determineMascotExpression(energyScore: Double, isInFocus: Bool) -> String {
        if isInFocus { return "🎯" }

        switch energyScore {
        case 5.5...: return "✨"  // Super high energy
        case 4.5..<5.5: return "😊"  // Good energy
        case 3.5..<4.5: return "😌"  // Medium energy
        case 2.5..<3.5: return "😔"  // Low energy
        case 1.5..<2.5: return "😴"  // Very low energy
        default: return "⚠️"  // Critical energy
        }
    }

    private func generateMotivationalMessage(energyScore: Double, isInFocus: Bool, sparkTrend: Double) -> String {
        if isInFocus {
            let focusMessages = [
                "Focus time!",
                "You got this!",
                "Deep work mode",
                "Stay focused!"
            ]
            return focusMessages.randomElement() ?? "Focus!"
        }

        switch (energyScore, sparkTrend) {
        case (5..., 0.3...): return "Peak energy!"
        case (5..., _): return "Feeling great!"
        case (4..<5, 0.2...): return "Energy rising!"
        case (4..<5, _): return "Good vibes!"
        case (3..<4, 0.1...): return "Getting better!"
        case (3..<4, -0.2..<0.1): return "Doing well!"
        case (2..<3, _): return "Time for a break"
        case (1..<2, _): return "Rest time"
        default:
            if sparkTrend < -0.3 {
                return "Take it easy"
            } else {
                return "Recharge mode"
            }
        }
    }

    // MARK: - Focus Block Specific Updates

    /// Update widget data with focus block information
    func updateWidgetWithFocusBlock(
        _ focusBlock: FocusBlock?,
        energyScore: Double,
        timingScore: Double = 0.75,
        batteryDepletion: Double = 50.0,
        sparkTrend: Double = 0.0,
        sparkPercentage: Double = 50.0
    ) {
        let energyPercentage = EnergyScoringEngine.convertEnergyScoreToPercentage(energyScore)
        let energyColor = mapEnergyToColor(energyScore)
        
        AppLogger.info("📡 [WIDGET_WRITE] updateWidgetWithFocusBlock — score: \(String(format: "%.2f", energyScore)) → percentage: \(energyPercentage)%, color: \(energyColor), batteryDep: \(String(format: "%.0f", batteryDepletion))%, sparkPct: \(String(format: "%.0f", sparkPercentage))%, focusBlock: \(focusBlock?.title ?? "none")", category: .energy)

        if let focusBlock = focusBlock {
            updateWidgetEnergyData(
                energyPercentage: energyPercentage,
                energyScore: energyScore,
                energyColor: energyColor,
                isInFocusBlock: true,
                focusBlockTitle: focusBlock.title,
                focusBlockStartTime: focusBlock.startTime,
                focusBlockDuration: focusBlock.duration,
                timingScore: timingScore,
                batteryDepletion: batteryDepletion,
                sparkTrend: sparkTrend,
                sparkPercentage: sparkPercentage
            )
        } else {
            updateWidgetEnergyData(
                energyPercentage: energyPercentage,
                energyScore: energyScore,
                energyColor: energyColor,
                isInFocusBlock: false,
                timingScore: timingScore,
                batteryDepletion: batteryDepletion,
                sparkTrend: sparkTrend,
                sparkPercentage: sparkPercentage
            )
        }
    }

    /// Calculate circadian alignment score based on hour
    func calculateTimingScore(for hour: Int) -> Double {
        // Simplified circadian alignment - can be enhanced with user's chronotype data
        switch hour {
        case 6...9: return 0.9      // Morning peak
        case 10...11: return 0.8    // Good morning energy
        case 12...13: return 0.7    // Post-lunch dip starts
        case 14...15: return 0.5    // Afternoon dip
        case 16...17: return 0.75   // Afternoon recovery
        case 18...19: return 0.8    // Evening energy
        case 20...21: return 0.6    // Wind down begins
        case 22...23: return 0.4    // Sleep prep
        default: return 0.3         // Night/early morning
        }
    }

    // MARK: - Helper Methods

    private func mapEnergyToColor(_ energyScore: Double) -> String {
        switch energyScore {
        case 5...: return "green"
        case 4..<5: return "green"
        case 3..<4: return "yellow"
        case 2..<3: return "orange"
        default: return "red"
        }
    }

    func clearWidgetData() {
        guard let sharedDefaults = UserDefaults(suiteName: suiteName) else {
            AppLogger.error("📡 [WIDGET_WRITE] ❌ clearWidgetData failed — cannot access UserDefaults (suite: \(suiteName))", category: .energy)
            return
        }
        sharedDefaults.removeObject(forKey: energyDataKey)
        sharedDefaults.synchronize()
        WidgetCenter.shared.reloadTimelines(ofKind: "EnergyWidget")
        AppLogger.info("📡 [WIDGET_WRITE] 🧹 Widget data cleared", category: .energy)
    }
    
    /// Debug: Read and log what's currently stored in widget UserDefaults
    func debugReadWidgetData() {
        guard let sharedDefaults = UserDefaults(suiteName: suiteName) else {
            AppLogger.error("📡 [WIDGET_DEBUG] ❌ Cannot access UserDefaults (suite: \(suiteName))", category: .energy)
            return
        }
        
        guard let data = sharedDefaults.data(forKey: energyDataKey) else {
            AppLogger.warning("📡 [WIDGET_DEBUG] ⚠️ No widget data found in UserDefaults (key: \(energyDataKey))", category: .energy)
            return
        }
        
        do {
            let widgetData = try JSONDecoder().decode(WidgetEnergyData.self, from: data)
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm:ss"
            AppLogger.info("📡 [WIDGET_DEBUG] Current widget data — Energy: \(widgetData.energyPercentage)% (score: \(String(format: "%.2f", widgetData.energyScore))), Color: \(widgetData.energyColor), LastUpdated: \(formatter.string(from: widgetData.lastUpdated)), Focus: \(widgetData.isInFocusBlock ? (widgetData.focusBlockTitle ?? "Unknown") : "none"), Hour: \(widgetData.currentHour), Mascot: \(widgetData.mascotExpression), Message: \(widgetData.motivationalMessage)", category: .energy)
        } catch {
            AppLogger.error("📡 [WIDGET_DEBUG] ❌ Failed to decode widget data: \(error)", category: .energy)
        }
    }
}