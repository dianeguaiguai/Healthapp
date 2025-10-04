import SwiftUI

// MARK: - Personal Energy Patterns Step View
struct PersonalEnergyPatternsStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void

    @State private var selectedEnergyPeaks: Set<Int> = []
    @State private var selectedEnergySlugs: Set<Int> = []

    // Dynamic time blocks based on user's wake time
    private var timeBlocks: [(hours: [Int], label: String, time: String, icon: String)] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)

        // Start 2 hours before wake time, create 8 blocks of 3 hours each covering 24 hours
        let startHour = (wakeHour - 2 + 24) % 24

        return (0..<8).map { blockIndex in
            let blockStartHour = (startHour + blockIndex * 3) % 24
            let hours = (0..<3).map { hourOffset in
                (blockStartHour + hourOffset) % 24
            }

            let label: String
            let icon: String

            switch blockIndex {
            case 0: (label, icon) = ("Early Hours", "sunrise.fill")
            case 1: (label, icon) = ("Morning", "sun.min.fill")
            case 2: (label, icon) = ("Late Morning", "sun.max.fill")
            case 3: (label, icon) = ("Midday", "sun.max.fill")
            case 4: (label, icon) = ("Afternoon", "sun.haze.fill")
            case 5: (label, icon) = ("Evening", "sunset.fill")
            case 6: (label, icon) = ("Night", "moon.stars.fill")
            case 7: (label, icon) = ("Deep Night", "moon.fill")
            default: (label, icon) = ("Time Block", "clock.fill")
            }

            let timeRange = formatTimeRange(startHour: blockStartHour, hours: 3)

            return (hours: hours, label: label, time: timeRange, icon: icon)
        }
    }

    private func formatTimeRange(startHour: Int, hours: Int) -> String {
        let endHour = (startHour + hours) % 24
        let formatter = DateFormatterCache.hourMinute
        let calendar = Calendar.current
        let baseDate = calendar.startOfDay(for: Date())

        let startDate = calendar.date(bySettingHour: startHour, minute: 0, second: 0, of: baseDate) ?? Date()
        let endDate = calendar.date(bySettingHour: endHour, minute: 0, second: 0, of: baseDate) ?? Date()

        return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(onboardingManager.currentStep) of 6")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }

                ProgressView(value: onboardingManager.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    // Header
                    VStack(alignment: .leading, spacing: 12) {
                        Text("When do YOU feel most energized?")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)

                        Text("Help us understand your natural energy patterns")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }

                    // High Energy Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "bolt.fill")
                                .foregroundColor(.emeraldGreen)
                            Text("I feel ENERGIZED during:")
                                .font(.headline)
                        }

                        Text("Select all that apply")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        VStack(spacing: 12) {
                            ForEach(timeBlocks, id: \.label) { block in
                                TimeBlockButton(
                                    icon: block.icon,
                                    label: block.label,
                                    time: block.time,
                                    isSelected: isBlockSelected(block.hours, in: selectedEnergyPeaks),
                                    color: .emeraldGreen
                                ) {
                                    toggleTimeBlock(block.hours, in: &selectedEnergyPeaks)
                                }
                            }
                        }
                    }

                    // Low Energy Section
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "zzz")
                                .foregroundColor(.orange)
                            Text("I feel SLUGGISH during:")
                                .font(.headline)
                        }

                        Text("Select all that apply")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        VStack(spacing: 12) {
                            ForEach(timeBlocks, id: \.label) { block in
                                TimeBlockButton(
                                    icon: block.icon,
                                    label: block.label,
                                    time: block.time,
                                    isSelected: isBlockSelected(block.hours, in: selectedEnergySlugs),
                                    color: .orange
                                ) {
                                    toggleTimeBlock(block.hours, in: &selectedEnergySlugs)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 24)
            }

            // Back and Continue Buttons
            HStack(spacing: 16) {
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    onBack()
                }) {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .font(.headline)
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                }

                Button(action: {
                    saveData()
                    HapticManager.shared.notification(type: .success)
                    onNext()
                }) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.primaryRed)
                        )
                }
                .disabled(selectedEnergyPeaks.isEmpty && selectedEnergySlugs.isEmpty)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 48)
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .onAppear {
            loadExistingData()
        }
    }

    private func isBlockSelected(_ hours: [Int], in set: Set<Int>) -> Bool {
        return hours.contains(where: { set.contains($0) })
    }

    private func toggleTimeBlock(_ hours: [Int], in set: inout Set<Int>) {
        let isCurrentlySelected = hours.contains(where: { set.contains($0) })

        if isCurrentlySelected {
            // Remove all hours in this block
            hours.forEach { set.remove($0) }
        } else {
            // Add all hours in this block
            hours.forEach { set.insert($0) }
        }

        HapticManager.shared.impact(style: .light)
    }

    private func saveData() {
        UserPreferencesManager.shared.personalEnergyPeaks = Array(selectedEnergyPeaks).sorted()
        UserPreferencesManager.shared.personalEnergySlugs = Array(selectedEnergySlugs).sorted()
    }

    private func loadExistingData() {
        selectedEnergyPeaks = Set(UserPreferencesManager.shared.personalEnergyPeaks)
        selectedEnergySlugs = Set(UserPreferencesManager.shared.personalEnergySlugs)
    }
}

// MARK: - Time Block Button Component
struct TimeBlockButton: View {
    let icon: String
    let label: String
    let time: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .white : color)
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.headline)
                        .foregroundColor(isSelected ? .white : .primary)

                    Text(time)
                        .font(.caption)
                        .foregroundColor(isSelected ? .white.opacity(0.9) : .secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.white)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? color : Color(.systemGray6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? color : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}
