import Foundation
import SwiftUI

struct SmartActionsSection: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @Binding var selectedTab: Tab
    @State private var showingSmartCreator = false
    @State private var creatorConfig: SmartFocusBlockCreatorConfig = .default

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Today's Suggestions", systemImage: "lightbulb.fill")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    
                    Spacer()

                    Button("View Full Schedule") {
                        selectedTab = .schedule
                        HapticManager.shared.impact(style: .light)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.primaryRed)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                VStack(spacing: 12) {
                    ForEach(getSmartSuggestions(), id: \.id) { suggestion in
                        SmartSuggestionRow(
                            suggestion: suggestion,
                            onAdd: {
                                creatorConfig = SmartFocusBlockCreatorConfig(
                                    preselectedType: ActivityTypeMapper.focusType(for: suggestion.activityType),
                                    preferredStartTime: suggestion.startTime,
                                    source: .suggestion(suggestion)
                                )
                                showingSmartCreator = true
                                HapticManager.shared.impact(style: .medium)
                            }
                        )
                    }

                    if getSmartSuggestions().isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "moon.stars.fill")
                                .font(.title2)
                                .foregroundColor(.secondary)
                            Text("Great day! No more optimal times today.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Text("Check back tomorrow for new suggestions.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showingSmartCreator) {
            SmartFocusBlockCreator(
                focusBlockManager: focusBlockManager,
                calendarManager: CalendarManager(),
                config: creatorConfig
            )
        }
    }

    private func getSmartSuggestions() -> [SuggestedFocusBlock] {
        // Generate 2-3 AI-powered suggestions based on current time and TCM phase
        var suggestions: [SuggestedFocusBlock] = []
        let calendar = Calendar.current
        let _ = calendar.component(.hour, from: currentTime)

        // Generate suggestions for the next few optimal time slots
        let suggestedTimes = getNextOptimalTimes()

        for (index, time) in suggestedTimes.prefix(3).enumerated() {
            let suggestion = generateSuggestionForTime(time, priority: index)
            if !focusBlockManager.hasConflict(startTime: suggestion.startTime, duration: suggestion.duration) {
                suggestions.append(suggestion)
            }
        }

        return suggestions
    }

    private func getNextOptimalTimes() -> [Date] {
        let calendar = Calendar.current
        var optimalTimes: [Date] = []
        let currentHour = calendar.component(.hour, from: currentTime)
        let currentMinute = calendar.component(.minute, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)

        // Define optimal time slots relative to wake time (hours after waking)
        // Based on circadian rhythm: peak energy at 2-6 hours, second peak at 8-10 hours
        let optimalHoursAfterWake = [2, 4, 5, 6, 7, 8, 9, 10, 11] // Peak productivity periods

        for hoursAfterWake in optimalHoursAfterWake {
            let absoluteHour = (wakeHour + hoursAfterWake) % 24

            // Only suggest times that are at least 30 minutes in the future and still today
            if absoluteHour > currentHour || (absoluteHour == currentHour && currentMinute < 30) {
                if let time = calendar.date(bySettingHour: absoluteHour, minute: 0, second: 0, of: currentTime) {
                    optimalTimes.append(time)
                }
            }
        }

        // If it's late in the day (12+ hours after wake), suggest evening wind-down activities
        var currentHoursAfterWake = currentHour - wakeHour
        if currentHoursAfterWake < 0 { currentHoursAfterWake += 24 }

        if currentHoursAfterWake >= 12 {
            let eveningHoursAfterWake = [12, 13, 14] // Wind-down period
            for hoursAfterWake in eveningHoursAfterWake {
                let absoluteHour = (wakeHour + hoursAfterWake) % 24
                // Only suggest times that are in the future
                if absoluteHour > currentHour || (absoluteHour == currentHour && currentMinute < 30) {
                    if let time = calendar.date(bySettingHour: absoluteHour, minute: 0, second: 0, of: currentTime) {
                        optimalTimes.append(time)
                    }
                }
            }
        }

        // Only return today's suggestions - no tomorrow suggestions
        return optimalTimes
    }

    private func generateSuggestionForTime(_ time: Date, priority: Int) -> SuggestedFocusBlock {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let tcmPhase = getTCMPhaseForHour(hour)

        let (activityType, title, duration, reason) = getSuggestionForHour(hour, tcmPhase: tcmPhase, priority: priority)

        return SuggestedFocusBlock(
            id: UUID(),
            title: title,
            startTime: time,
            duration: duration,
            tcmPhase: tcmPhase,
            reason: reason,
            status: .available,
            activityType: activityType
        )
    }

    // FIXED: Now uses SmartRecommendationEngine with wake-relative logic
    private func getTCMPhaseForHour(_ hour: Int) -> String {
        return SmartRecommendationEngine.getTCMPhaseForHour(hour, focusBlockManager: focusBlockManager)
    }

    private func getSuggestionForHour(_ hour: Int, tcmPhase: String, priority: Int) -> (ActivityType, String, TimeInterval, String) {
        // Calculate hours since wake for wake-time-relative suggestions
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        // Circadian-based activity suggestions relative to wake time
        switch hoursAfterWake {
        case 2..<6: // Peak mental clarity (cortisol peak + rising body temp)
            return (.deepWork, "Deep Work Session", 90 * 60, "Peak mental clarity during \(tcmPhase)")
        case 6..<8: // Still high energy but starting to dip
            return (.social, "Team Meeting", 60 * 60, "Good energy for collaboration during \(tcmPhase)")
        case 8..<10: // Second peak - creative hours
            switch priority {
            case 0:
                return (.learning, "Learning Session", 90 * 60, "Optimal for study and focus during \(tcmPhase)")
            default:
                return (.deepWork, "Creative Work", 75 * 60, "Great time for creative problem solving")
            }
        case 10..<12: // Evening - creative projects
            return (.deepWork, "Creative Project", 60 * 60, "Good for creative work during \(tcmPhase)")
        case 12..<14: // Wind-down period
            return (.administrative, "Admin & Planning", 60 * 60, "Good for organizing and light tasks")
        default: // Early morning (0-2 hrs) or late evening (14+ hrs)
            return (.recovery, "Light Tasks", 45 * 60, "Good time for easier activities")
        }
    }
}
