import SwiftUI

// MARK: - Daily Coaching Message Card
/// Displays personalized daily coaching message with TCM energy insights
struct DailyCoachingMessageCard: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let energyDisplayMode: Bool
    @ObservedObject private var userPrefs = UserPreferencesManager.shared
    @State private var currentTime = Date()

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "person.badge.plus")
                        .foregroundColor(Color.primaryRed)
                        .font(.title2)
                    Text("Daily Coaching")
                        .font(.headline)
                        .fontWeight(.semibold)
                    Spacer()

                    // TCM Phase indicator
                    HStack(spacing: 6) {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 10, height: 10)
                        Text(getCurrentTCMPhaseShort())
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)
                    }
                }

                // Main coaching message - restructured for clarity
                VStack(alignment: .leading, spacing: 16) {
                    // Greeting and current status
                    VStack(alignment: .leading, spacing: 8) {
                        Text(getGreeting())
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)

                        Text(getCurrentStatusMessage())
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(nil)
                    }

                    // Performance insight (if available)
                    if let performanceInsight = getRecentPerformanceInsight() {
                        HStack(spacing: 8) {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                                .foregroundColor(.blue)
                                .font(.subheadline)

                            Text(performanceInsight)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.blue)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(8)
                    }

                    // Action suggestion
                    if let actionSuggestion = getActionSuggestion() {
                        HStack(spacing: 8) {
                            Image(systemName: "target")
                                .foregroundColor(.emeraldGreen)
                                .font(.subheadline)

                            Text(actionSuggestion)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.emeraldGreen)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.emeraldGreen.opacity(0.1))
                        .cornerRadius(8)
                    }
                }

                // Progress celebration (if applicable)
                if let celebration = getCelebrationMessage() {
                    HStack(spacing: 8) {
                        Image(systemName: "star.fill")
                            .foregroundColor(.yellow)
                            .font(.subheadline)

                        Text(celebration)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(Color.emeraldGreen)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.emeraldGreen.opacity(0.1))
                    .cornerRadius(8)
                }
            }
            .padding(20)
        }
        .padding(.horizontal, 24)
        .onAppear {
            currentTime = Date()
        }
    }

    private func getGreeting() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let timeGreeting = getTimeBasedGreeting()

        if userPrefs.userName.isEmpty {
            return timeGreeting
        } else {
            let firstName = userPrefs.userName.components(separatedBy: " ").first ?? userPrefs.userName
            return "\(timeGreeting), \(firstName)!"
        }
    }

    private func getCurrentStatusMessage() -> String {
        let currentPhase = getCurrentTCMPhase()
        let energyLevel = getCurrentEnergyLevel()
        let energyAdvice = getEnergyBasedAdvice()

        return "During \(currentPhase.name), your energy is \(energyLevel.lowercased()) — \(energyAdvice)."
    }

    private func getGoalContextMessage() -> String {
        let goalManager = GoalManager.shared
        if goalManager.selectedGoals.isEmpty {
            return "Set your goals in the Profile tab to get personalized coaching."
        }

        let goalNames = goalManager.selectedGoals.map { $0.rawValue }.joined(separator: ", ")
        return "Your goals: \(goalNames)"
    }

    private func getTimeBasedGreeting() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<12: return "Good morning!"
        case 12..<17: return "Good afternoon!"
        case 17..<21: return "Good evening!"
        default: return "Good evening!"
        }
    }

    private func getRecentPerformanceInsight() -> String? {
        let recentBlocks = getRecentBlocks(days: 3)
        guard !recentBlocks.isEmpty else { return nil }

        let completedBlocks = recentBlocks.filter { !$0.wasStoppedEarly }
        let completionRate = Double(completedBlocks.count) / Double(recentBlocks.count)

        if completionRate >= 0.8 {
            return "Excellent focus with \(Int(completionRate * 100))% completion rate"
        } else if completionRate >= 0.6 {
            return "Solid focus with \(Int(completionRate * 100))% completion rate"
        } else if completionRate >= 0.4 {
            return "Focus completion at \(Int(completionRate * 100))% - room for improvement"
        } else {
            return "Focus completion at \(Int(completionRate * 100))% - let's improve together"
        }
    }

    private func getEnergyBasedAdvice() -> String {
        let energyLevel = getCurrentEnergyLevel()
        let hour = Calendar.current.component(.hour, from: currentTime)

        switch energyLevel {
        case "High":
            return "perfect for tackling your most challenging work"
        case "Medium-High":
            return "ideal for creative projects and problem-solving"
        case "Medium":
            return "great for steady progress on ongoing tasks"
        case "Medium-Low":
            return "consider lighter tasks or planning activities"
        case "Low":
            if hour >= 19 {
                return "time to wind down and prepare for rest"
            } else {
                return "take a break or do administrative tasks"
            }
        default:
            return "listen to your body's natural rhythms"
        }
    }

    private func getActionSuggestion() -> String? {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let energyLevel = getCurrentEnergyLevel()
        let peakHours = userPrefs.peakEnergyHours

        // Check if we're in user's personalized peak energy window
        let isInPeakWindow = peakHours.contains(hour) || peakHours.contains(hour - 1)

        // Suggest actions based on current time and energy
        if isInPeakWindow && energyLevel == "High" {
            let goalManager = GoalManager.shared
            if goalManager.hasGoal(.energyOptimization) || goalManager.hasGoal(.peakPerformance) {
                return "Tackle your most demanding tasks during this energy peak"
            } else if goalManager.hasGoal(.focusConsistency) {
                return "Schedule a 90-minute deep work block now (your peak hours)"
            } else {
                return "This is your peak energy time - use it wisely for important work"
            }
        }

        // Other time-based suggestions
        switch hour {
        case 13..<15 where energyLevel == "Medium-Low":
            return "Perfect time for a 20-minute NSDR session"
        case let h where peakHours.contains(h) && energyLevel != "High":
            return "Usually your peak time — consider what might be affecting your energy"
        case 19..<21:
            return "Consider gentle reflection or planning tomorrow"
        default:
            return nil
        }
    }

    private func getCelebrationMessage() -> String? {
        let streak = getCurrentStreak()
        let todayBlocks = getTodayCompletedBlocks()

        if streak >= 7 {
            return "🔥 Amazing! \(streak)-day focus streak!"
        } else if streak >= 3 {
            return "⚡ Great momentum with \(streak) days in a row!"
        } else if todayBlocks >= 2 {
            return "💪 Productive day with \(todayBlocks) focus blocks completed!"
        } else if todayBlocks == 1 {
            return "✨ Great start with your first focus block today!"
        }

        return nil
    }

    // Helper functions
    private func getCurrentTCMPhase() -> (name: String, character: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("Large Intestine Time", "大", "Elimination and morning preparation")
        case 7..<9: return ("Stomach Time", "胃", "Optimal digestion and planning")
        case 9..<11: return ("Spleen Time", "脾", "Peak mental clarity and focus")
        case 11..<13: return ("Heart Time", "心", "Social energy and collaboration")
        case 13..<15: return ("Small Intestine Time", "小", "Processing and light activities")
        case 15..<17: return ("Bladder Time", "膀", "Deep focus and learning")
        case 17..<19: return ("Kidney Time", "腎", "Creative work and preparation")
        case 19..<21: return ("Pericardium Time", "包", "Social connection and reflection")
        case 21..<23: return ("Triple Burner Time", "三", "Wind down and rest preparation")
        default: return ("Rest Time", "休", "Deep restoration and recovery")
        }
    }

    private func getCurrentTCMPhaseShort() -> String {
        let phase = getCurrentTCMPhase()
        return phase.name.replacingOccurrences(of: " Time", with: "")
    }

    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
            return convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        }
    }

    private func getCurrentEnergyColor() -> Color {
        let energyLevel = getCurrentEnergyLevel()
        switch energyLevel {
        case "High": return .red
        case "Medium-High": return .orange
        case "Medium": return .yellow
        case "Medium-Low": return .cyan
        case "Low": return .blue
        default: return .gray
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

    private func getRecentBlocks(days: Int) -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }

    private func getCurrentStreak() -> Int {
        let calendar = Calendar.current
        let now = Date()
        var streak = 0
        var currentDate = calendar.startOfDay(for: now)

        while true {
            let dayBlocks = focusBlockManager.focusBlocks.filter { block in
                calendar.isDate(block.startTime, inSameDayAs: currentDate) && !block.wasStoppedEarly
            }

            if dayBlocks.isEmpty {
                break
            }

            streak += 1
            currentDate = calendar.date(byAdding: .day, value: -1, to: currentDate) ?? currentDate

            if streak > 30 { break }
        }

        return streak
    }

    private func getTodayCompletedBlocks() -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        return focusBlockManager.focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: today) && !block.wasStoppedEarly
        }.count
    }
}
