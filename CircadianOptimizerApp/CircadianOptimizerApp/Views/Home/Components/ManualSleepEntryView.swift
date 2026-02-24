import SwiftUI

// MARK: - Manual Sleep Entry View
/// Sheet view for manually entering last night's sleep data when HealthKit data is unavailable

struct ManualSleepEntryView: View {
    @ObservedObject var healthKitManager: HealthKitManager
    @ObservedObject private var sleepManager = ManualSleepManager.shared
    
    @Environment(\.dismiss) private var dismiss
    
    @State private var bedtime: Date
    @State private var wakeTime: Date
    @State private var sleepDate: Date // The date the sleep started (yesterday)
    @State private var isSaving = false
    
    // Initialize with last night's date and reasonable defaults
    init(healthKitManager: HealthKitManager) {
        self.healthKitManager = healthKitManager
        
        let calendar = Calendar.current
        let now = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        
        // Set default bedtime to yesterday evening (11 PM)
        let defaultBedtime = calendar.date(bySettingHour: 23, minute: 0, second: 0, of: yesterday) ?? yesterday
        
        // Set default wake time to today morning (7 AM)
        let defaultWakeTime = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: now) ?? now
        
        _sleepDate = State(initialValue: yesterday)
        _bedtime = State(initialValue: defaultBedtime)
        _wakeTime = State(initialValue: defaultWakeTime)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.blue)
                        
                        Text("Enter Last Night's Sleep")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("No HealthKit data found. Enter your sleep manually to improve energy calculations.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding(.top, 20)
                    
                    // Sleep Date
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "calendar")
                                .foregroundColor(.blue)
                            Text("Sleep Date")
                                .font(.headline)
                            Spacer()
                        }
                        
                        HStack {
                            DatePicker(
                                "Date",
                                selection: $sleepDate,
                                displayedComponents: .date
                            )
                            .datePickerStyle(.compact)
                            .labelsHidden()
                            
                            Spacer()
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    
                    // Bedtime
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "moon.fill")
                                .foregroundColor(.blue)
                            Text("Bedtime")
                                .font(.headline)
                            Spacer()
                        }
                        
                        DatePicker(
                            "Bedtime",
                            selection: $bedtime,
                            displayedComponents: .hourAndMinute
                        )
                        .datePickerStyle(.wheel)
                        .frame(height: 140)
                        .labelsHidden()
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    
                    // Wake Time
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "sun.max.fill")
                                .foregroundColor(.orange)
                            Text("Wake Time")
                                .font(.headline)
                            Spacer()
                        }
                        
                        DatePicker(
                            "Wake Time",
                            selection: $wakeTime,
                            displayedComponents: .hourAndMinute
                        )
                        .datePickerStyle(.wheel)
                        .frame(height: 140)
                        .labelsHidden()
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
                    
                    // Sleep Duration Display
                    HStack {
                        Image(systemName: "bed.double.fill")
                            .foregroundColor(.purple)
                        
                        Text("Sleep Duration: \(calculateSleepDuration())")
                            .font(.subheadline)
                            .fontWeight(.medium)
                        
                        Spacer()
                    }
                    .padding()
                    .background(Color.purple.opacity(0.1))
                    .cornerRadius(12)
                    
                    // Info
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.blue)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Why enter this?")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            
                            Text("Accurate sleep data helps calculate your energy levels throughout the day. This entry will be used until HealthKit data becomes available.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(12)
                }
                .padding()
            }
            .navigationTitle("Manual Sleep Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: saveSleepEntry) {
                        if isSaving {
                            ProgressView()
                        } else {
                            Text("Save")
                                .fontWeight(.semibold)
                        }
                    }
                    .disabled(isSaving)
                }
            }
        }
    }
    
    // MARK: - Helper Functions
    
    private func calculateSleepDuration() -> String {
        let calendar = Calendar.current

        // Extract time components
        let bedtimeComponents = calendar.dateComponents([.hour, .minute], from: bedtime)
        let wakeTimeComponents = calendar.dateComponents([.hour, .minute], from: wakeTime)

        guard let bedtimeHour = bedtimeComponents.hour,
              let bedtimeMinute = bedtimeComponents.minute,
              let wakeHour = wakeTimeComponents.hour,
              let wakeMinute = wakeTimeComponents.minute else {
            return "0h 0m"
        }

        // Create dates on the sleep date for accurate calculation
        let bedtimeOnDate = calendar.date(bySettingHour: bedtimeHour, minute: bedtimeMinute, second: 0, of: sleepDate) ?? sleepDate
        let sameDayWakeTime = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: sleepDate) ?? sleepDate
        let nextDayWakeTime = calendar.date(byAdding: .day, value: 1, to: sameDayWakeTime) ?? sameDayWakeTime

        // Smart wake time calculation: same logic as save function
        let wakeTimeOnCorrectDay: Date
        if sameDayWakeTime.timeIntervalSince(bedtimeOnDate) > 0 {
            // Wake time is after bedtime on same day (for late bedtimes like 2:00 AM)
            wakeTimeOnCorrectDay = sameDayWakeTime
        } else {
            // Wake time is before bedtime - must be next day (normal: sleep 23:00 → wake 07:00)
            wakeTimeOnCorrectDay = nextDayWakeTime
        }

        let duration = wakeTimeOnCorrectDay.timeIntervalSince(bedtimeOnDate)
        let hours = Int(duration / 3600)
        let minutes = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)

        return String(format: "%dh %dm", hours, minutes)
    }
    
    private func saveSleepEntry() {
        isSaving = true
        HapticManager.shared.impact(style: .medium)

        // Combine sleep date with bedtime/wake time
        let calendar = Calendar.current
        let bedtimeComponents = calendar.dateComponents([.hour, .minute], from: bedtime)
        let wakeTimeComponents = calendar.dateComponents([.hour, .minute], from: wakeTime)

        guard let bedtimeHour = bedtimeComponents.hour,
              let bedtimeMinute = bedtimeComponents.minute,
              let wakeHour = wakeTimeComponents.hour,
              let wakeMinute = wakeTimeComponents.minute else {
            isSaving = false
            return
        }

        // Create bedtime on the sleep date
        let finalBedtime = calendar.date(bySettingHour: bedtimeHour, minute: bedtimeMinute, second: 0, of: sleepDate) ?? sleepDate

        // Smart wake time calculation: determine if wake time should be same day or next day
        let sameDayWakeTime = calendar.date(bySettingHour: wakeHour, minute: wakeMinute, second: 0, of: sleepDate) ?? sleepDate
        let nextDayWakeTime = calendar.date(byAdding: .day, value: 1, to: sameDayWakeTime) ?? sameDayWakeTime

        // ✅ FIX: Better logic for determining wake time date
        // The key insight: When user selects a date and enters times, we need to correctly determine
        // whether the wake time is on the selected date or the next day.
        // 
        // Case 1: Early morning sleep (5:00 AM - 7:00 AM on Dec 13)
        //   - Bedtime: Dec 13, 5:00 AM
        //   - Wake: Dec 13, 7:00 AM (same day)
        //   - Entry date: Dec 13 (wake-up day)
        //
        // Case 2: Evening to morning sleep (5:00 PM Dec 13 - 7:00 AM Dec 14)
        //   - Bedtime: Dec 13, 5:00 PM
        //   - Wake: Dec 14, 7:00 AM (next day)
        //   - Entry date: Dec 14 (wake-up day)
        //
        // Case 3: Late night sleep (11:00 PM Dec 13 - 7:00 AM Dec 14)
        //   - Bedtime: Dec 13, 11:00 PM
        //   - Wake: Dec 14, 7:00 AM (next day)
        //   - Entry date: Dec 14 (wake-up day)
        let finalWakeTime: Date
        let bedtimeHour24 = calendar.component(.hour, from: finalBedtime)
        let wakeHour24 = calendar.component(.hour, from: sameDayWakeTime)

        // Determine if this is early morning sleep (bedtime before 6 AM on selected date)
        let isEarlyMorningSleep = bedtimeHour24 < 6
        
        // Determine if this is evening sleep (bedtime at or after 5 PM on selected date)
        // Lowered threshold from 18 (6 PM) to 17 (5 PM) to catch common evening bedtimes
        let isEveningSleep = bedtimeHour24 >= 17
        
        if isEarlyMorningSleep && sameDayWakeTime.timeIntervalSince(finalBedtime) > 0 {
            // Case 1: Early morning same-day sleep (e.g., 5:00 AM - 7:00 AM on Dec 13)
            // Bedtime before 6 AM, wake after bedtime on same date → wake is same day
            finalWakeTime = sameDayWakeTime
        } else if isEveningSleep && wakeHour24 < 14 {
            // Case 2: Evening sleep (bedtime after 6 PM, wake before 2 PM) → wake is next day
            // This handles: Dec 13 5:00 PM → Dec 14 7:00 AM
            finalWakeTime = nextDayWakeTime
        } else if sameDayWakeTime.timeIntervalSince(finalBedtime) > 0 {
            // Wake time is after bedtime on same day → use same day
            finalWakeTime = sameDayWakeTime
        } else {
            // Wake time is before bedtime → must be next day (normal case: sleep 23:00 → wake 07:00)
            finalWakeTime = nextDayWakeTime
        }
        
        // IMPORTANT: Use the wake-up date (not bedtime date) for the entry date
        // This ensures sleep that starts Friday night and ends Saturday morning is grouped to Saturday
        // The weekly chart groups by wake-up day (standard sleep tracking convention)
        let entryDate = calendar.startOfDay(for: finalWakeTime)
        
        // ✅ FIX: Add comprehensive debug logging to verify date assignment
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .short
        dateFormatter.timeStyle = .short
        let sleepDateStr = dateFormatter.string(from: sleepDate)
        let bedtimeStr = dateFormatter.string(from: finalBedtime)
        let wakeTimeStr = dateFormatter.string(from: finalWakeTime)
        let entryDateStr = dateFormatter.string(from: entryDate)
        
        AppLogger.info("[MANUAL_SLEEP_DATE] ========== DATE ASSIGNMENT DEBUG ==========", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] User selected sleepDate: \(sleepDateStr)", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] Bedtime hour: \(bedtimeHour24), Wake hour: \(wakeHour24)", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] isEarlyMorningSleep: \(isEarlyMorningSleep), isEveningSleep: \(isEveningSleep)", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] Calculated bedtime: \(bedtimeStr)", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] Calculated wakeTime: \(wakeTimeStr)", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] Entry date (wake-up day): \(entryDateStr)", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] Time difference: \(String(format: "%.1f", sameDayWakeTime.timeIntervalSince(finalBedtime)/3600)) hours", category: .health)
        AppLogger.info("[MANUAL_SLEEP_DATE] ==========================================", category: .health)
        
        // Save the entry
        sleepManager.addSleepEntry(
            date: entryDate,
            bedtime: finalBedtime,
            wakeTime: finalWakeTime
        )
        
        // Immediately update HealthKit manager to use the new manual entry
        // This bypasses the async HealthKit query and updates UI instantly
        healthKitManager.updateSleepDataFromManualEntry()
        
        HapticManager.shared.notification(type: .success)
        
        // Small delay to show success feedback before dismissing
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            isSaving = false
            dismiss()
        }
    }
}

// MARK: - Preview
#Preview {
    ManualSleepEntryView(healthKitManager: HealthKitManager.shared)
}

