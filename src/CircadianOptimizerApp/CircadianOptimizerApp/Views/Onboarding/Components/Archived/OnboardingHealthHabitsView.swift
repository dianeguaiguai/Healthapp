import Foundation
import SwiftUI

/// Health habits onboarding step (meal quality, coffee timing, hydration)
struct OnboardingHealthHabitsView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    
    @State private var mealQuality: MealQualityLevel = .minimallyProcessed // Default to middle
    @State private var firstCoffeeTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        // Default: 2 hours after wake
        return calendar.date(bySettingHour: (wakeHour + 2) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var hasCoffee: Bool = true
    @State private var hasAfternoonCoffee: Bool = false
    @State private var hydrationRegular: Bool = true // Yes/No for hydration regularity
    @State private var postMealMovement: Bool = false
    @State private var showingCoffeeTimePicker = false // For time picker sheet
    
    private let calendar = Calendar.current
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step \(userPreferences.currentStep) of \(OnboardingStep.allCases.count)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                
                ProgressView(value: userPreferences.progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)
            
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    // Header
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Health Habits")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Text("Help us understand your daily habits to create a personalized energy profile")
                            .font(.title3)
                            .foregroundColor(.secondary)
                    }
                    
                    // Meal Quality Question
                    VStack(alignment: .leading, spacing: 16) {
                        Text("How would you rate your typical meal quality?")
                            .font(.headline)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            HStack(spacing: 10) {
                                ForEach(MealQualityLevel.allCases, id: \.rawValue) { quality in
                                    Button(action: {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                            HapticManager.shared.impact(style: .light)
                                            mealQuality = quality
                                        }
                                    }) {
                                        VStack(spacing: 6) {
                                            // Emoji
                                            Text(quality.emoji)
                                                .font(.system(size: 36))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.8)
                                            
                                            // Description
                                            Text(quality.description)
                                                .font(.caption)
                                                .fontWeight(.medium)
                                                .foregroundColor(.primary)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.center)
                                                .minimumScaleFactor(0.7)
                                            
                                            // Quality number
                                            Text("\(quality.rawValue)")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 110)
                                        .padding(.horizontal, 4)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(mealQuality == quality ? qualityColor(quality).opacity(0.2) : Color.gray.opacity(0.1))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(mealQuality == quality ? qualityColor(quality) : Color.clear, lineWidth: 2)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(20)
                        }
                    }
                    
                    // Post-Meal Movement
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Do you typically walk or move after meals?")
                            .font(.headline)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            HStack {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    postMealMovement = true
                                }) {
                                    HStack {
                                        Image(systemName: postMealMovement ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(postMealMovement ? .primaryRed : .gray)
                                        Text("Yes")
                                            .fontWeight(postMealMovement ? .semibold : .regular)
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(postMealMovement ? Color.primaryRed.opacity(0.1) : Color.clear)
                                    .cornerRadius(10)
                                }
                                .buttonStyle(PlainButtonStyle())
                                
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    postMealMovement = false
                                }) {
                                    HStack {
                                        Image(systemName: !postMealMovement ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(!postMealMovement ? .primaryRed : .gray)
                                        Text("No")
                                            .fontWeight(!postMealMovement ? .semibold : .regular)
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(!postMealMovement ? Color.primaryRed.opacity(0.1) : Color.clear)
                                    .cornerRadius(10)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            .padding(20)
                        }
                    }
                    
                    // Coffee Questions
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Coffee Habits")
                            .font(.headline)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            VStack(spacing: 16) {
                                // Do you drink coffee?
                                HStack {
                                    Text("Do you drink coffee?")
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                    Spacer()
                                    Toggle("", isOn: $hasCoffee)
                                        .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                                }
                                
                                if hasCoffee {
                                    Divider()
                                    
                                    // First coffee time
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("When do you have your first coffee?")
                                            .font(.subheadline)
                                            .foregroundColor(.primary)
                                        
                                        let previewDate = calendar.date(bySettingHour: calendar.component(.hour, from: firstCoffeeTime), minute: 0, second: 0, of: Date()) ?? Date()
                                        HStack {
                                            Text(previewDate, style: .time)
                                                .font(.title3)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.orange)
                                            Spacer()
                                            Button("Change") {
                                                showingCoffeeTimePicker = true
                                                HapticManager.shared.impact(style: .light)
                                            }
                                            .font(.subheadline)
                                            .foregroundColor(.orange)
                                        }
                                    }
                                    
                                    // Afternoon coffee
                                    HStack {
                                        Text("Do you have afternoon coffee?")
                                            .font(.subheadline)
                                            .foregroundColor(.primary)
                                        Spacer()
                                        Toggle("", isOn: $hasAfternoonCoffee)
                                            .toggleStyle(SwitchToggleStyle(tint: .primaryRed))
                                    }
                                }
                            }
                            .padding(20)
                        }
                    }
                    
                    // Hydration Question
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Do you drink water regularly?")
                            .font(.headline)
                        
                        Text("Or do you have issues with hydration?")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            HStack {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    hydrationRegular = true
                                }) {
                                    HStack {
                                        Image(systemName: hydrationRegular ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(hydrationRegular ? .primaryRed : .gray)
                                        Text("Yes, regularly")
                                            .fontWeight(hydrationRegular ? .semibold : .regular)
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(hydrationRegular ? Color.primaryRed.opacity(0.1) : Color.clear)
                                    .cornerRadius(10)
                                }
                                .buttonStyle(PlainButtonStyle())
                                
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    hydrationRegular = false
                                }) {
                                    HStack {
                                        Image(systemName: !hydrationRegular ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(!hydrationRegular ? .primaryRed : .gray)
                                        Text("No, I have issues")
                                            .fontWeight(!hydrationRegular ? .semibold : .regular)
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(!hydrationRegular ? Color.primaryRed.opacity(0.1) : Color.clear)
                                    .cornerRadius(10)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            .padding(20)
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
            
            // Back and Continue Buttons
            VStack(spacing: 0) {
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
                    
                    Button(action: {
                        saveHealthHabits()
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        HStack(spacing: 8) {
                            Text("Continue")
                            Image(systemName: "arrow.right")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.primaryRed)
                        .cornerRadius(14)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 16)
                .background(Color(UIColor.systemBackground))
            }
        }
        .sheet(isPresented: $showingCoffeeTimePicker) {
            CoffeeTimePickerSheet(
                selectedTime: $firstCoffeeTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
    }
    
    private func saveHealthHabits() {
        // Store in UserDefaults
        let healthHabitsData: [String: Any] = [
            "mealQuality": mealQuality.rawValue,
            "firstCoffeeTime": firstCoffeeTime.timeIntervalSince1970,
            "hasCoffee": hasCoffee,
            "hasAfternoonCoffee": hasAfternoonCoffee,
            "hydrationRegular": hydrationRegular,
            "postMealMovement": postMealMovement
        ]
        
        UserDefaults.standard.set(healthHabitsData, forKey: "onboardingHealthHabits.v1")
        AppLogger.info("[ONBOARDING] Saved health habits: mealQuality=\(mealQuality.rawValue), coffee=\(hasCoffee), hydrationRegular=\(hydrationRegular)", category: .general)
    }
    
    private func qualityColor(_ quality: MealQualityLevel) -> Color {
        switch quality {
        case .ultraProcessed: return .red
        case .processed: return .orange
        case .minimallyProcessed: return .yellow
        case .wholeFoods: return .green
        case .nutrientDense: return .blue
        }
    }
}

// MARK: - Preview
struct OnboardingHealthHabitsView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingHealthHabitsView(
            onNext: {},
            onBack: {}
        )
    }
}

