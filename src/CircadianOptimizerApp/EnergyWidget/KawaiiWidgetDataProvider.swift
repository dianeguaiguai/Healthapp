import Foundation
import WidgetKit

// MARK: - Kawaii Widget Data Provider
/// Example integration for how the main app would provide kawaii widget data

class KawaiiWidgetDataProvider {
    private let suiteName = "group.com.CircadianOptimizerApp.shared"
    private let energyDataKey = "widgetEnergyData"

    // MARK: - Main App Integration Example

    /// Call this method from your main app when energy data updates
    func updateWidgetWithKawaiiData(
        energyScore: Double,
        timingScore: Double,
        sparkTrend: Double,
        isInFocusBlock: Bool = false,
        focusBlockTitle: String? = nil,
        focusBlockStartTime: Date? = nil,
        focusBlockDuration: TimeInterval? = nil
    ) {
        let currentHour = Calendar.current.component(.hour, from: Date())

        // Calculate derived metrics for kawaii display
        let minWaking = 0.5, maxWaking = 6.0
        let energyPercentage = Int(max(0, min(100, (energyScore - minWaking) / (maxWaking - minWaking) * 100)))
        let mascotExpression = determineMascotExpression(
            energyScore: energyScore,
            isInFocus: isInFocusBlock
        )
        let motivationalMessage = generateMotivationalMessage(
            energyScore: energyScore,
            isInFocus: isInFocusBlock,
            sparkTrend: sparkTrend
        )

        let widgetData = WidgetEnergyData(
            energyPercentage: energyPercentage,
            energyScore: energyScore,
            energyColor: mapEnergyToColor(energyScore),
            lastUpdated: Date(),
            isInFocusBlock: isInFocusBlock,
            focusBlockTitle: focusBlockTitle,
            focusBlockStartTime: focusBlockStartTime,
            focusBlockDuration: focusBlockDuration,
            timingScore: timingScore,
            sparkTrend: sparkTrend,
            currentHour: currentHour,
            mascotExpression: mascotExpression,
            motivationalMessage: motivationalMessage
        )

        saveWidgetData(widgetData)
        refreshWidget()
    }

    // MARK: - Integration with Existing Energy System

    /// Example integration with your existing EnergyDataManager
    func updateFromEnergyService(
        energyService: Any, // Replace with your actual EnergyService type
        focusBlockManager: Any? = nil // Replace with your actual FocusBlockManager type
    ) {
        // This is pseudocode showing how to integrate with your existing services

        /*
        // Get current energy metrics
        let energyScore = energyService.getCurrentEnergyScore()

        // Calculate timing score based on circadian alignment
        let currentHour = Calendar.current.component(.hour, from: Date())
        let timingScore = calculateCircadianAlignment(hour: currentHour)

        // Calculate spark trend from recent energy history
        let sparkTrend = calculateEnergyTrend(energyService: energyService)

        // Get focus block info
        let activeFocusBlock = focusBlockManager?.getCurrentFocusBlock()

        updateWidgetWithKawaiiData(
            energyScore: energyScore,
            timingScore: timingScore,
            sparkTrend: sparkTrend,
            isInFocusBlock: activeFocusBlock != nil,
            focusBlockTitle: activeFocusBlock?.title,
            focusBlockStartTime: activeFocusBlock?.startTime,
            focusBlockDuration: activeFocusBlock?.duration
        )
        */
    }

    // MARK: - Helper Methods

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

    private func generateMotivationalMessage(
        energyScore: Double,
        isInFocus: Bool,
        sparkTrend: Double
    ) -> String {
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

    private func mapEnergyToColor(_ energyScore: Double) -> String {
        switch energyScore {
        case 5...: return "green"
        case 4..<5: return "green"
        case 3..<4: return "yellow"
        case 2..<3: return "orange"
        default: return "red"
        }
    }

    // MARK: - Circadian Timing Calculation

    private func calculateCircadianAlignment(hour: Int) -> Double {
        // Simplified circadian alignment based on time of day
        // In a real implementation, this would consider user's chronotype,
        // sleep schedule, and other factors from your existing system

        switch hour {
        case 6...9: return 0.9      // Morning peak (assuming morning person)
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

    // MARK: - Energy Trend Calculation

    private func calculateEnergyTrend(recentScores: [Double]) -> Double {
        // Calculate energy momentum from recent scores
        guard recentScores.count >= 2 else { return 0.0 }

        let recent = Array(recentScores.suffix(3)) // Last 3 readings
        let older = Array(recentScores.dropLast(min(3, recentScores.count/2)))

        let recentAvg = recent.reduce(0, +) / Double(recent.count)
        let olderAvg = older.isEmpty ? recentAvg : older.reduce(0, +) / Double(older.count)

        let trend = recentAvg - olderAvg
        return min(1.0, max(-1.0, trend)) // Normalize to -1...1
    }

    // MARK: - Data Persistence

    private func saveWidgetData(_ data: WidgetEnergyData) {
        guard let sharedDefaults = UserDefaults(suiteName: suiteName) else {
            print("❌ Failed to access shared UserDefaults for widget")
            return
        }

        do {
            let encodedData = try JSONEncoder().encode(data)
            sharedDefaults.set(encodedData, forKey: energyDataKey)
            print("✅ Successfully saved kawaii widget data")
        } catch {
            print("❌ Failed to encode widget data: \(error)")
        }
    }

    private func refreshWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: "EnergyWidget")
    }
}

// MARK: - Usage Example

extension KawaiiWidgetDataProvider {

    /// Example of how to call this from your main app
    static func exampleUsage() {
        let provider = KawaiiWidgetDataProvider()

        // Example 1: High energy, focused work session
        provider.updateWidgetWithKawaiiData(
            energyScore: 4.8,
            timingScore: 0.85,
            sparkTrend: 0.3,
            isInFocusBlock: true,
            focusBlockTitle: "Deep Work Session",
            focusBlockStartTime: Date().addingTimeInterval(-1800), // Started 30 min ago
            focusBlockDuration: 3600 // 1 hour total
        )

        // Example 2: Low energy, evening wind-down
        provider.updateWidgetWithKawaiiData(
            energyScore: 2.1,
            timingScore: 0.4,
            sparkTrend: -0.2
        )

        // Example 3: Morning energy spike
        provider.updateWidgetWithKawaiiData(
            energyScore: 5.2,
            timingScore: 0.95,
            sparkTrend: 0.6
        )
    }
}