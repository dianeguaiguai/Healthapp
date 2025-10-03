import Foundation
import SwiftUI

// MARK: - Sleep Schedule Question View
struct SleepScheduleQuestionView: View {
    @Binding var profile: SleepSchedule
    
    var body: some View {
        VStack(spacing: 20) {
            // Bedtime
            VStack(alignment: .leading, spacing: 8) {
                Text("Typical Bedtime")
                    .font(.headline)
                DatePicker("", selection: $profile.typicalBedtime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Wake Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Typical Wake Time")
                    .font(.headline)
                DatePicker("", selection: $profile.typicalWakeTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(WheelDatePickerStyle())
            }
            
            // Sleep Quality
            VStack(alignment: .leading, spacing: 8) {
                Text("Sleep Quality (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.sleepQuality = rating
                        }) {
                            Image(systemName: rating <= profile.sleepQuality ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.sleepQuality ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Consistency
            Toggle("Consistent Sleep Schedule", isOn: $profile.isConsistent)
                .font(.headline)
        }
    }
}
