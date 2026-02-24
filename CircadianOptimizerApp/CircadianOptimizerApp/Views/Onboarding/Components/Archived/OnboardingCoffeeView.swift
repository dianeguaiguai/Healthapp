import Foundation
import SwiftUI

struct OnboardingCoffeeView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var hasCoffee: Bool = true
    @State private var numberOfCups: Int = 2
    @State private var firstCoffeeTime: Date = {
        let calendar = Calendar.current
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let wakeHour = calendar.component(.hour, from: wakeTime)
        return calendar.date(bySettingHour: (wakeHour + 2) % 24, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var lastCoffeeTime: Date = {
        let calendar = Calendar.current
        return calendar.date(bySettingHour: 14, minute: 0, second: 0, of: Date()) ?? Date()
    }()
    @State private var showingFirstTimePicker = false
    @State private var showingLastTimePicker = false
    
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
                    // Header with FAB Icon
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .fill(Color.brown.opacity(0.2))
                                    .frame(width: 60, height: 60)
                                
                                Image(systemName: "cup.and.saucer.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.brown)
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Coffee")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.primary)
                                
                                Text("Strategic Defense")
                                    .font(.title3)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    
                    // Do you drink coffee?
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Do you drink coffee?")
                            .font(.headline)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            HStack {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    hasCoffee = true
                                }) {
                                    HStack {
                                        Image(systemName: hasCoffee ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(hasCoffee ? .brown : .gray)
                                        Text("Yes")
                                            .fontWeight(hasCoffee ? .semibold : .regular)
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(hasCoffee ? Color.brown.opacity(0.1) : Color.clear)
                                    .cornerRadius(10)
                                }
                                .buttonStyle(PlainButtonStyle())
                                
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    hasCoffee = false
                                }) {
                                    HStack {
                                        Image(systemName: !hasCoffee ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(!hasCoffee ? .brown : .gray)
                                        Text("No")
                                            .fontWeight(!hasCoffee ? .semibold : .regular)
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(!hasCoffee ? Color.brown.opacity(0.1) : Color.clear)
                                    .cornerRadius(10)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            .padding(20)
                        }
                    }
                    
                    if hasCoffee {
                        // Number of cups
                        VStack(alignment: .leading, spacing: 16) {
                            Text("How many cups per day?")
                                .font(.headline)
                            
                            GlassContainer(depth: .subtle, cornerRadius: 16) {
                                VStack(spacing: 12) {
                                    Picker("Number of cups", selection: $numberOfCups) {
                                        ForEach(1...10, id: \.self) { cups in
                                            Text("\(cups) \(cups == 1 ? "cup" : "cups")").tag(cups)
                                        }
                                    }
                                    .pickerStyle(.wheel)
                                    .frame(height: 120)
                                }
                                .padding(20)
                            }
                        }
                        
                        // First coffee time
                        VStack(alignment: .leading, spacing: 16) {
                            Text("When do you have your first coffee?")
                                .font(.headline)
                            
                            GlassContainer(depth: .subtle, cornerRadius: 16) {
                                VStack(alignment: .leading, spacing: 12) {
                                    let previewDate = calendar.date(bySettingHour: calendar.component(.hour, from: firstCoffeeTime), minute: 0, second: 0, of: Date()) ?? Date()
                                    HStack {
                                        Text(previewDate, style: .time)
                                            .font(.title3)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.brown)
                                        Spacer()
                                        Button("Change") {
                                            showingFirstTimePicker = true
                                            HapticManager.shared.impact(style: .light)
                                        }
                                        .font(.subheadline)
                                        .foregroundColor(.brown)
                                    }
                                }
                                .padding(20)
                            }
                        }
                        
                        // Last coffee time (if more than 1 cup)
                        if numberOfCups > 1 {
                            VStack(alignment: .leading, spacing: 16) {
                                Text("When do you have your last coffee?")
                                    .font(.headline)
                                
                                GlassContainer(depth: .subtle, cornerRadius: 16) {
                                    VStack(alignment: .leading, spacing: 12) {
                                        let previewDate = calendar.date(bySettingHour: calendar.component(.hour, from: lastCoffeeTime), minute: 0, second: 0, of: Date()) ?? Date()
                                        HStack {
                                            Text(previewDate, style: .time)
                                                .font(.title3)
                                                .fontWeight(.semibold)
                                                .foregroundColor(.brown)
                                            Spacer()
                                            Button("Change") {
                                                showingLastTimePicker = true
                                                HapticManager.shared.impact(style: .light)
                                            }
                                            .font(.subheadline)
                                            .foregroundColor(.brown)
                                        }
                                    }
                                    .padding(20)
                                }
                            }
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
        .sheet(isPresented: $showingFirstTimePicker) {
            CoffeeTimePickerSheet(
                selectedTime: $firstCoffeeTime,
                onSave: {
                    HapticManager.shared.notification(type: .success)
                }
            )
        }
        .sheet(isPresented: $showingLastTimePicker) {
            CoffeeTimePickerSheet(
                selectedTime: $lastCoffeeTime,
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
        healthHabitsData["hasCoffee"] = hasCoffee
        if hasCoffee {
            healthHabitsData["numberOfCups"] = numberOfCups
            healthHabitsData["firstCoffeeTime"] = firstCoffeeTime.timeIntervalSince1970
            if numberOfCups > 1 {
                healthHabitsData["lastCoffeeTime"] = lastCoffeeTime.timeIntervalSince1970
            } else {
                healthHabitsData["lastCoffeeTime"] = firstCoffeeTime.timeIntervalSince1970
            }
        } else {
            healthHabitsData["numberOfCups"] = 0
            healthHabitsData["firstCoffeeTime"] = nil
            healthHabitsData["lastCoffeeTime"] = nil
        }
        UserDefaults.standard.set(healthHabitsData, forKey: "onboardingHealthHabits.v2")
        AppLogger.info("[ONBOARDING] Saved coffee habits: hasCoffee=\(hasCoffee), cups=\(numberOfCups)", category: .general)
    }
    
    private func loadExistingData() {
        if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") {
            hasCoffee = healthHabitsData["hasCoffee"] as? Bool ?? true
            numberOfCups = healthHabitsData["numberOfCups"] as? Int ?? 2
            if let firstTimestamp = healthHabitsData["firstCoffeeTime"] as? TimeInterval {
                firstCoffeeTime = Date(timeIntervalSince1970: firstTimestamp)
            }
            if let lastTimestamp = healthHabitsData["lastCoffeeTime"] as? TimeInterval {
                lastCoffeeTime = Date(timeIntervalSince1970: lastTimestamp)
            }
        } else if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v1") {
            // Backward compatibility
            hasCoffee = healthHabitsData["hasCoffee"] as? Bool ?? true
            let hasAfternoonCoffee = healthHabitsData["hasAfternoonCoffee"] as? Bool ?? false
            numberOfCups = hasCoffee ? (hasAfternoonCoffee ? 2 : 1) : 0
            if hasCoffee, let firstTimestamp = healthHabitsData["firstCoffeeTime"] as? TimeInterval {
                firstCoffeeTime = Date(timeIntervalSince1970: firstTimestamp)
                if hasAfternoonCoffee {
                    let calendar = Calendar.current
                    lastCoffeeTime = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: Date()) ?? firstCoffeeTime
                } else {
                    lastCoffeeTime = firstCoffeeTime
                }
            }
        }
    }
}

