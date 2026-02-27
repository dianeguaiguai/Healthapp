import SwiftUI

// MARK: - Activity Energy Requirements Step View
struct ActivityEnergyRequirementsStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void

    @State private var selectedActivities: Set<String> = []

    // Activity types with descriptions
    // ✅ FIX: Use FocusBlockType rawValues to match with SimplifiedActivityEnergyBaselinesView
    let activities = [
        (id: FocusBlockType.deepWork.rawValue, icon: "brain.head.profile", title: "Deep Work", description: "Coding, writing, analysis"),
        (id: FocusBlockType.creative.rawValue, icon: "paintbrush.fill", title: "Creative Work", description: "Design, brainstorming"),
        (id: FocusBlockType.learning.rawValue, icon: "book.fill", title: "Learning", description: "Study, courses, research"),
        (id: FocusBlockType.meeting.rawValue, icon: "person.3.fill", title: "Meetings", description: "Collaboration, discussions"),
        (id: FocusBlockType.admin.rawValue, icon: "folder.fill", title: "Administrative", description: "Email, paperwork"),
        (id: FocusBlockType.exercise.rawValue, icon: "figure.run", title: "Physical Exercise", description: "Workout, sports")
    ]

    var body: some View {
        ZStack {
            // Background gradient
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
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
                        Text("Which activities need your HIGHEST energy?")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)

                        Text("Tell us which activities need your peak energy so we can optimize your schedule")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }

                    // Selection Count Info
                    if !selectedActivities.isEmpty {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.emeraldGreen)
                            Text("\(selectedActivities.count) of 3 selected")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.emeraldGreen)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.emeraldGreen.opacity(0.1))
                        .cornerRadius(8)
                    }

                    // Activity Grid
                    VStack(spacing: 12) {
                        ForEach(activities, id: \.id) { activity in
                            ActivityButton(
                                icon: activity.icon,
                                title: activity.title,
                                description: activity.description,
                                isSelected: selectedActivities.contains(activity.id),
                                isDisabled: !selectedActivities.contains(activity.id) && selectedActivities.count >= 3
                            ) {
                                toggleActivity(activity.id)
                            }
                        }
                    }

                    // Info Box
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(.orange)
                            .font(.title3)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Why this matters")
                                .font(.subheadline)
                                .fontWeight(.semibold)

                            Text("We'll schedule these activities during your peak energy hours for maximum productivity")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(12)
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 24)
            }

            // Back and Continue Buttons - Fixed layout with proper safe area handling
            VStack(spacing: 0) {
                // Divider
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                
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
                    .buttonStyle(PlainButtonStyle())

                    Button(action: {
                        saveData()
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        HStack(spacing: 8) {
                            Text("Continue")
                            Image(systemName: "arrow.right.circle.fill")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(
                                    selectedActivities.isEmpty ?
                                        Color.gray :
                                        Color.primaryRed
                                )
                                .shadow(color: selectedActivities.isEmpty ? .clear : Color.primaryRed.opacity(0.3), radius: 8, x: 0, y: 4)
                        )
                    }
                    .disabled(selectedActivities.isEmpty)
                }
                .padding(.horizontal, 32)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .background(Color(UIColor.systemBackground))
            }
            }
        }
        .onAppear {
            loadExistingData()
        }
    }

    private func toggleActivity(_ id: String) {
        if selectedActivities.contains(id) {
            selectedActivities.remove(id)
        } else if selectedActivities.count < 3 {
            selectedActivities.insert(id)
        }
        HapticManager.shared.impact(style: .medium)
    }

    private func saveData() {
        UserPreferencesManager.shared.highEnergyActivities = Array(selectedActivities)
    }

    private func loadExistingData() {
        selectedActivities = Set(UserPreferencesManager.shared.highEnergyActivities)
    }
}

// MARK: - Activity Button Component
struct ActivityButton: View {
    let icon: String
    let title: String
    let description: String
    let isSelected: Bool
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(isSelected ? Color.white.opacity(0.2) : Color.primaryRed.opacity(0.1))
                        .frame(width: 50, height: 50)

                    Image(systemName: icon)
                        .font(.title3)
                        .foregroundColor(isSelected ? .white : Color.primaryRed)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(isSelected ? .white : .primary)

                    Text(description)
                        .font(.caption)
                        .foregroundColor(isSelected ? .white.opacity(0.9) : .secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.white)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? Color.primaryRed : Color(.systemGray6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? Color.primaryRed : Color.clear, lineWidth: 2)
            )
            .opacity(isDisabled ? 0.5 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isDisabled)
    }
}
