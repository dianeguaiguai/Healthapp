import SwiftUI

// MARK: - Morning Briefing Card Component
/// Simplified morning check-in: auto sleep insight + 1-tap energy level
struct MorningBriefingCard: View {
    @ObservedObject var userPreferences = UserPreferencesManager.shared
    @ObservedObject var healthKitManager = HealthKitManager.shared
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    @State private var isDismissed: Bool = false
    @State private var currentEnergyLevel: Int? = nil
    @State private var hasSubmittedReflection: Bool = false

    var body: some View {
        if !isDismissed {
            GlassContainer(depth: .deep, cornerRadius: 16, waterTheme: true) {
                VStack(alignment: .leading, spacing: 16) {
                    // Header with greeting
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(getGreeting())
                                .font(.title2.bold())
                                .foregroundColor(.primary)

                            Text(getSubtitle())
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: getGreetingIcon())
                            .font(.system(size: 28))
                            .foregroundColor(.orange)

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

                    // Auto-generated sleep insight (no input required)
                    if let sleepInsight = getSleepInsight() {
                        HStack(spacing: 10) {
                            Image(systemName: "bed.double.fill")
                                .font(.system(size: 16))
                                .foregroundColor(.blue)
                                .frame(width: 24)

                            Text(sleepInsight)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.blue.opacity(0.06))
                        .cornerRadius(10)
                    }

                    if !hasSubmittedReflection {
                        Divider()

                        // Single question: How's your energy?
                        VStack(alignment: .leading, spacing: 10) {
                            Text("How's your energy right now?")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            HStack(spacing: 10) {
                                ForEach(1...5, id: \.self) { level in
                                    Button(action: {
                                        currentEnergyLevel = level
                                        HapticManager.shared.impact(style: .light)
                                        // Auto-submit after tap
                                        submitMorningReflection()
                                    }) {
                                        VStack(spacing: 4) {
                                            Text(getEnergyEmoji(level))
                                                .font(.title2)

                                            Text("\(level)")
                                                .font(.caption2)
                                                .fontWeight(.bold)
                                                .foregroundColor(currentEnergyLevel == level ? .blue : .secondary)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10)
                                                .fill(currentEnergyLevel == level ? Color.blue.opacity(0.2) : Color.gray.opacity(0.1))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(currentEnergyLevel == level ? Color.blue : Color.clear, lineWidth: 2)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    } else {
                        Divider()

                        // Submitted: show 1-2 concise personalized tips
                        VStack(spacing: 10) {
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.emeraldGreen)

                                Text("Energy logged: \(currentEnergyLevel ?? 3)/5")
                                    .font(.subheadline.bold())
                                    .foregroundColor(.primary)

                                Spacer()
                            }

                            // One actionable tip based on energy level
                            if let tip = getPersonalizedTip() {
                                HStack(spacing: 10) {
                                    Image(systemName: "lightbulb.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(.orange)
                                        .frame(width: 24)

                                    Text(tip)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }

                            // Caffeine window if applicable
                            if let caffeineTip = getCaffeineTip() {
                                HStack(spacing: 10) {
                                    Image(systemName: "cup.and.saucer.fill")
                                        .font(.system(size: 14))
                                        .foregroundColor(.brown)
                                        .frame(width: 24)

                                    Text(caffeineTip)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.emeraldGreen.opacity(0.06))
                        .cornerRadius(10)
                    }
                }
            }
            .onAppear {
                let key = "morningBriefing_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
                isDismissed = UserDefaults.standard.bool(forKey: key)
                loadTodayMorningReflection()
            }
        }
    }

    // MARK: - Greeting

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

    private func getSubtitle() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 {
            return "Here's your day at a glance"
        } else {
            return "Quick energy check-in"
        }
    }

    private func getGreetingIcon() -> String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 5 { return "moon.stars.fill" }
        else if hour < 8 { return "sunrise.fill" }
        else if hour < 12 { return "sun.min.fill" }
        else if hour < 17 { return "sun.max.fill" }
        else { return "sunset.fill" }
    }

    // MARK: - Sleep Insight (auto-generated, no input)

    private func getSleepInsight() -> String? {
        let healthKit = healthKitManager
        let calendar = Calendar.current

        // Check for valid sleep data
        let hasFreshData = healthKit.todayWakeTime != nil &&
                          calendar.isDateInToday(healthKit.todayWakeTime!) &&
                          healthKit.sleepQuality != "Unknown" &&
                          healthKit.sleepQuality != "No data" &&
                          healthKit.sleepQuality != "Loading..."

        if !hasFreshData && healthKit.authorizationStatus == .sharingAuthorized {
            let hour = calendar.component(.hour, from: Date())
            if hour >= 6 { healthKit.loadHealthData() }
        }

        guard hasFreshData ||
              (healthKit.sleepQuality != "Unknown" &&
               healthKit.sleepQuality != "No data" &&
               healthKit.sleepQuality != "Loading...") else {
            return nil
        }

        // Check staleness
        if let bedtime = healthKit.lastNightBedtime {
            let hoursSinceBedtime = Date().timeIntervalSince(bedtime) / 3600
            if hoursSinceBedtime > 36 { return nil }
        }

        let sleepDuration = healthKit.lastNightSleep / 3600.0
        let sleepQuality = healthKit.sleepQuality

        guard sleepDuration > 0 else { return nil }

        switch sleepQuality {
        case "Excellent":
            return "\(String(format: "%.1f", sleepDuration))h sleep (Excellent) — strong energy day ahead"
        case "Good":
            return "\(String(format: "%.1f", sleepDuration))h sleep (Good) — solid foundation"
        case "Fair":
            return "\(String(format: "%.1f", sleepDuration))h sleep (Fair) — steady energy expected"
        case "Poor", "Very Poor":
            return "\(String(format: "%.1f", sleepDuration))h sleep (\(sleepQuality)) — gentle approach today"
        default:
            return "\(String(format: "%.1f", sleepDuration))h sleep last night"
        }
    }

    // MARK: - Energy Emoji

    private func getEnergyEmoji(_ level: Int) -> String {
        switch level {
        case 1: return "🪫"
        case 2: return "🔋"
        case 3: return "🔋"
        case 4: return "🔋"
        case 5: return "⚡"
        default: return "🔋"
        }
    }

    // MARK: - Personalized Tips (concise, 1-2 max)

    private func getPersonalizedTip() -> String? {
        guard let energy = currentEnergyLevel else { return nil }

        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)
        let currentHour = calendar.component(.hour, from: Date())
        var hoursSinceWaking = currentHour - wakeHour
        if hoursSinceWaking < 0 { hoursSinceWaking += 24 }

        let isInPeakWindow = hoursSinceWaking >= 2 && hoursSinceWaking <= 6

        switch energy {
        case 4...5:
            if isInPeakWindow {
                return "Peak energy window — great time for your most demanding work"
            }
            return "High energy — tackle important tasks now"
        case 3:
            if isInPeakWindow {
                return "Peak window active — steady focus work recommended"
            }
            return "Moderate energy — good for routine tasks"
        case 1...2:
            if hoursSinceWaking < 2 {
                return "Energy building — light tasks first, peak comes in \(2 - hoursSinceWaking)h"
            }
            return "Low energy — start small and build momentum"
        default:
            return nil
        }
    }

    private func getCaffeineTip() -> String? {
        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: Date())
        let wakeHour = calendar.component(.hour, from: userPreferences.wakeTime)
        var hoursSinceWaking = currentHour - wakeHour
        if hoursSinceWaking < 0 { hoursSinceWaking += 24 }

        // Only show caffeine tip in the morning window (0-6 hours after wake)
        guard hoursSinceWaking <= 6 else { return nil }

        let coffeeCount = CoffeeManager.shared.todayCount
        let optimalStart = wakeHour + 2
        let isInOptimalWindow = currentHour >= optimalStart

        if coffeeCount == 0 {
            if isInOptimalWindow {
                return "Good time for coffee (90+ min after wake)"
            } else {
                return "Wait \(optimalStart - currentHour)h for optimal coffee timing"
            }
        }
        return nil
    }

    // MARK: - Reflection Persistence

    private func submitMorningReflection() {
        guard let energyLevel = currentEnergyLevel else { return }

        // Create data with defaults for removed fields (backward compatible)
        let morningReflection = MorningReflectionData(
            currentEnergyLevel: energyLevel,
            energyIntention: .flexibleAdaptive, // Default for simplified flow
            priorityFocus: "" // No longer collected
        )

        EnergyDataManager.shared.submitMorningReflection(morningReflection)

        // Save to UserDefaults for daily access
        let dateKey = DateFormatterCache.dateKey.string(from: Date())
        let key = "morningReflection_\(dateKey)"

        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(morningReflection)
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            AppLogger.error("Failed to save morning reflection: \(error)", category: .feedback)
        }

        HapticManager.shared.notification(type: .success)
        withAnimation(.easeInOut(duration: 0.3)) {
            hasSubmittedReflection = true
        }

        AppLogger.info("Morning reflection submitted: Energy \(energyLevel)/5", category: .feedback)
    }

    private func loadTodayMorningReflection() {
        let dateKey = DateFormatterCache.dateKey.string(from: Date())
        let key = "morningReflection_\(dateKey)"

        guard let data = UserDefaults.standard.data(forKey: key) else {
            hasSubmittedReflection = false
            return
        }

        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let morningReflection = try decoder.decode(MorningReflectionData.self, from: data)
            hasSubmittedReflection = true
            currentEnergyLevel = morningReflection.currentEnergyLevel
        } catch {
            AppLogger.error("Failed to load morning reflection: \(error)", category: .feedback)
            hasSubmittedReflection = false
        }
    }
}

// MARK: - Insight Row Component (shared)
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
        MorningBriefingCard()
            .environmentObject(FocusBlockManager())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}
