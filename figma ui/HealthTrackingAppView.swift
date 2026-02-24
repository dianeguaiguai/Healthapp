import SwiftUI

// MARK: - Main Health Tracking App View
struct HealthTrackingAppView: View {
    @StateObject private var viewModel = HealthTrackingViewModel()
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Avatar Habitat (Top Card)
                AvatarHabitatView(
                    healthData: viewModel.healthData,
                    currentTime: viewModel.currentTime,
                    onCustomizeAvatar: {
                        viewModel.showCustomizer = true
                    }
                )
                .padding(.horizontal)
                .padding(.top)
                
                // FAB Timeline Cards
                VStack(spacing: 12) {
                    // Water
                    FABWithTimelineView(
                        type: .water,
                        icon: "💧",
                        label: "Water",
                        color: .blue,
                        activities: viewModel.healthData.waterActivities,
                        optimalWindows: [
                            OptimalWindow(startHour: 7, endHour: 9, color: .green),
                            OptimalWindow(startHour: 12, endHour: 14, color: .green),
                            OptimalWindow(startHour: 16, endHour: 18, color: .green)
                        ],
                        currentTime: viewModel.currentTime,
                        onAction: {
                            viewModel.logAction(.water)
                        }
                    )
                    
                    // Meals
                    FABWithTimelineView(
                        type: .meals,
                        icon: "🍽️",
                        label: "Meals",
                        color: Color(red: 0.13, green: 0.59, blue: 0.95),
                        activities: viewModel.healthData.mealActivities,
                        optimalWindows: [
                            OptimalWindow(startHour: 7, endHour: 9, color: Color(red: 1.0, green: 0.84, blue: 0.0)),
                            OptimalWindow(startHour: 12, endHour: 14, color: Color(red: 1.0, green: 0.84, blue: 0.0)),
                            OptimalWindow(startHour: 18, endHour: 20, color: Color(red: 1.0, green: 0.84, blue: 0.0))
                        ],
                        currentTime: viewModel.currentTime,
                        onAction: {
                            viewModel.logAction(.meals)
                        }
                    )
                    
                    // Coffee
                    FABWithTimelineView(
                        type: .coffee,
                        icon: "☕",
                        label: "Coffee",
                        color: Color(red: 0.6, green: 0.4, blue: 0.2),
                        activities: viewModel.healthData.coffeeActivities,
                        optimalWindows: [
                            OptimalWindow(startHour: 9, endHour: 11, color: .orange),
                            OptimalWindow(startHour: 13, endHour: 15, color: .orange)
                        ],
                        currentTime: viewModel.currentTime,
                        onAction: {
                            viewModel.logAction(.coffee)
                        }
                    )
                    
                    // Exercise
                    FABWithTimelineView(
                        type: .exercise,
                        icon: "🏃",
                        label: "Exercise",
                        color: Color(red: 1.0, green: 0.34, blue: 0.13),
                        activities: viewModel.healthData.exerciseActivities,
                        optimalWindows: [
                            OptimalWindow(startHour: 6, endHour: 8, color: .red),
                            OptimalWindow(startHour: 16, endHour: 19, color: .red)
                        ],
                        currentTime: viewModel.currentTime,
                        onAction: {
                            viewModel.logAction(.exercise)
                        }
                    )
                    
                    // Sleep
                    FABWithTimelineView(
                        type: .sleep,
                        icon: "😴",
                        label: "Sleep",
                        color: Color(red: 0.29, green: 0.0, blue: 0.51),
                        activities: viewModel.healthData.sleepHours,
                        optimalWindows: [
                            OptimalWindow(startHour: 22, endHour: 24, color: Color(red: 0.58, green: 0.44, blue: 0.86)),
                            OptimalWindow(startHour: 0, endHour: 7, color: Color(red: 0.58, green: 0.44, blue: 0.86))
                        ],
                        currentTime: viewModel.currentTime,
                        onAction: {
                            viewModel.logAction(.sleep)
                        }
                    )
                    
                    // Light
                    FABWithTimelineView(
                        type: .light,
                        icon: "☀️",
                        label: "Light Exposure",
                        color: Color(red: 1.0, green: 0.84, blue: 0.0),
                        activities: viewModel.healthData.lightExposure,
                        optimalWindows: [
                            OptimalWindow(startHour: 6, endHour: 9, color: Color(red: 1.0, green: 0.92, blue: 0.23)),
                            OptimalWindow(startHour: 11, endHour: 15, color: Color(red: 1.0, green: 0.92, blue: 0.23))
                        ],
                        currentTime: viewModel.currentTime,
                        onAction: {
                            viewModel.logAction(.light)
                        }
                    )
                    
                    // Recovery
                    FABWithTimelineView(
                        type: .recovery,
                        icon: "🧘",
                        label: "Recovery",
                        color: Color(red: 0.4, green: 0.8, blue: 0.67),
                        activities: viewModel.healthData.recoveryActivities,
                        optimalWindows: [
                            OptimalWindow(startHour: 7, endHour: 9, color: Color(red: 0.6, green: 0.9, blue: 0.8)),
                            OptimalWindow(startHour: 19, endHour: 21, color: Color(red: 0.6, green: 0.9, blue: 0.8))
                        ],
                        currentTime: viewModel.currentTime,
                        onAction: {
                            viewModel.logAction(.recovery)
                        }
                    )
                }
                .padding(.horizontal)
                .padding(.bottom, 20)
            }
        }
        .background(Color(red: 0.96, green: 0.97, blue: 0.98))
        .sheet(isPresented: $viewModel.showCustomizer) {
            AvatarCustomizerSheet()
        }
    }
}

// MARK: - Avatar Customizer Sheet (Placeholder)
struct AvatarCustomizerSheet: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack {
                Text("Avatar Customizer")
                    .font(.title)
                Text("Implement your avatar customization UI here")
                    .foregroundColor(.gray)
                    .padding()
                
                Spacer()
            }
            .padding()
            .navigationTitle("Customize Avatar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - View Model
class HealthTrackingViewModel: ObservableObject {
    @Published var healthData: HealthData
    @Published var currentTime: Date
    @Published var showCustomizer: Bool = false
    
    private var timer: Timer?
    
    init() {
        self.currentTime = Date()
        self.healthData = HealthData.example
        
        // Update time every minute
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.currentTime = Date()
        }
    }
    
    deinit {
        timer?.invalidate()
    }
    
    // MARK: - Actions
    func logAction(_ type: ActionType) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        switch type {
        case .water:
            healthData.waterActivities[hour] += 1
            updateScores(metabolic: 5, circadian: 2, neural: 3)
        case .meals:
            healthData.mealActivities[hour] += 1
            updateScores(metabolic: 10, circadian: 3, neural: 5)
        case .coffee:
            healthData.coffeeActivities[hour] += 1
            updateScores(metabolic: 3, circadian: -2, neural: 8)
        case .exercise:
            healthData.exerciseActivities[hour] += 1
            updateScores(metabolic: 15, circadian: 5, neural: 10)
        case .sleep:
            healthData.sleepHours[hour] = 1
            updateScores(metabolic: 5, circadian: 20, neural: 15)
        case .light:
            healthData.lightExposure[hour] += 1
            updateScores(metabolic: 2, circadian: 15, neural: 8)
        case .recovery:
            healthData.recoveryActivities[hour] += 1
            updateScores(metabolic: 5, circadian: 10, neural: 12)
        }
        
        updateAvatarMessage()
    }
    
    private func updateScores(metabolic: Double, circadian: Double, neural: Double) {
        healthData.metabolicScore = min(100, healthData.metabolicScore + metabolic)
        healthData.circadianScore = max(0, min(100, healthData.circadianScore + circadian))
        healthData.neuralScore = min(100, healthData.neuralScore + neural)
    }
    
    private func updateAvatarMessage() {
        let energy = healthData.energyScore
        
        if energy >= 80 {
            healthData.mood = .happy
            healthData.avatarMessage = "I'm feeling amazing! You're taking great care of me! 🌟"
        } else if energy >= 60 {
            healthData.mood = .neutral
            healthData.avatarMessage = "Doing pretty well! Let's keep up the good habits! 💪"
        } else if energy >= 40 {
            healthData.mood = .neutral
            healthData.avatarMessage = "I could use a boost. How about some water or rest? 💧"
        } else {
            healthData.mood = .sad
            healthData.avatarMessage = "I'm not feeling my best... Can we prioritize some self-care? 😔"
        }
    }
}

// MARK: - Preview
#Preview {
    HealthTrackingAppView()
}
