import Foundation
import SwiftUI

struct OnboardingMealView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    
    @State private var mealQuality: MealQualityLevel = .minimallyProcessed
    @State private var breakfastTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var lunchTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var dinnerTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    
    @State private var showingBreakfastPicker = false
    @State private var showingLunchPicker = false
    @State private var showingDinnerPicker = false
    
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
                VStack(alignment: .leading, spacing: 28) {
                    // Header with FAB Icon
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .fill(Color.orange.opacity(0.2))
                                    .frame(width: 60, height: 60)
                                
                                Image(systemName: "fork.knife")
                                    .font(.system(size: 28))
                                    .foregroundColor(.orange)
                            }
                            
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Meals")
                                    .font(.system(size: 26, weight: .bold))
                                    .foregroundColor(.primary)
                                
                                Text("Fuel vs. Tax")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    
                    // Meal Times
                    VStack(alignment: .leading, spacing: 20) {
                        Text("When do you typically eat?")
                            .font(.headline)
                        
                        // Breakfast
                        MealTimeRow(
                            title: "Breakfast",
                            time: breakfastTime,
                            onTap: { showingBreakfastPicker = true }
                        )
                        
                        // Lunch
                        MealTimeRow(
                            title: "Lunch",
                            time: lunchTime,
                            onTap: { showingLunchPicker = true }
                        )
                        
                        // Dinner
                        MealTimeRow(
                            title: "Dinner",
                            time: dinnerTime,
                            onTap: { showingDinnerPicker = true }
                        )
                    }
                    
                    // Meal Quality
                    VStack(alignment: .leading, spacing: 16) {
                        Text("How would you rate your typical meal quality?")
                            .font(.headline)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            VStack(spacing: 12) {
                                ForEach(MealQualityLevel.allCases, id: \.rawValue) { quality in
                                    Button(action: {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                            HapticManager.shared.impact(style: .light)
                                            mealQuality = quality
                                        }
                                    }) {
                                        HStack(spacing: 12) {
                                            // Emoji
                                            Text(quality.emoji)
                                                .font(.system(size: 28))
                                                .frame(width: 40, height: 40)
                                            
                                            // Quality name and number
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(quality.description)
                                                    .font(.subheadline)
                                                    .fontWeight(.medium)
                                                    .foregroundColor(.primary)
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.8)
                                                
                                                Text("Level \(quality.rawValue)")
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                            }
                                            
                                            Spacer()
                                            
                                            // Selection indicator
                                            if mealQuality == quality {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.title3)
                                                    .foregroundColor(qualityColor(quality))
                                            } else {
                                                Image(systemName: "circle")
                                                    .font(.title3)
                                                    .foregroundColor(.gray.opacity(0.3))
                                            }
                                        }
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 14)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(mealQuality == quality ? qualityColor(quality).opacity(0.15) : Color.gray.opacity(0.05))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(mealQuality == quality ? qualityColor(quality) : Color.clear, lineWidth: 2)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(16)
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
                        saveData()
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
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .sheet(isPresented: $showingBreakfastPicker) {
            MealTimePickerSheet(
                title: "Breakfast Time",
                selectedTime: $breakfastTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .sheet(isPresented: $showingLunchPicker) {
            MealTimePickerSheet(
                title: "Lunch Time",
                selectedTime: $lunchTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .sheet(isPresented: $showingDinnerPicker) {
            MealTimePickerSheet(
                title: "Dinner Time",
                selectedTime: $dinnerTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .onAppear {
            loadExistingData()
        }
    }
    
    private func saveData() {
        var healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") ?? [:]
        healthHabitsData["mealQuality"] = mealQuality.rawValue
        healthHabitsData["breakfastTime"] = breakfastTime.timeIntervalSince1970
        healthHabitsData["lunchTime"] = lunchTime.timeIntervalSince1970
        healthHabitsData["dinnerTime"] = dinnerTime.timeIntervalSince1970
        UserDefaults.standard.set(healthHabitsData, forKey: "onboardingHealthHabits.v2")
        AppLogger.info("[ONBOARDING] Saved meal habits: quality=\(mealQuality.rawValue)", category: .general)
    }
    
    private func loadExistingData() {
        if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") {
            if let qualityValue = healthHabitsData["mealQuality"] as? Int,
               let quality = MealQualityLevel(rawValue: qualityValue) {
                mealQuality = quality
            }
            if let breakfastTimestamp = healthHabitsData["breakfastTime"] as? TimeInterval {
                breakfastTime = Date(timeIntervalSince1970: breakfastTimestamp)
            }
            if let lunchTimestamp = healthHabitsData["lunchTime"] as? TimeInterval {
                lunchTime = Date(timeIntervalSince1970: lunchTimestamp)
            }
            if let dinnerTimestamp = healthHabitsData["dinnerTime"] as? TimeInterval {
                dinnerTime = Date(timeIntervalSince1970: dinnerTimestamp)
            }
        } else if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v1") {
            // Backward compatibility
            if let qualityValue = healthHabitsData["mealQuality"] as? Int,
               let quality = MealQualityLevel(rawValue: qualityValue) {
                mealQuality = quality
            }
            let calendar = Calendar.current
            let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
            breakfastTime = calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: Date()) ?? Date()
            lunchTime = calendar.date(bySettingHour: (wakeHour + 6) % 24, minute: 0, second: 0, of: Date()) ?? Date()
            dinnerTime = calendar.date(bySettingHour: (wakeHour + 12) % 24, minute: 0, second: 0, of: Date()) ?? Date()
        }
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

// MARK: - Meal Time Row Component
struct MealTimeRow: View {
    let title: String
    let time: Date
    let onTap: () -> Void
    
    var body: some View {
        GlassContainer(depth: .subtle, cornerRadius: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text(time, style: .time)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .foregroundColor(.orange)
                }
                Spacer()
                Button("Change") {
                    onTap()
                    HapticManager.shared.impact(style: .light)
                }
                .font(.subheadline)
                .foregroundColor(.orange)
            }
            .padding(20)
        }
    }
}

// MARK: - Meal Time Picker Sheet
struct MealTimePickerSheet: View {
    let title: String
    @Binding var selectedTime: Date
    let onSave: () -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Text(title)
                    .font(.headline)
                    .padding(.top)
                
                DatePicker("", selection: $selectedTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                
                Spacer()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        onSave()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}

