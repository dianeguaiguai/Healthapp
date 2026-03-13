import Foundation
import SwiftUI

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var prefs = UserPreferencesManager.shared
    @State private var name: String
    @State private var ageText: String
    @State private var wakeTime: Date
    @State private var sleepTime: Date
    @State private var workStartTime: Date
    @State private var workEndTime: Date
    @ObservedObject private var healthKitManager = HealthKitManager.shared

    init() {
        let preferences = UserPreferencesManager.shared
        _name = State(initialValue: preferences.userName)
        if let age = preferences.userAge {
            _ageText = State(initialValue: String(age))
        } else {
            _ageText = State(initialValue: "")
        }
        _wakeTime = State(initialValue: preferences.wakeTime)
        _sleepTime = State(initialValue: preferences.sleepTime)
        _workStartTime = State(initialValue: preferences.workStartTime)
        _workEndTime = State(initialValue: preferences.workEndTime)
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Name Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Name")
                            .font(.headline)

                        TextField("Enter your name", text: $name)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                    }
                    .padding(.horizontal, 24)

                    // Age Section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Age")
                            .font(.headline)
                        
                        HStack {
                            TextField("Enter your age", text: $ageText)
                                .keyboardType(.numberPad)
                                .textFieldStyle(RoundedBorderTextFieldStyle())
                                .onChange(of: ageText) { newValue in
                                    // Filter to only allow numbers
                                    let filtered = newValue.filter { $0.isNumber }
                                    if filtered != newValue {
                                        ageText = filtered
                                    }
                                }
                            
                            if !ageText.isEmpty, let age = Int(ageText), prefs.isValidAge(age) {
                                Text("years")
                                    .foregroundColor(.secondary)
                            }
                        }
                        
                        if !ageText.isEmpty {
                            if let age = Int(ageText), prefs.isValidAge(age) {
                                HStack {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                        .font(.caption)
                                    Text("Used for heart rate zone calculation")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            } else {
                                HStack {
                                    Image(systemName: "exclamationmark.circle.fill")
                                        .foregroundColor(.orange)
                                        .font(.caption)
                                    Text("Please enter a valid age (13-120)")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                }
                            }
                        } else {
                            Text("Age is used to calculate your target heart rate zones for exercise intensity tracking")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 24)

                    // Sleep Schedule Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Sleep Schedule")
                            .font(.headline)

                        // HealthKit Override Indicator
                        if healthKitManager.hasTodaysWakeTime {
                            HStack(spacing: 8) {
                                Image(systemName: "info.circle.fill")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("HealthKit Active")
                                        .font(.caption).bold()
                                        .foregroundColor(.blue)
                                    Text("Detected wake: \(DateFormatterCache.shortTime.string(from: healthKitManager.todayWakeTime!)). Manual setting used as fallback.")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(8)
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
                        }

                        HStack {
                            Label(
                                healthKitManager.hasTodaysWakeTime ? "Wake Time (Fallback)" : "Wake Time",
                                systemImage: "sun.max.fill"
                            )
                            .foregroundColor(.orange)
                            Spacer()
                            DatePicker("", selection: $wakeTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }

                        HStack {
                            Label(
                                healthKitManager.hasTodaysWakeTime ? "Sleep Time (Fallback)" : "Sleep Time",
                                systemImage: "moon.fill"
                            )
                            .foregroundColor(.blue)
                            Spacer()
                            DatePicker("", selection: $sleepTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }
                    .padding(.horizontal, 24)
                    
                    // Work Hours Section
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Work Hours")
                            .font(.headline)
                        
                        Text("Used to measure how aligned your work hours are with your body clock's peak")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        HStack {
                            Label("Work Start", systemImage: "briefcase.fill")
                                .foregroundColor(.purple)
                            Spacer()
                            DatePicker("", selection: $workStartTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                        
                        HStack {
                            Label("Work End", systemImage: "briefcase.fill")
                                .foregroundColor(.purple)
                            Spacer()
                            DatePicker("", selection: $workEndTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }
                    .padding(.horizontal, 24)
                }
                .padding(.vertical, 24)
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Save") {
                        saveProfile()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
    
    private func saveProfile() {
        prefs.userName = name
        
        // Save age if valid
        if let age = Int(ageText), prefs.isValidAge(age) {
            prefs.userAge = age
        } else if ageText.isEmpty {
            // Allow clearing age
            prefs.userAge = nil
        }
        // If invalid age, don't save (user will see error message)
        
        prefs.wakeTime = wakeTime
        prefs.sleepTime = sleepTime
        prefs.workStartTime = workStartTime
        prefs.workEndTime = workEndTime

        // Goals feature removed - no goal management needed

        HapticManager.shared.notification(type: .success)
    }
}

