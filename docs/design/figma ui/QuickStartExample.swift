import SwiftUI

// MARK: - Quick Start Example
// This is a minimal working example to get started quickly

@main
struct HealthTrackingApp: App {
    var body: some Scene {
        WindowGroup {
            MainAppView()
        }
    }
}

// MARK: - Main App View
struct MainAppView: View {
    @StateObject private var viewModel = SimpleHealthViewModel()
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Avatar Habitat
                    AvatarHabitatView(
                        healthData: viewModel.healthData,
                        currentTime: viewModel.currentTime,
                        onCustomizeAvatar: {
                            viewModel.showCustomizer = true
                        }
                    )
                    .padding(.horizontal)
                    .padding(.top)
                    
                    // Quick Actions Section
                    VStack(spacing: 12) {
                        Text("Quick Actions")
                            .font(.headline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal)
                        
                        // Water
                        createFAB(
                            icon: "💧",
                            label: "Water",
                            color: .blue,
                            action: { viewModel.logWater() }
                        )
                        
                        // Meals
                        createFAB(
                            icon: "🍽️",
                            label: "Meals",
                            color: Color(red: 0.13, green: 0.59, blue: 0.95),
                            action: { viewModel.logMeal() }
                        )
                        
                        // Coffee
                        createFAB(
                            icon: "☕",
                            label: "Coffee",
                            color: Color(red: 0.6, green: 0.4, blue: 0.2),
                            action: { viewModel.logCoffee() }
                        )
                        
                        // Exercise
                        createFAB(
                            icon: "🏃",
                            label: "Exercise",
                            color: Color(red: 1.0, green: 0.34, blue: 0.13),
                            action: { viewModel.logExercise() }
                        )
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
            }
            .background(Color(red: 0.96, green: 0.97, blue: 0.98))
            .navigationTitle("Health Tracker")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $viewModel.showCustomizer) {
            CustomizerPlaceholderView()
        }
    }
    
    // Helper to create simple FAB buttons
    private func createFAB(icon: String, label: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Icon circle
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 60, height: 60)
                        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                    
                    Text(icon)
                        .font(.system(size: 30))
                }
                
                // Label
                Text(label)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.gray.opacity(0.8))
                
                Spacer()
                
                // Score badge
                Text("\(viewModel.getActionCount(for: label))")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 30, height: 30)
                    .background(color)
                    .clipShape(Circle())
            }
            .padding()
            .background(Color.white.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

// MARK: - Simple View Model
class SimpleHealthViewModel: ObservableObject {
    @Published var healthData: HealthData
    @Published var currentTime: Date
    @Published var showCustomizer = false
    
    private var waterCount = 0
    private var mealCount = 0
    private var coffeeCount = 0
    private var exerciseCount = 0
    
    private var timer: Timer?
    
    init() {
        self.currentTime = Date()
        self.healthData = HealthData(
            metabolicScore: 65,
            circadianScore: 55,
            neuralScore: 70,
            mood: .neutral,
            avatarMessage: "Ready to start your health journey! 🌟"
        )
        
        startTimer()
    }
    
    deinit {
        timer?.invalidate()
    }
    
    private func startTimer() {
        // Update time every minute
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.currentTime = Date()
        }
    }
    
    // MARK: - Actions
    func logWater() {
        waterCount += 1
        updateScores(metabolic: 5, circadian: 2, neural: 3)
        updateMessage("Great! Staying hydrated! 💧")
    }
    
    func logMeal() {
        mealCount += 1
        updateScores(metabolic: 10, circadian: 3, neural: 5)
        updateMessage("Yum! Fuel for the day! 🍽️")
    }
    
    func logCoffee() {
        coffeeCount += 1
        updateScores(metabolic: 3, circadian: -2, neural: 8)
        updateMessage("Energy boost incoming! ☕")
    }
    
    func logExercise() {
        exerciseCount += 1
        updateScores(metabolic: 15, circadian: 5, neural: 10)
        updateMessage("Amazing workout! I feel stronger! 💪")
    }
    
    func getActionCount(for label: String) -> Int {
        switch label {
        case "Water": return waterCount
        case "Meals": return mealCount
        case "Coffee": return coffeeCount
        case "Exercise": return exerciseCount
        default: return 0
        }
    }
    
    // MARK: - Private Helpers
    private func updateScores(metabolic: Double, circadian: Double, neural: Double) {
        healthData.metabolicScore = min(100, healthData.metabolicScore + metabolic)
        healthData.circadianScore = max(0, min(100, healthData.circadianScore + circadian))
        healthData.neuralScore = min(100, healthData.neuralScore + neural)
        
        updateMood()
    }
    
    private func updateMood() {
        let energy = healthData.energyScore
        
        if energy >= 80 {
            healthData.mood = .happy
        } else if energy >= 40 {
            healthData.mood = .neutral
        } else {
            healthData.mood = .sad
        }
    }
    
    private func updateMessage(_ message: String) {
        healthData.avatarMessage = message
        
        // Reset to standard message after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self = self else { return }
            let energy = self.healthData.energyScore
            
            if energy >= 80 {
                self.healthData.avatarMessage = "Feeling amazing! We're crushing it! 🌟"
            } else if energy >= 60 {
                self.healthData.avatarMessage = "Doing well! Let's keep it up! 💪"
            } else if energy >= 40 {
                self.healthData.avatarMessage = "Could use a boost. Water? Rest? 💧"
            } else {
                self.healthData.avatarMessage = "Need some self-care today 💙"
            }
        }
    }
}

// MARK: - Customizer Placeholder
struct CustomizerPlaceholderView: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Image(systemName: "person.circle.fill")
                    .font(.system(size: 80))
                    .foregroundColor(.blue.opacity(0.5))
                
                Text("Avatar Customizer")
                    .font(.title)
                
                Text("Customize your digital twin here")
                    .foregroundColor(.gray)
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("• Change avatar type")
                    Text("• Adjust skin tone")
                    Text("• Select hair style & color")
                    Text("• Customize clothing")
                }
                .foregroundColor(.gray)
                .padding()
                .background(Color.gray.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                Spacer()
                
                Button("Coming Soon") {
                    // Will implement full customizer
                }
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding()
            .navigationTitle("Customize")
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

// MARK: - Preview
#Preview {
    MainAppView()
}

// MARK: - Usage Notes
/*
 
 QUICK START GUIDE
 =================
 
 1. Copy this file to your Xcode project
 2. Make sure all other Nurture Interface files are included:
    - DynamicSkyHabitatView.swift
    - CircularPillarGaugeView.swift
    - AvatarHabitatView.swift
    - AnimatedAvatarView.swift (existing)
    
 3. Run the app! It should work immediately with mock data
 
 4. To integrate with your backend:
    - Replace SimpleHealthViewModel with your actual ViewModel
    - Add API calls to log actions
    - Fetch real health data from server
    
 5. For full timeline functionality:
    - Replace createFAB() with FABWithTimelineView
    - Add optimal windows data from backend
    - Include 24-hour activity arrays
 
 NEXT STEPS
 ==========
 
 A. Add Timeline Views:
    Replace simple FAB buttons with full FABWithTimelineView
    components to show 24-hour timelines with optimal windows.
 
 B. Backend Integration:
    See INTEGRATION_GUIDE.md for API endpoint details.
 
 C. Avatar Customization:
    Implement full customizer UI using AvatarCustomizer component.
 
 D. Add More Features:
    - Local notifications for optimal times
    - HealthKit integration
    - Widget support
    - Watch app
 
 */
