import SwiftUI

// MARK: - Light Exposure FAB

/// Floating Action Button for light exposure insights
/// Shows current week's light exposure status with quick access to dashboard
struct LightExposureFAB: View {
    @ObservedObject private var insightsManager = LightExposureInsightsManager.shared
    // Using TimeUpdateService to check for day changes
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    @State private var lastCheckedDate: Date?
    let onTap: () -> Void
    
    private var currentStatus: LightExposureStatus {
        // Use today's minutes if available, otherwise use weekly average
        let minutes: Double
        if let todaysRecord = insightsManager.todaysRecord {
            minutes = Double(todaysRecord.exposure.morningLightMinutes)
        } else if let summary = insightsManager.currentWeekSummary {
            minutes = summary.averageMorningMinutes
        } else {
            return .unknown
        }
        
        if minutes >= 20 {
            return .excellent
        } else if minutes >= 15 {
            return .good
        } else if minutes >= 10 {
            return .moderate
        } else if minutes >= 5 {
            return .poor
        } else {
            return .insufficient
        }
    }
    
    private var statusColor: Color {
        switch currentStatus {
        case .excellent: return .green
        case .good: return .blue
        case .moderate: return .yellow
        case .poor: return .orange
        case .insufficient: return .red
        case .unknown: return .gray
        }
    }
    
    private var statusIcon: String {
        switch currentStatus {
        case .excellent, .good: return "sun.max.fill"
        case .moderate: return "sun.max"
        case .poor, .insufficient: return "sun.min"
        case .unknown: return "sun.horizon"
        }
    }
    
    private var labelText: String {
        // Show today's minutes if available, otherwise show weekly average
        if let todaysRecord = insightsManager.todaysRecord {
            let minutes = Int(todaysRecord.exposure.morningLightMinutes)
            return "\(minutes) min"
        } else if let summary = insightsManager.currentWeekSummary {
            let avgMinutes = Int(summary.averageMorningMinutes)
            return "\(avgMinutes) min"
        } else {
            return "Light"
        }
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(statusColor.opacity(0.15))
                        .frame(width: 32, height: 32)
                    
                    // Sun icon
                    Image(systemName: statusIcon)
                        .font(.system(size: 12))
                        .foregroundColor(statusColor)
                }
                
                // Small label showing average minutes
                Text(labelText)
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .onAppear {
            // Check if day changed and refresh light exposure data if needed
            checkAndRefreshIfNeeded()
        }
        .onReceive(timeUpdateService.minutePublisher) { _ in
            // Check for day change every minute
            checkAndRefreshIfNeeded()
        }
    }
    
    // Check if day changed and refresh light exposure data if needed
    private func checkAndRefreshIfNeeded() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        if let lastChecked = lastCheckedDate {
            let lastCheckedDay = calendar.startOfDay(for: lastChecked)
            if !calendar.isDate(lastCheckedDay, inSameDayAs: today) {
                // Day changed - refresh light exposure data
                AppLogger.info("[LIGHT_FAB] 🔄 Day changed - refreshing light exposure data", category: .insights)
                Task {
                    do {
                        try await insightsManager.refresh()
                    } catch {
                        AppLogger.error("[LIGHT_FAB] Failed to refresh light exposure: \(error)", category: .insights)
                    }
                }
            }
        } else {
            // First time - set to today and refresh
            lastCheckedDate = today
            AppLogger.info("[LIGHT_FAB] 🔄 First appearance - refreshing light exposure data", category: .insights)
            Task {
                do {
                    try await insightsManager.refresh()
                } catch {
                    AppLogger.error("[LIGHT_FAB] Failed to refresh light exposure: \(error)", category: .insights)
                }
            }
        }
        
        // Update last checked date
        lastCheckedDate = today
    }
}

// MARK: - Light Exposure Status

enum LightExposureStatus {
    case excellent
    case good
    case moderate
    case poor
    case insufficient
    case unknown
}

