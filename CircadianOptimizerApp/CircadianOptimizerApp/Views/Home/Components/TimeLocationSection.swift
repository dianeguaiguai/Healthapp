import Foundation
import SwiftUI

struct TimeLocationSection: View {
    let currentTime: Date
    @ObservedObject var locationManager: LocationManager

    var body: some View {
        CardView {
                VStack(spacing: 16) {
                // Time and Date
                VStack(spacing: 8) {
                    Text(currentTime, style: .time)
                        .font(.system(size: 32, weight: .bold, design: .monospaced))
                        .foregroundColor(.primary)
                    
                    Text(currentTime, style: .date)
                        .font(.title3)
                        .foregroundColor(.secondary)
                    
                    // Timezone information
                    if let timeZone = TimeZone.current.abbreviation() {
                        Text(timeZone)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.secondary.opacity(0.1))
                            .cornerRadius(8)
                    }
                }
                
                // Location and Sunrise/Sunset
                if let sunrise = locationManager.sunrise, let sunset = locationManager.sunset {
                    VStack(spacing: 12) {
                    HStack {
                            Image(systemName: "location.fill")
                                .foregroundColor(.secondary)
                            Text(locationManager.locationString)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Label("Sunrise", systemImage: "sunrise.fill")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                                Text(sunrise, style: .time)
                                    .font(.title3)
                                    .fontWeight(.semibold)
                            }
                            
                            Spacer()
                            
                            VStack(alignment: .trailing, spacing: 4) {
                                Label("Sunset", systemImage: "sunset.fill")
                                    .font(.caption)
                                    .foregroundColor(.purple)
                                Text(sunset, style: .time)
                                    .font(.title3)
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}
