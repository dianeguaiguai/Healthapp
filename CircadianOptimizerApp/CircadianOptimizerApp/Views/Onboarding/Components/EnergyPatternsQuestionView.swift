import Foundation
import SwiftUI

// MARK: - Energy Patterns Question View
struct EnergyPatternsQuestionView: View {
    @Binding var profile: EnergyPatterns
    
    var body: some View {
        VStack(spacing: 20) {
            // Morning Energy
            VStack(alignment: .leading, spacing: 8) {
                Text("Morning Energy Level (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.morningEnergy = rating
                        }) {
                            Image(systemName: rating <= profile.morningEnergy ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.morningEnergy ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Afternoon Energy
            VStack(alignment: .leading, spacing: 8) {
                Text("Afternoon Energy Level (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.afternoonEnergy = rating
                        }) {
                            Image(systemName: rating <= profile.afternoonEnergy ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.afternoonEnergy ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Evening Energy
            VStack(alignment: .leading, spacing: 8) {
                Text("Evening Energy Level (1-5)")
                    .font(.headline)
                HStack {
                    ForEach(1...5, id: \.self) { rating in
                        Button(action: {
                            profile.eveningEnergy = rating
                        }) {
                            Image(systemName: rating <= profile.eveningEnergy ? "star.fill" : "star")
                                .foregroundColor(rating <= profile.eveningEnergy ? .yellow : .gray)
                                .font(.title2)
                        }
                    }
                }
            }
            
            // Peak Energy Time
            VStack(alignment: .leading, spacing: 8) {
                Text("Peak Energy Time")
                    .font(.headline)
                Picker("Peak Energy", selection: $profile.peakEnergyTime) {
                    Text("Morning").tag("morning")
                    Text("Afternoon").tag("afternoon")
                    Text("Evening").tag("evening")
                }
                .pickerStyle(SegmentedPickerStyle())
            }
        }
    }
}
