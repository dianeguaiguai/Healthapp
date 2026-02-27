import WidgetKit
import Foundation

struct EnergyWidgetEntry: TimelineEntry {
    let date: Date
    let energyPercentage: Int
    let energyScore: Double
    let energyColor: String
    let isInFocusBlock: Bool
    let focusBlockTitle: String?
    let focusTimeRemaining: TimeInterval?
    let focusTotalDuration: TimeInterval?
    let nextUpdate: Date

    // Display metrics
    let timingScore: Double          // Circadian alignment (0-1)
    let batteryDepletion: Double     // Battery depletion (0-100, 0=full, 100=empty)
    let sparkTrend: Double           // Energy trend (-1 to 1)
    let sparkPercentage: Double      // Spark/motivation (0-100)
    let currentHour: Int             // For timing ring color
    let mascotExpression: String     // Mascot emoji
    let motivationalMessage: String  // Short message
    let focusProgressPercentage: Double // Focus block progress (0-1)

    /// Battery remaining as 0-1 (inverse of depletion)
    var batteryRemaining: Double {
        return max(0, min(1.0, (100.0 - batteryDepletion) / 100.0))
    }

    /// Computed end date for live countdown timer
    var focusEndDate: Date? {
        guard let remaining = focusTimeRemaining, remaining > 0 else { return nil }
        return date.addingTimeInterval(remaining)
    }

    init(
        date: Date = Date(),
        energyPercentage: Int = 0,
        energyScore: Double = 0.0,
        energyColor: String = "green",
        isInFocusBlock: Bool = false,
        focusBlockTitle: String? = nil,
        focusTimeRemaining: TimeInterval? = nil,
        focusTotalDuration: TimeInterval? = nil,
        nextUpdate: Date = Date().addingTimeInterval(900),
        timingScore: Double = 0.75,
        batteryDepletion: Double = 50.0,
        sparkTrend: Double = 0.0,
        sparkPercentage: Double = 50.0,
        currentHour: Int = Calendar.current.component(.hour, from: Date()),
        mascotExpression: String = "😊",
        motivationalMessage: String = "Good vibes!",
        focusProgressPercentage: Double = 0.0
    ) {
        self.date = date
        self.energyPercentage = energyPercentage
        self.energyScore = energyScore
        self.energyColor = energyColor
        self.isInFocusBlock = isInFocusBlock
        self.focusBlockTitle = focusBlockTitle
        self.focusTimeRemaining = focusTimeRemaining
        self.focusTotalDuration = focusTotalDuration
        self.nextUpdate = nextUpdate
        self.timingScore = timingScore
        self.batteryDepletion = batteryDepletion
        self.sparkTrend = sparkTrend
        self.sparkPercentage = sparkPercentage
        self.currentHour = currentHour
        self.mascotExpression = mascotExpression
        self.motivationalMessage = motivationalMessage
        self.focusProgressPercentage = focusProgressPercentage
    }

    static var placeholder: EnergyWidgetEntry {
        EnergyWidgetEntry(
            energyPercentage: 75,
            energyScore: 4.5,
            energyColor: "green",
            isInFocusBlock: true,
            focusBlockTitle: "Deep Work",
            focusTimeRemaining: 1800,
            focusTotalDuration: 3600,
            timingScore: 0.85,
            batteryDepletion: 25.0,
            sparkTrend: 0.2,
            sparkPercentage: 65.0,
            currentHour: 14,
            mascotExpression: "🎯",
            motivationalMessage: "Stay focused!",
            focusProgressPercentage: 0.4
        )
    }

    static var empty: EnergyWidgetEntry {
        EnergyWidgetEntry(
            energyPercentage: 0,
            energyScore: 0.0,
            energyColor: "gray",
            isInFocusBlock: false,
            timingScore: 0.5,
            batteryDepletion: 100.0,
            sparkTrend: 0.0,
            sparkPercentage: 0.0,
            mascotExpression: "😴",
            motivationalMessage: "Open app to start"
        )
    }
}
