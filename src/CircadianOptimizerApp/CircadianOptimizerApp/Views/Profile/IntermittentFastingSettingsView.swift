import Foundation
import SwiftUI

struct IntermittentFastingSettingsView: View {
    @ObservedObject private var fastingManager = IntermittentFastingManager.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedProtocol: FastingProtocol?
    @State private var customFastingHours: Int = 16
    @State private var customEatingHours: Int = 8
    @State private var eatingWindowStartHour: Int = 12
    @State private var eatingWindowStartMinute: Int = 0
    @State private var showingTimePicker = false
    @State private var showingDisableConfirmation = false
    
    private let calendar = Calendar.current
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Intermittent Fasting")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Optimize your eating schedule for energy and productivity")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    
                    // Current Status Card
                    if fastingManager.isActive {
                        currentStatusCard
                            .padding(.horizontal, 24)
                    }
                    
                    // Eating Window Timing (always visible, so users can set time before choosing protocol)
                    eatingWindowTimingSection
                        .padding(.horizontal, 24)
                    
                    // Protocol Selection
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Choose a Protocol")
                            .font(.headline)
                            .padding(.horizontal, 24)
                        
                        VStack(spacing: 12) {
                            ForEach(FastingProtocol.allCases.filter { $0 != .custom }, id: \.self) { fastingProtocol in
                                ProtocolOptionCard(
                                    fastingProtocol: fastingProtocol,
                                    isSelected: fastingManager.activeProtocol == fastingProtocol,
                                    action: {
                                        HapticManager.shared.impact(style: .medium)
                                        selectedProtocol = fastingProtocol
                                        configureProtocol(fastingProtocol)
                                    }
                                )
                                .padding(.horizontal, 24)
                            }
                            
                            // Custom Protocol Option
                            CustomProtocolOptionCard(
                                isSelected: fastingManager.activeProtocol == .custom,
                                customFastingHours: $customFastingHours,
                                customEatingHours: $customEatingHours,
                                action: {
                                    HapticManager.shared.impact(style: .medium)
                                    configureCustomProtocol()
                                }
                            )
                            .padding(.horizontal, 24)
                        }
                    }
                    
                    // Disable Button
                    if fastingManager.isActive {
                        disableButton
                            .padding(.horizontal, 24)
                            .padding(.top, 8)
                    }
                    
                    // Info Section
                    infoSection
                        .padding(.horizontal, 24)
                }
                .padding(.bottom, 100)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingTimePicker) {
            EatingWindowTimePickerSheet(
                selectedHour: $eatingWindowStartHour,
                selectedMinute: $eatingWindowStartMinute,
                onSave: {
                    saveEatingWindowTime()
                }
            )
        }
        .confirmationDialog(
            "Disable Intermittent Fasting?",
            isPresented: $showingDisableConfirmation,
            titleVisibility: .visible
        ) {
            Button("Disable", role: .destructive) {
                fastingManager.disableProtocol()
                HapticManager.shared.notification(type: .success)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your fasting schedule will be removed. You can re-enable it anytime.")
        }
        .onAppear {
            loadCurrentSettings()
        }
    }
    
    // MARK: - Current Status Card
    private var currentStatusCard: some View {
        GlassContainer(depth: .deep, cornerRadius: 16) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Active Protocol")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        if let fastingProtocol = fastingManager.activeProtocol {
                            Text(fastingProtocol.rawValue)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Spacer()
                }
                
                Divider()
                
                if let start = fastingManager.eatingWindowStart, let end = fastingManager.eatingWindowEnd {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Eating Window")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(start, style: .time) - \(end, style: .time)")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.orange)
                        }
                        
                        HStack {
                            Text("Fasting Duration")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Spacer()
                            if let fastingProtocol = fastingManager.activeProtocol {
                                Text("\(fastingProtocol == .custom ? fastingManager.customFastingHours : fastingProtocol.fastingHours) hours")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
    
    // MARK: - Protocol Option Cards
    private struct ProtocolOptionCard: View {
        let fastingProtocol: FastingProtocol
        let isSelected: Bool
        let action: () -> Void
        
        var body: some View {
            Button(action: action) {
                HStack(spacing: 16) {
                    // Selection indicator
                    ZStack {
                        Circle()
                            .stroke(isSelected ? Color.primaryRed : Color.gray.opacity(0.3), lineWidth: 2)
                            .frame(width: 24, height: 24)
                        
                        if isSelected {
                            Circle()
                                .fill(Color.primaryRed)
                                .frame(width: 16, height: 16)
                        }
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(fastingProtocol.rawValue)
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text(protocolDescription)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                    
                    Spacer()
                    
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.primaryRed)
                            .font(.title3)
                    }
                }
                .padding(16)
                .background(isSelected ? Color.primaryRed.opacity(0.1) : Color(.systemGray6))
                .cornerRadius(12)
            }
            .buttonStyle(PlainButtonStyle())
        }
        
        private var protocolDescription: String {
            switch fastingProtocol {
            case .sixteenEight:
                return "Fast for 16 hours, eat within 8 hours. Most popular for beginners."
            case .eighteenSix:
                return "Fast for 18 hours, eat within 6 hours. Moderate challenge."
            case .twentyFour:
                return "Fast for 20 hours, eat within 4 hours. Advanced protocol."
            case .omad:
                return "One Meal A Day. Fast for 23 hours, eat within 1 hour."
            case .fiveTwo:
                return "Eat normally for 5 days, fast for 2 days (special handling)."
            case .custom:
                return "Custom fasting schedule"
            }
        }
    }
    
    private struct CustomProtocolOptionCard: View {
        let isSelected: Bool
        @Binding var customFastingHours: Int
        @Binding var customEatingHours: Int
        let action: () -> Void
        
        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                Button(action: action) {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .stroke(isSelected ? Color.primaryRed : Color.gray.opacity(0.3), lineWidth: 2)
                                .frame(width: 24, height: 24)
                            
                            if isSelected {
                                Circle()
                                    .fill(Color.primaryRed)
                                    .frame(width: 16, height: 16)
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Custom")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            Text("Create your own fasting schedule")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.primaryRed)
                                .font(.title3)
                        }
                    }
                    .padding(16)
                    .background(isSelected ? Color.primaryRed.opacity(0.1) : Color(.systemGray6))
                    .cornerRadius(12)
                }
                .buttonStyle(PlainButtonStyle())
                
                if isSelected {
                    VStack(spacing: 12) {
                        // Fasting Hours
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Fasting Hours")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            Stepper(value: $customFastingHours, in: 12...23, step: 1) {
                                Text("\(customFastingHours) hours")
                                    .font(.headline)
                            }
                        }
                        
                        // Eating Hours
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Eating Window Hours")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            Stepper(value: $customEatingHours, in: 1...12, step: 1) {
                                Text("\(customEatingHours) hours")
                                    .font(.headline)
                            }
                        }
                        
                        Button("Save Custom Protocol") {
                            action()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(.primaryRed)
                    }
                    .padding(16)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                }
            }
        }
    }
    
    // MARK: - Eating Window Timing Section
    private var eatingWindowTimingSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Eating Window Timing")
                .font(.headline)
            
            GlassContainer(depth: .subtle, cornerRadius: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Start Time")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            // Show current time if set, otherwise show default or preview
                            if let start = fastingManager.eatingWindowStart {
                                Text(start, style: .time)
                                    .font(.title3)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.orange)
                            } else {
                                // Show preview time based on current selection
                                let previewDate = calendar.date(bySettingHour: eatingWindowStartHour, minute: eatingWindowStartMinute, second: 0, of: Date()) ?? Date()
                                Text(previewDate, style: .time)
                                    .font(.title3)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.orange.opacity(0.7))
                            }
                        }
                        
                        Spacer()
                        
                        Button(action: {
                            showingTimePicker = true
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack {
                                Image(systemName: "clock.fill")
                                Text(fastingManager.isActive ? "Change" : "Set Time")
                            }
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.orange)
                            .cornerRadius(10)
                        }
                    }
                    
                    Text("Your eating window will start at this time each day. Adjust based on your schedule and energy patterns.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(20)
            }
        }
    }
    
    // MARK: - Disable Button
    private var disableButton: some View {
        Button(action: {
            showingDisableConfirmation = true
            HapticManager.shared.impact(style: .medium)
        }) {
            HStack {
                Image(systemName: "xmark.circle.fill")
                Text("Disable Intermittent Fasting")
            }
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.red)
            .cornerRadius(12)
        }
    }
    
    // MARK: - Info Section
    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(.blue)
                Text("About Intermittent Fasting")
                    .font(.headline)
            }
            
            Text("Intermittent fasting can help optimize your energy levels by aligning eating windows with your natural circadian rhythms. The app will track your fasting periods and help you schedule focus blocks during optimal energy windows.")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(20)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(12)
    }
    
    // MARK: - Helper Functions
    private func loadCurrentSettings() {
        if let fastingProtocol = fastingManager.activeProtocol {
            selectedProtocol = fastingProtocol
            if fastingProtocol == .custom {
                customFastingHours = fastingManager.customFastingHours
                customEatingHours = fastingManager.customEatingHours
            }
        }
        
        if let start = fastingManager.eatingWindowStart {
            eatingWindowStartHour = calendar.component(.hour, from: start)
            eatingWindowStartMinute = calendar.component(.minute, from: start)
        }
    }
    
    private func configureProtocol(_ fastingProtocol: FastingProtocol) {
        // Use the time set in UI, or existing time, or default to 12:00
        let calendar = Calendar.current
        let startTime: Date
        
        if let existingStart = fastingManager.eatingWindowStart {
            // Use existing time
            startTime = existingStart
        } else {
            // Use the time set in the UI (from eatingWindowStartHour/Minute), or default to 12:00
            startTime = calendar.date(bySettingHour: eatingWindowStartHour, minute: eatingWindowStartMinute, second: 0, of: Date()) ?? 
                       calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        }

        // Persist as general preferred meal start so non-IF days respect this anchor
        UserPreferencesManager.shared.preferredMealStartTime = startTime

        fastingManager.setProtocol(fastingProtocol, eatingWindowStart: startTime)
        HapticManager.shared.notification(type: .success)
    }
    
    private func configureCustomProtocol() {
        fastingManager.customFastingHours = customFastingHours
        fastingManager.customEatingHours = customEatingHours
        
        // Use the time set in UI, or existing time, or default to 12:00
        let calendar = Calendar.current
        let startTime: Date
        
        if let existingStart = fastingManager.eatingWindowStart {
            // Use existing time
            startTime = existingStart
        } else {
            // Use the time set in the UI (from eatingWindowStartHour/Minute), or default to 12:00
            startTime = calendar.date(bySettingHour: eatingWindowStartHour, minute: eatingWindowStartMinute, second: 0, of: Date()) ?? 
                       calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        }

        // Persist as general preferred meal start so non-IF days respect this anchor
        UserPreferencesManager.shared.preferredMealStartTime = startTime

        fastingManager.setProtocol(.custom, eatingWindowStart: startTime)
        HapticManager.shared.notification(type: .success)
    }
    
    private func saveEatingWindowTime() {
        let calendar = Calendar.current
        let newStart = calendar.date(bySettingHour: eatingWindowStartHour, minute: eatingWindowStartMinute, second: 0, of: Date()) ?? Date()

        // Persist as general preferred meal start for non-IF fallback
        UserPreferencesManager.shared.preferredMealStartTime = newStart
        
        // If protocol is already active, update it with new time
        if let fastingProtocol = fastingManager.activeProtocol {
            fastingManager.setProtocol(fastingProtocol, eatingWindowStart: newStart)
            HapticManager.shared.notification(type: .success)
        } else {
            // Just save the time for when they select a protocol later
            // The time will be used when they choose a protocol
            // We'll store it temporarily and it will be used when protocol is selected
            HapticManager.shared.notification(type: .success)
        }
    }
}

// MARK: - Eating Window Time Picker Sheet
struct EatingWindowTimePickerSheet: View {
    @Binding var selectedHour: Int
    @Binding var selectedMinute: Int
    let onSave: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                // Time picker
                DatePicker(
                    "Start Time",
                    selection: Binding(
                        get: {
                            let calendar = Calendar.current
                            var components = calendar.dateComponents([.year, .month, .day], from: Date())
                            components.hour = selectedHour
                            components.minute = selectedMinute
                            return calendar.date(from: components) ?? Date()
                        },
                        set: { date in
                            let calendar = Calendar.current
                            selectedHour = calendar.component(.hour, from: date)
                            selectedMinute = calendar.component(.minute, from: date)
                        }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                .padding()
                
                Spacer()
                
                Button(action: {
                    onSave()
                    dismiss()
                }) {
                    Text("Save")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.primaryRed)
                        .cornerRadius(12)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .navigationTitle("Eating Window Start")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

