import SwiftUI

// MARK: - Morning Briefing Card Component
struct MorningBriefingCard: View {
    @ObservedObject var userPreferences = UserPreferencesManager.shared
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    let onCreateBlock: () -> Void

    @State private var currentHour: Int = Calendar.current.component(.hour, from: Date())
    @State private var isDismissed: Bool = false

    var body: some View {
        if !isDismissed {
            VStack(alignment: .leading, spacing: 20) {
            // Header with greeting
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(getGreeting())
                        .font(.title2.bold())
                        .foregroundColor(.primary)

                    if !userPreferences.userName.isEmpty {
                        Text("Here's your day at a glance")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }

                Spacer()

                Image(systemName: getGreetingIcon())
                    .font(.system(size: 32))
                    .foregroundColor(.orange)

                // Dismiss button
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    let key = "morningBriefing_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
                    UserDefaults.standard.set(true, forKey: key)
                    isDismissed = true
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(PlainButtonStyle())
            }

            Divider()

            // Key Insights
            VStack(alignment: .leading, spacing: 16) {
                // Peak hours insight
                InsightRow(
                    icon: "bolt.fill",
                    iconColor: .emeraldGreen,
                    title: "Peak Hours Today",
                    detail: getPeakHoursMessage()
                )

                // Best activity timing
                if let bestActivity = getBestActivityNow() {
                    InsightRow(
                        icon: "star.fill",
                        iconColor: .orange,
                        title: "Perfect Time For",
                        detail: bestActivity
                    )
                }

                // Caffeine timing (if applicable)
                if shouldShowCaffeineGuidance() {
                    InsightRow(
                        icon: "cup.and.saucer.fill",
                        iconColor: .primaryRed,
                        title: "Caffeine Window",
                        detail: getCaffeineMessage()
                    )
                }
            }

            Divider()

            // CTA Button
            Button(action: {
                HapticManager.shared.impact(style: .medium)
                onCreateBlock()
            }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)

                    Text(hasExistingBlocks() ? "Create Focus Block" : "Create Your First Block")
                        .font(.headline)

                    Spacer()

                    Image(systemName: "arrow.right")
                        .font(.headline)
                }
                .foregroundColor(.white)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [
                                    Color.primaryRed,
                                    Color.primaryRed.opacity(0.8)
                                ]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.orange.opacity(0.1),
                            Color.orange.opacity(0.05)
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.orange.opacity(0.3), lineWidth: 2)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 6)
        .onAppear {
            // Update current hour
            Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
                currentHour = Calendar.current.component(.hour, from: Date())
            }

            // Load dismiss state
            let key = "morningBriefing_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
            isDismissed = UserDefaults.standard.bool(forKey: key)
        }
        }
    }

    // MARK: - Helper Methods

    private func getGreeting() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        let name = userPreferences.userName.isEmpty ? "" : ", \(userPreferences.userName.components(separatedBy: " ").first ?? "")"

        if hour < 5 {
            return "Still awake\(name)?"
        } else if hour < 12 {
            return "Good morning\(name)!"
        } else if hour < 17 {
            return "Good afternoon\(name)!"
        } else {
            return "Good evening\(name)!"
        }
    }

    private func getGreetingIcon() -> String {
        let hour = Calendar.current.component(.hour, from: Date())

        if hour < 5 {
            return "moon.stars.fill"
        } else if hour < 8 {
            return "sunrise.fill"
        } else if hour < 12 {
            return "sun.min.fill"
        } else if hour < 17 {
            return "sun.max.fill"
        } else {
            return "sunset.fill"
        }
    }

    private func getPeakHoursMessage() -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)

        // Peak energy typically 2-6 hours after waking
        let peakStart = (wakeHour + 2) % 24
        let peakEnd = (wakeHour + 6) % 24

        let formatter = DateFormatterCache.hourMinute
        let baseDate = calendar.startOfDay(for: Date())

        if let startDate = calendar.date(bySettingHour: peakStart, minute: 0, second: 0, of: baseDate),
           let endDate = calendar.date(bySettingHour: peakEnd, minute: 0, second: 0, of: baseDate) {
            return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
        }

        return "Mid-morning to early afternoon"
    }

    private func getBestActivityNow() -> String? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: Date())
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)

        // Calculate hours since waking
        var hoursSinceWaking = currentHour - wakeHour
        if hoursSinceWaking < 0 { hoursSinceWaking += 24 }

        // Peak hours: 2-6 hours after waking
        if hoursSinceWaking >= 2 && hoursSinceWaking <= 6 {
            // Return first high-energy activity if available
            if let firstActivity = userPreferences.highEnergyActivities.first {
                return firstActivity
            }
            return "Deep Work & Creative Tasks"
        }

        // Early hours: 0-2 hours after waking
        if hoursSinceWaking >= 0 && hoursSinceWaking < 2 {
            return "Light Tasks & Planning"
        }

        // Afternoon: 6-10 hours after waking
        if hoursSinceWaking >= 6 && hoursSinceWaking < 10 {
            return "Meetings & Collaboration"
        }

        return nil
    }

    private func shouldShowCaffeineGuidance() -> Bool {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: Date())
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)

        // Show caffeine guidance in morning hours (within 6 hours of waking)
        var hoursSinceWaking = currentHour - wakeHour
        if hoursSinceWaking < 0 { hoursSinceWaking += 24 }

        return hoursSinceWaking >= 0 && hoursSinceWaking <= 6
    }

    private func getCaffeineMessage() -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)

        // Optimal caffeine: 90-120 min after waking (Huberman protocol)
        let caffeineStart = (wakeHour + 2) % 24
        let caffeineEnd = (wakeHour + 9) % 24

        let formatter = DateFormatterCache.hourMinute
        let baseDate = calendar.startOfDay(for: Date())

        if let startDate = calendar.date(bySettingHour: caffeineStart, minute: 0, second: 0, of: baseDate),
           let endDate = calendar.date(bySettingHour: caffeineEnd, minute: 0, second: 0, of: baseDate) {
            return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
        }

        return "90 min - 9 hours after waking"
    }

    private func hasExistingBlocks() -> Bool {
        return !focusBlockManager.focusBlocks.isEmpty
    }
}

// MARK: - Insight Row Component
struct InsightRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(iconColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)

                Text(detail)
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)
            }

            Spacer()
        }
    }
}

// MARK: - Preview
struct MorningBriefingCard_Previews: PreviewProvider {
    static var previews: some View {
        MorningBriefingCard(onCreateBlock: {})
            .environmentObject(FocusBlockManager())
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
