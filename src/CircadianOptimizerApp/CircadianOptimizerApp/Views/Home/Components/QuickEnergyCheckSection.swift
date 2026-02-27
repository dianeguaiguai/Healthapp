import Foundation
import SwiftUI

struct QuickEnergyCheckSection: View {
    // Phase 2: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var feedbackManager: FeedbackManager

    @State private var selectedEnergyRating: Int? = nil
    @State private var lastCheckTime: Date = Date()
    @State private var showingCheckAnimation = false

    // Using TimeUpdateService instead of individual timer
    @StateObject private var timeUpdateService = TimeUpdateService.shared

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Energy Check-in", systemImage: "heart.fill")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()

                    if let lastCheck = getLastCheckTime() {
                        Text("Last: \(lastCheck, style: .time)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                if shouldShowEnergyCheck() {
                    VStack(spacing: 12) {
                        Text("How's your energy feeling right now?")
                            .font(.subheadline)
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.center)

                        HStack(spacing: 16) {
                            ForEach(1...5, id: \.self) { rating in
                                EnergyRatingButton(
                                    rating: rating,
                                    isSelected: selectedEnergyRating == rating,
                                    showAnimation: showingCheckAnimation && selectedEnergyRating == rating,
                                    onTap: {
                                        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                                            selectedEnergyRating = rating
                                            showingCheckAnimation = true
                                        }

                                        saveEnergyRating(rating)

                                        HapticManager.shared.impact(style: .light)

                                        // Reset animation after delay
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                            showingCheckAnimation = false
                                        }
                                    }
                                )
                            }
                        }

                        if selectedEnergyRating != nil {
                            Text(getEnergyResponseText())
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .transition(.opacity.combined(with: .scale))
                        }
                    }
                } else {
                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Text(getLastRatingEmoji())
                                .font(.title2)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Energy logged: \(getLastRatingText())")
                                    .font(.subheadline)
                                    .foregroundColor(.primary)

                                Text("Check back in \(getNextCheckTime())")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        // Auto-reset message (no manual button needed)
                        Text("Available again in \(getNextCheckTime())")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(20)
        }
        .onReceive(timeUpdateService.minutePublisher) { _ in
            // Auto-reset after 2 hours
            if selectedEnergyRating != nil {
                let timeSinceLastCheck = Date().timeIntervalSince(lastCheckTime)
                if timeSinceLastCheck > (2 * 60 * 60) {
                    resetEnergyCheck()
                }
            }
        }
    }

    // MARK: - Helper Functions

    private func shouldShowEnergyCheck() -> Bool {
        // Show check-in if no rating today or if it's been more than 2 hours
        if selectedEnergyRating == nil {
            return true
        }

        let timeSinceLastCheck = Date().timeIntervalSince(lastCheckTime)
        return timeSinceLastCheck > (2 * 60 * 60) // 2 hours
    }

    private func saveEnergyRating(_ rating: Int) {
        lastCheckTime = Date()

        // Phase 2: Submit via FeedbackManager (feeds into adaptive learning system)
        feedbackManager.submitQuickCheckIn(energyLevel: rating)

        // Save to UserDefaults for UI persistence
        let key = "energyRating_\(DateFormatterCache.dateKey.string(from: Date()))"
        UserDefaults.standard.set(rating, forKey: key)
        UserDefaults.standard.set(Date(), forKey: "lastEnergyCheckTime")

        // Record activity for streak tracking
        StreakManager.shared.recordActivity()
    }

    private func getLastCheckTime() -> Date? {
        return UserDefaults.standard.object(forKey: "lastEnergyCheckTime") as? Date
    }

    private func getLastRatingEmoji() -> String {
        let key = "energyRating_\(DateFormatterCache.dateKey.string(from: Date()))"
        let rating = UserDefaults.standard.integer(forKey: key)

        switch rating {
        case 5: return "🔥"
        case 4: return "⚡"
        case 3: return "😊"
        case 2: return "😴"
        case 1: return "😵"
        default: return "❓"
        }
    }

    private func getLastRatingText() -> String {
        let key = "energyRating_\(DateFormatterCache.dateKey.string(from: Date()))"
        let rating = UserDefaults.standard.integer(forKey: key)

        switch rating {
        case 5: return "Peak Energy"
        case 4: return "High Energy"
        case 3: return "Good Energy"
        case 2: return "Low Energy"
        case 1: return "Very Low"
        default: return "Unknown"
        }
    }

    private func getNextCheckTime() -> String {
        guard let lastCheck = getLastCheckTime() else { return "2 hours" }

        let nextCheck = lastCheck.addingTimeInterval(2 * 60 * 60) // 2 hours
        let timeUntilNext = nextCheck.timeIntervalSince(Date())

        if timeUntilNext <= 0 {
            return "now"
        }

        let hours = Int(timeUntilNext) / Int(AppConstants.Duration.oneHour)
        let minutes = Int(timeUntilNext) % Int(AppConstants.Duration.oneHour) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func getEnergyResponseText() -> String {
        guard let rating = selectedEnergyRating else { return "" }

        switch rating {
        case 5:
            return "Amazing! Perfect time for your most challenging tasks. 🚀"
        case 4:
            return "Great energy! Good for focus work and creative tasks. ✨"
        case 3:
            return "Solid energy. Perfect for meetings and moderate tasks. 👍"
        case 2:
            return "Low energy. Consider lighter tasks or a short break. 🌱"
        case 1:
            return "Time to rest and recharge. Your body needs recovery. 🛌"
        default:
            return ""
        }
    }

    private func resetEnergyCheck() {
        selectedEnergyRating = nil
    }
}
