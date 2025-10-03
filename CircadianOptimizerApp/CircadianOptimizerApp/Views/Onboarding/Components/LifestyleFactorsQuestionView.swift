import Foundation
import SwiftUI

// MARK: - Lifestyle Factors Question View
struct LifestyleFactorsQuestionView: View {
    @Binding var profile: LifestyleFactors
    
    var body: some View {
        VStack(spacing: 20) {
            // Caffeine Intake
            VStack(alignment: .leading, spacing: 8) {
                Text("Caffeine Intake (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.caffeineIntake = rating
                        }) {
                            Image(systemName: rating <= profile.caffeineIntake ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.caffeineIntake ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Exercise Frequency
            VStack(alignment: .leading, spacing: 8) {
                Text("Exercise Frequency (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.exerciseFrequency = rating
                        }) {
                            Image(systemName: rating <= profile.exerciseFrequency ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.exerciseFrequency ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Work From Home
            Toggle("Work From Home", isOn: $profile.workFromHome)
                .font(.headline)
        }
    }
}
