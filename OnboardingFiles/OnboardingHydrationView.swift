import Foundation
import SwiftUI

struct OnboardingHydrationView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    @State private var hasGoodHydrationHabits: Bool = true
    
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
                                    .fill(Color.cyan.opacity(0.2))
                                    .frame(width: 60, height: 60)
                                
                                Image(systemName: "drop.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.cyan)
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Hydration")
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundColor(.primary)
                                
                                Text("Cellular Efficiency")
                                    .font(.title3)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    
                    // Question
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Do you have good drinking habits?")
                            .font(.headline)
                        
                        Text("Regular hydration throughout the day keeps your energy flowing smoothly")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        GlassContainer(depth: .subtle, cornerRadius: 16) {
                            VStack(spacing: 12) {
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    hasGoodHydrationHabits = true
                                }) {
                                    HStack {
                                        Image(systemName: hasGoodHydrationHabits ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(hasGoodHydrationHabits ? .cyan : .gray)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("Yes, I drink water regularly")
                                                .fontWeight(hasGoodHydrationHabits ? .semibold : .regular)
                                            Text("Throughout the day")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .padding(.horizontal, 16)
                                    .background(hasGoodHydrationHabits ? Color.cyan.opacity(0.1) : Color.clear)
                                    .cornerRadius(12)
                                }
                                .buttonStyle(PlainButtonStyle())
                                
                                Button(action: {
                                    HapticManager.shared.impact(style: .light)
                                    hasGoodHydrationHabits = false
                                }) {
                                    HStack {
                                        Image(systemName: !hasGoodHydrationHabits ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(!hasGoodHydrationHabits ? .cyan : .gray)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text("No, I struggle with hydration")
                                                .fontWeight(!hasGoodHydrationHabits ? .semibold : .regular)
                                            Text("I often forget to drink water")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                    }
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .padding(.horizontal, 16)
                                    .background(!hasGoodHydrationHabits ? Color.cyan.opacity(0.1) : Color.clear)
                                    .cornerRadius(12)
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
        .onAppear {
            loadExistingData()
        }
    }
    
    private func saveData() {
        var healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") ?? [:]
        healthHabitsData["hasGoodHydrationHabits"] = hasGoodHydrationHabits
        UserDefaults.standard.set(healthHabitsData, forKey: "onboardingHealthHabits.v2")
        AppLogger.info("[ONBOARDING] Saved hydration habits: hasGoodHydrationHabits=\(hasGoodHydrationHabits)", category: .general)
    }
    
    private func loadExistingData() {
        if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2") {
            hasGoodHydrationHabits = healthHabitsData["hasGoodHydrationHabits"] as? Bool ?? true
        } else if let healthHabitsData = UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v1") {
            // Backward compatibility
            let hydrationRegular = healthHabitsData["hydrationRegular"] as? Bool ?? true
            hasGoodHydrationHabits = hydrationRegular
        }
    }
}

