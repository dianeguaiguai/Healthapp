import SwiftUI

// MARK: - Sleep Hour FAB
/// Game-style status indicator showing last night's sleep quality
struct SleepHourFAB: View {
    @ObservedObject var healthKitManager: HealthKitManager
    let onTap: () -> Void
    
    /// Resolved quality string — reads from dailySleepData directly (same as Logbook)
    /// when the pre-computed string is stale/unknown, then falls back to the scalar.
    private var resolvedSleepQuality: String {
        let existing = healthKitManager.sleepQuality
        let isStale = existing.isEmpty || existing == "Unknown" || existing == "Loading..." || existing == "No data"
        if isStale, let record = healthKitManager.dailySleepData.first(where: { Calendar.current.isDateInToday($0.date) }), record.duration > 0 {
            let hours = record.duration / 3600.0
            switch hours {
            case 8...: return "Excellent"
            case 7..<8: return "Good"
            case 6..<7: return "Fair"
            case 5..<6: return "Poor"
            default: return "Very Poor"
            }
        }
        return existing
    }

    private var sleepColor: Color {
        // Extract base quality (remove "(estimated)" or "(manual)" suffix if present)
        var quality = resolvedSleepQuality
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
        var quality = resolvedSleepQuality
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

