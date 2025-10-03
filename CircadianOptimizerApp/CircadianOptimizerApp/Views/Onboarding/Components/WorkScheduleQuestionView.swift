import Foundation
import SwiftUI

// MARK: - Work Schedule Question View
struct WorkScheduleQuestionView: View {
    @Binding var profile: WorkSchedule
    
    var body: some View {
        VStack(spacing: 20) {
            // Work Start Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Work Start Time")
                    .font(.headline)
                DatePicker("", selection: $profile.workStartTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Work End Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Work End Time")
                    .font(.headline)
                DatePicker("", selection: $profile.workEndTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Flexible Hours
            Toggle("Flexible Work Hours", isOn: $profile.hasFlexibleHours)
                .font(.headline)
        }
    }
}
