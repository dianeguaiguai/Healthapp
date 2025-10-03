import Foundation
import SwiftUI

struct CurrentStateHeroSection: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var timeRemaining: TimeInterval = 0
    @State private var showingSmartCreator = false

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var activeBlock: FocusBlockManager.FocusBlock? {
        focusBlockManager.getActiveBlock()
    }

    var body: some View {
        CardView {
            VStack(spacing: 20) {
                HeroEnergyDisplaySection(
                    currentTime: currentTime,
                    activeBlock: activeBlock,
                    getCurrentEnergyColor: getCurrentEnergyColor,
                    getCurrentTCMPhase: getCurrentTCMPhase,
                    getCurrentEnergyLevel: getCurrentEnergyLevel,
                    getOptimalActivitySuggestion: getOptimalActivitySuggestion,
                    getSimplifiedActivitySuggestion: getSimplifiedActivitySuggestion
                )

                // Active Focus Block or CTA
                if let activeBlock = activeBlock {
                    CurrentStateActiveFocusBlockSection(
                        activeBlock: activeBlock,
                        timeRemaining: timeRemaining,
                        progressPercentage: progressPercentage,
                        focusBlockManager: focusBlockManager,
                        formatTimeRemaining: formatTimeRemaining,
                        getEnergyAlignmentText: getEnergyAlignmentText,
                        getEnergyAlignmentColor: getEnergyAlignmentColor
                    )
                } else {
                    ScheduleFocusBlockCTA(
                        showingSmartCreator: $showingSmartCreator,
                        getOptimalActivityType: getOptimalActivityType
                    )
                }
            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .onAppear {
            if activeBlock != nil {
                updateTimeRemaining()
            }
        }
        .sheet(isPresented: $showingSmartCreator) {
            SmartFocusBlockCreator(
                focusBlockManager: focusBlockManager,
                calendarManager: CalendarManager(),
                config: .default
            )
        }
    }

    // MARK: - Helper Functions

    private func updateTimeRemaining() {
        guard let activeBlock = activeBlock else {
            timeRemaining = 0
            return
        }
        let now = Date()
        let endTime = activeBlock.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(now))
    }

    private var progressPercentage: Double {
        guard let activeBlock = activeBlock else { return 0 }
        let totalDuration = activeBlock.duration
        let elapsed = totalDuration - timeRemaining
        return min(100, max(0, (elapsed / totalDuration) * 100))
    }

    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) % 3600 / 60
        let seconds = Int(timeInterval) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }

    private func getCurrentTCMPhase() -> (character: String, name: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("大", "Large Intestine", "Elimination and morning preparation")
        case 7..<9: return ("胃", "Stomach", "Best time for breakfast and digestion")
        case 9..<11: return ("脾", "Spleen", "Peak mental clarity and focus")
        case 11..<13: return ("心", "Heart", "Heart energy peaks, good for meetings")
        case 13..<15: return ("小", "Small Intestine", "Time for lunch and light activity")
        case 15..<17: return ("膀", "Bladder", "Optimal for deep work and study")
        case 17..<19: return ("肾", "Kidney", "Wind down and prepare for evening")
        case 19..<21: return ("心", "Pericardium", "Social time and light activities")
        case 21..<23: return ("三", "Triple Burner", "Begin sleep preparation")
        case 23, 0: return ("胆", "Gallbladder", "Decision making and planning")
        case 1..<3: return ("肝", "Liver", "Deep sleep and detoxification")
        case 3..<5: return ("肺", "Lung", "Breathing and oxygen circulation")
        default: return ("转", "Transition", "Energy transition period")
        }
    }

    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        if energyDisplayMode {
            // Smart mode - use user energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            // TCM mode - use traditional TCM energy levels
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }
    
    private func getSmartEnergyColor(for score: Double) -> Color {
        // Thermal color scale: Red (high) -> Orange -> Yellow -> Green -> Blue (low)
        switch score {
        case 5.5...6.0: return .red
        case 4.5..<5.5: return .orange
        case 3.5..<4.5: return .yellow
        case 2.5..<3.5: return .green
        case 1.5..<2.5: return .blue
        default: return .purple
        }
    }
    
    private func convertEnergyScoreToLevel(_ score: Double) -> String {
        switch score {
        case 5.5...6.0: return "High"
        case 4.5..<5.5: return "Medium-High"
        case 3.5..<4.5: return "Medium"
        case 2.5..<3.5: return "Medium-Low"
        case 1.5..<2.5: return "Low"
        default: return "Very Low"
        }
    }

    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        if energyDisplayMode {
            // Smart mode - use thermal color scale based on energy score
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return getSmartEnergyColor(for: energyScore)
        } else {
            // TCM mode - use traditional TCM energy colors
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            switch energyLevel {
            case "High": return .red                    // Peak Energy (75-100%)
            case "Medium-High": return .orange          // High Energy (50-75%)
            case "Medium": return .yellow               // Moderate Energy - Warm-neutral
            case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
            case "Low": return .blue                    // Low Energy (0-25%)
            default: return .secondary
            }
        }
    }

    private func getOptimalActivitySuggestion() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 9..<11: return "Perfect for Deep Work"
        case 11..<13: return "Ideal for Meetings & Social Tasks"
        case 15..<17: return "Great for Learning & Focus Work"
        case 7..<9: return "Best for Planning & Admin Tasks"
        case 17..<19: return "Good for Creative & Light Tasks"
        default: return "Time for Rest & Recovery"
        }
    }

    private func getSimplifiedActivitySuggestion() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 9..<11: return "Perfect for deep work"
        case 11..<13: return "Great for meetings"
        case 15..<17: return "Good for learning"
        case 7..<9: return "Best for planning"
        case 17..<19: return "Time for creative work"
        case 19..<21: return "Good for light tasks"
        case 21..<23: return "Begin sleep preparation"
        default: return "Time for rest"
        }
    }

    private func getOptimalActivityType() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 2..<4: return "deep work"
        case 4..<6: return "meetings"
        case 8..<10: return "focused learning"
        case 0..<2: return "planning tasks"
        case 10..<12: return "creative work"
        default: return "recovery"
        }
    }

    private func getEnergyAlignmentText() -> String {
        let currentEnergyLevel = getCurrentEnergyLevel()
        let hour = Calendar.current.component(.hour, from: currentTime)
        guard let activeBlock = activeBlock else { return "" }

        // Smart context awareness: Late evening (after 20:00) focus on completion encouragement
        if hour >= 20 {
            let remainingMinutes = Int(timeRemaining / 60)
            if remainingMinutes > 0 {
                return "\(remainingMinutes) minutes left - you've got this!"
            } else {
                return "Almost done!"
            }
        }

        // High energy activities: Deep Work, Creative, Learning
        // Medium energy: Meetings, Admin
        // Low energy: Rest, Light tasks

        switch (currentEnergyLevel, activeBlock.type) {
        case ("High", .deepWork), ("High", .creative), ("Medium-High", .deepWork):
            return "Great energy match!"
        case ("Medium", .meeting), ("Medium-High", .meeting), ("Medium", .admin):
            return "Good energy level"
        case ("Low", .admin), ("Medium-Low", .admin):
            return "Light energy work"
        case ("High", .exercise), ("Medium-High", .exercise):
            return "Perfect energy for exercise"
        case ("Low", .exercise), ("Medium-Low", .exercise):
            return "Consider lighter movement"
        default:
            // Softer language instead of harsh "mismatch"
            return "Consider adjusting pace"
        }
    }

    private func getEnergyAlignmentColor() -> Color {
        let alignmentText = getEnergyAlignmentText()
        let hour = Calendar.current.component(.hour, from: currentTime)

        // Late evening completion encouragement is always positive
        if hour >= 20 && alignmentText.contains("minutes left") {
            return .green
        }

        switch alignmentText {
        case "Great energy match!", "Perfect energy for exercise", "Good energy level":
            return .green
        case "Light energy work", "Consider lighter movement":
            return .orange
        default:
            return .orange  // Changed from .red to .orange for softer feedback
        }
    }
}
