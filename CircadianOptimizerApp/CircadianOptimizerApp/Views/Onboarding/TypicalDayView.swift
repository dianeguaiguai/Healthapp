//
//  TypicalDayView.swift
//  CircadianOptimizerApp
//
//  Simple view for users to fill their typical weekday schedule
//

import SwiftUI

struct TypicalDayView: View {
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    
    let onNext: () -> Void
    let onBack: () -> Void
    
    @State private var hourlyActivities: [Int: OnboardingActivityType] = [:]
    
    // MARK: - Derived hours
    
    private var wakeHour: Int {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: userPreferences.wakeTime)
        let minute = cal.component(.minute, from: userPreferences.wakeTime)
        return minute >= 30 ? (hour + 1) % 24 : hour
    }
    
    private var bedHour: Int {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: userPreferences.sleepTime)
        let minute = cal.component(.minute, from: userPreferences.sleepTime)
        return minute >= 30 ? (hour + 1) % 24 : hour
    }
    
    private var workStartHour: Int {
        Calendar.current.component(.hour, from: userPreferences.workStartTime)
    }
    
    private var workEndHour: Int {
        Calendar.current.component(.hour, from: userPreferences.workEndTime)
    }
    
    private var wakingHours: [Int] {
        if wakeHour < bedHour {
            return Array(wakeHour..<bedHour)
        } else {
            return Array(wakeHour..<24) + Array(0..<bedHour)
        }
    }
    
    private var workHourSet: Set<Int> {
        if workStartHour <= workEndHour {
            return Set(workStartHour..<workEndHour)
        } else {
            return Set(workStartHour..<24).union(Set(0..<workEndHour))
        }
    }
    
    private var exerciseFrequency: Int {
        (UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2")?["weeklyExerciseFrequency"] as? Int) ?? 0
    }
    
    private var preferredWorkoutHour: Int {
        (UserDefaults.standard.dictionary(forKey: "onboardingHealthHabits.v2")?["preferredWorkoutHour"] as? Int) ?? 8
    }
    
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.purple.opacity(0.1), Color.blue.opacity(0.1)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 16) {
                        Text("📅")
                            .font(.system(size: 60))
                        
                        Text("Your Typical Weekday")
                            .font(.system(size: 36, weight: .bold))
                            .multilineTextAlignment(.center)
                        
                        Text("What do you usually do at these times?")
                            .font(.title3)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 32)
                    
                    // Summary chips
                    HStack(spacing: 12) {
                        summaryChip(icon: "sunrise.fill", text: "Wake \(formatHour(wakeHour))", color: .orange)
                        summaryChip(icon: "briefcase.fill", text: "\(formatHour(workStartHour))–\(formatHour(workEndHour))", color: .blue)
                        summaryChip(icon: "moon.zzz.fill", text: "Bed \(formatHour(bedHour))", color: .indigo)
                    }
                    .padding(.horizontal)
                    
                    // Hourly schedule with section labels
                    VStack(spacing: 8) {
                        ForEach(Array(wakingHours.enumerated()), id: \.element) { index, hour in
                            // Section labels
                            if hour == wakeHour {
                                sectionLabel("Morning Routine", icon: "sunrise.fill", color: .orange)
                            } else if hour == workStartHour && !workHourSet.contains(wakeHour) {
                                sectionLabel("Work Hours", icon: "briefcase.fill", color: .blue)
                            } else if hour == workEndHour && workHourSet.contains(workEndHour - 1 < 0 ? 23 : workEndHour - 1) {
                                sectionLabel("Evening", icon: "sunset.fill", color: .purple)
                            }
                            
                            OnboardingHourlyActivityRow(
                                hour: hour,
                                selection: Binding(
                                    get: { hourlyActivities[hour] ?? .recovery },
                                    set: { hourlyActivities[hour] = $0 }
                                ),
                                isWorkHour: workHourSet.contains(hour)
                            )
                        }
                    }
                    .padding(.horizontal)
                    
                    // Info box
                    HStack(spacing: 12) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundColor(.yellow)
                            .font(.title2)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Why we ask this")
                                .font(.headline)
                            
                            Text("We'll optimize your schedule based on your energy patterns — moving flexible tasks to when you're sharpest.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                    }
                    .padding()
                    .background(Color.yellow.opacity(0.1))
                    .cornerRadius(16)
                    .padding(.horizontal)
                    
                    // Navigation buttons
                    VStack(spacing: 16) {
                        Button(action: saveAndContinue) {
                            HStack {
                                Text("Continue")
                                    .font(.headline)
                                Image(systemName: "arrow.right")
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(
                                    colors: [Color.purple, Color.blue],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                        }
                        
                        Button(action: onBack) {
                            Text("Back")
                                .font(.headline)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 32)
                }
            }
        }
        .onAppear {
            initializeDefaultActivities()
        }
    }
    
    // MARK: - UI Components
    
    @ViewBuilder
    private func summaryChip(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundColor(color)
            Text(text)
                .font(.caption2)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
    
    @ViewBuilder
    private func sectionLabel(_ title: String, icon: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(color)
            Text(title)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(color)
            
            Rectangle()
                .fill(color.opacity(0.2))
                .frame(height: 1)
        }
        .padding(.top, 8)
        .padding(.bottom, 2)
    }
    
    // MARK: - Logic
    
    private func initializeDefaultActivities() {
        if let savedTypicalDay = UserDefaults.standard.userTypicalDay {
            hourlyActivities = savedTypicalDay.hourlyActivities
            
            // Fill any waking hours not in the saved data (e.g. schedule expanded after wake/bed change)
            for hour in wakingHours where hourlyActivities[hour] == nil {
                hourlyActivities[hour] = defaultActivityFor(hour: hour)
            }
            AppLogger.info("📅 [ONBOARDING] Pre-filled typical day from saved data: \(savedTypicalDay.hourlyActivities.count) hours", category: .energy)
            return
        }
        
        for hour in wakingHours {
            hourlyActivities[hour] = defaultActivityFor(hour: hour)
        }
    }
    
    private func defaultActivityFor(hour: Int) -> OnboardingActivityType {
        // Pre-fill exercise at preferred workout hour
        if exerciseFrequency > 0 && hour == preferredWorkoutHour {
            return .exercise
        }
        
        // Work hours: smart work defaults
        if workHourSet.contains(hour) {
            return defaultWorkActivity(hour: hour)
        }
        
        // Non-work hours: personal defaults
        return defaultPersonalActivity(hour: hour)
    }
    
    private func defaultWorkActivity(hour: Int) -> OnboardingActivityType {
        let hoursIntoWork = (hour - workStartHour + 24) % 24
        switch hoursIntoWork {
        case 0..<2:
            return .deepWork
        case 2..<4:
            return .meeting
        case 4..<6:
            return .creative
        case 6..<8:
            return .admin
        default:
            return .admin
        }
    }
    
    private func defaultPersonalActivity(hour: Int) -> OnboardingActivityType {
        let hoursToBed = (bedHour - hour + 24) % 24
        
        // Last 1-2 hours before bed → recovery
        if hoursToBed <= 2 {
            return .recovery
        }
        
        // First 1-2 hours after wake → recovery (morning routine)
        let hoursAfterWake = (hour - wakeHour + 24) % 24
        if hoursAfterWake <= 1 {
            return .recovery
        }
        
        return .recovery
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }
    
    private func saveAndContinue() {
        var completeSchedule = hourlyActivities
        for hour in wakingHours {
            if completeSchedule[hour] == nil {
                completeSchedule[hour] = defaultActivityFor(hour: hour)
            }
        }
        
        let fixedCount = completeSchedule.values.filter { $0.isFixed }.count
        let flexibleCount = completeSchedule.values.filter { !$0.isFixed }.count
        
        let typicalDay = UserTypicalDay(
            hourlyActivities: completeSchedule,
            workStartHour: workStartHour,
            workEndHour: workEndHour,
            wakeHour: wakeHour,
            bedHour: bedHour
        )
        
        UserDefaults.standard.userTypicalDay = typicalDay
        UserPreferencesManager.shared.triggerCloudSync()
        
        AppLogger.info("📅 [ONBOARDING] User typical day saved: \(completeSchedule.count) hours filled (\(flexibleCount) flexible, \(fixedCount) fixed) from wake \(wakeHour):00 to bed \(bedHour):00", category: .energy)
        
        onNext()
    }
}

// MARK: - Onboarding Hourly Activity Row

struct OnboardingHourlyActivityRow: View {
    let hour: Int
    @Binding var selection: OnboardingActivityType
    var isWorkHour: Bool = true
    
    private var timeIcon: String {
        switch hour {
        case 6..<12: return "sunrise.fill"
        case 12..<17: return "sun.max.fill"
        case 17..<20: return "sunset.fill"
        default: return "moon.fill"
        }
    }
    
    private var timeColor: Color {
        switch hour {
        case 6..<12: return .orange
        case 12..<17: return .yellow
        case 17..<20: return .orange
        default: return .indigo
        }
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Time display
            VStack(spacing: 2) {
                Image(systemName: timeIcon)
                    .foregroundColor(timeColor)
                    .font(.title3)
                
                Text(formatHour(hour))
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
            .frame(width: 60)
            
            // Activity picker with grouped menu
            Menu {
                // Work Activities Section
                Section("Work Activities") {
                    ForEach(OnboardingActivityType.flexibleTypes, id: \.self) { type in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                selection = type
                            }
                        }) {
                            HStack {
                                Image(systemName: type.icon)
                                Text(type.displayName)
                                
                                if selection == type {
                                    Spacer()
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
                
                // Fixed Time Section
                Section("Fixed Time (Cannot be moved)") {
                    ForEach(OnboardingActivityType.fixedTypes, id: \.self) { type in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                selection = type
                            }
                        }) {
                            HStack {
                                Image(systemName: type.icon)
                                Text(type.displayName)
                                Image(systemName: "lock.fill")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                
                                if selection == type {
                                    Spacer()
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            } label: {
                HStack {
                    Image(systemName: selection.icon)
                        .foregroundColor(selection.color)
                    
                    Text(selection.displayName)
                        .foregroundColor(.primary)
                    
                    if selection.isFixed {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)
                .background(rowBackground)
                .cornerRadius(12)
                .shadow(color: Color.black.opacity(0.05), radius: 4)
            }
        }
    }
    
    private var rowBackground: Color {
        if selection.isFixed {
            return Color.gray.opacity(0.1)
        }
        return isWorkHour ? Color.white : Color.purple.opacity(0.04)
    }
}

// MARK: - Preview

struct TypicalDayView_Previews: PreviewProvider {
    static var previews: some View {
        TypicalDayView(
            onNext: {},
            onBack: {}
        )
    }
}
