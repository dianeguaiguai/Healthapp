import SwiftUI

// MARK: - Personal Energy Patterns Step View
struct PersonalEnergyPatternsStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void

    @State private var selectedEnergyPeaks: Set<Int> = []
    @State private var selectedEnergySlugs: Set<Int> = []

    // Time blocks for selection
    let timeBlocks = [
        (range: 5..<8, label: "Early Morning", time: "5-8 AM", icon: "sunrise.fill"),
        (range: 8..<11, label: "Mid Morning", time: "8-11 AM", icon: "sun.min.fill"),
        (range: 11..<14, label: "Midday", time: "11 AM-2 PM", icon: "sun.max.fill"),
        (range: 14..<17, label: "Afternoon", time: "2-5 PM", icon: "sun.haze.fill"),
        (range: 17..<20, label: "Evening", time: "5-8 PM", icon: "sunset.fill"),
        (range: 20..<24, label: "Night", time: "8 PM-12 AM", icon: "moon.fill")
    ]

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
                                    isSelected: isBlockSelected(block.range, in: selectedEnergyPeaks),
                                    color: .emeraldGreen
                                ) {
                                    toggleTimeBlock(block.range, in: &selectedEnergyPeaks)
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
                                    isSelected: isBlockSelected(block.range, in: selectedEnergySlugs),
                                    color: .orange
                                ) {
                                    toggleTimeBlock(block.range, in: &selectedEnergySlugs)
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

    private func isBlockSelected(_ range: Range<Int>, in set: Set<Int>) -> Bool {
        return range.contains(where: { set.contains($0) })
    }

    private func toggleTimeBlock(_ range: Range<Int>, in set: inout Set<Int>) {
        let hoursInRange = Array(range)
        let isCurrentlySelected = range.contains(where: { set.contains($0) })

        if isCurrentlySelected {
            // Remove all hours in this range
            hoursInRange.forEach { set.remove($0) }
        } else {
            // Add all hours in this range
            hoursInRange.forEach { set.insert($0) }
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
