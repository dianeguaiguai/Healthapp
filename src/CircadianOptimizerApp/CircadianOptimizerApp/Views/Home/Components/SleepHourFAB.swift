import SwiftUI

// MARK: - Sleep Hour FAB
/// Game-style status indicator showing last night's sleep quality
struct SleepHourFAB: View {
    @ObservedObject var healthKitManager: HealthKitManager
    let onTap: () -> Void
    
    private var sleepColor: Color {
        // Extract base quality (remove "(estimated)" or "(manual)" suffix if present)
        var quality = healthKitManager.sleepQuality
        quality = quality.replacingOccurrences(of: " (estimated)", with: "")
        quality = quality.replacingOccurrences(of: " (manual)", with: "")
        
        switch quality {
        case "Excellent":
            return .green
        case "Good":
            return Color(red: 0.2, green: 0.8, blue: 0.2) // Light green
        case "Fair":
            return .yellow
        case "Poor":
            return .orange
        case "Very Poor":
            return .red
        default:
            return .gray
        }
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                // Background circle with moon icon
                Circle()
                    .fill(sleepColor.opacity(0.15))
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: "moon.zzz.fill")
                            .font(.system(size: 12))
                            .foregroundColor(sleepColor)
                    )
                
                // Small label showing sleep quality
                Text(sleepQualityText)
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }
    
    private var sleepQualityText: String {
        var quality = healthKitManager.sleepQuality
        if quality == "Unknown" || quality == "Loading..." || quality.isEmpty {
            return "No data"
        }
        // Remove "(estimated)" or "(manual)" suffix from display text
        quality = quality.replacingOccurrences(of: " (estimated)", with: "")
        quality = quality.replacingOccurrences(of: " (manual)", with: "")
        return quality
    }
}

// MARK: - Preview
#Preview {
    SleepHourFAB(
        healthKitManager: HealthKitManager.shared,
        onTap: {}
    )
    .padding()
    .background(Color.gray.opacity(0.1))
}

