//
//  OptimizationSummaryView.swift
//  CircadianOptimizerApp
//
//  Displays optimization summary with comparison table and visual timeline
//

import SwiftUI

// MARK: - Data Models for Comparison

/// A single labeled sub-metric row inside an expanded habit row (e.g. Duration / % Deep for Sleep)
struct HabitSubRow {
    let label: String
    let currentValue: String
    let optimalValue: String
    let hasImprovement: Bool
}

struct HealthHabitComparison {
    let icon: String
    let label: String
    let currentValue: String
    let optimalValue: String
    let color: Color
    let hasImprovement: Bool
    /// When non-nil the main row shows only icon+label and these sub-rows carry the values.
    var subRows: [HabitSubRow]? = nil
}

struct ScheduleComparison {
    let activities: [OptimizedActivity]
    let workStartHour: Int
    let workEndHour: Int
    let wakeHour: Int
    let bedHour: Int
    
    init(activities: [OptimizedActivity], workStartHour: Int, workEndHour: Int, wakeHour: Int? = nil, bedHour: Int? = nil) {
        self.activities = activities
        self.workStartHour = workStartHour
        self.workEndHour = workEndHour
        self.wakeHour = wakeHour ?? workStartHour
        self.bedHour = bedHour ?? workEndHour
    }
}

// MARK: - Main View

struct OptimizationSummaryView: View {
    let healthComparisons: [HealthHabitComparison]
    let scheduleComparison: ScheduleComparison?
    let overallImprovement: Double
    var peakHour: Int? = nil
    var lowEnergyHour: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            // Header with overall improvement
            OverallImprovementHeader(improvement: overallImprovement)

            // Energy Insights: strengths, quick wins, peak/dip windows
            EnergyInsightsSection(
                comparisons: healthComparisons,
                peakHour: peakHour,
                lowEnergyHour: lowEnergyHour
            )

            // Health Habits Comparison Table
            HealthHabitsComparisonTable(comparisons: healthComparisons)

            // Schedule Timeline (if schedule changes exist)
            if let schedule = scheduleComparison, !schedule.activities.isEmpty {
                ScheduleComparisonSection(schedule: schedule)
            }
        }
        .padding(24)
        .background(Color.white)
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(0.1), radius: 10)
    }
}

// MARK: - Overall Improvement Header

struct OverallImprovementHeader: View {
    let improvement: Double
    
    var body: some View {
        HStack(spacing: 16) {
            // Energy boost circle
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.green.opacity(0.8), Color.green],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 70, height: 70)
                
                VStack(spacing: 0) {
                    Text("+\(Int(improvement))%")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    Text("Energy")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.white.opacity(0.9))
                }
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Your Personalized Plan")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Based on your circadian rhythm and habits")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}

// MARK: - Health Habits Comparison Table

struct HealthHabitsComparisonTable: View {
    let comparisons: [HealthHabitComparison]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Section header
            HStack {
                Image(systemName: "heart.fill")
                    .foregroundColor(.pink)
                Text("Health Habits")
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            
            // Table header
            HStack(spacing: 8) {
                Text("")
                    .frame(width: 28)
                Text("")
                    .frame(width: 70, alignment: .leading)
                Spacer()
                Text("Current")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                    .frame(width: 70, alignment: .trailing)
                Text("Optimal")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
                    .frame(width: 80, alignment: .trailing)
            }
            .padding(.horizontal, 8)
            
            // Comparison rows
            ForEach(Array(comparisons.enumerated()), id: \.offset) { _, comparison in
                HealthHabitRow(comparison: comparison)
            }
        }
        .padding(16)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(16)
    }
}

struct HealthHabitRow: View {
    let comparison: HealthHabitComparison

    var body: some View {
        VStack(spacing: 0) {
            if let subRows = comparison.subRows {
                // Expanded layout: icon+label header row, then labeled sub-rows
                expandedHeader
                ForEach(Array(subRows.enumerated()), id: \.offset) { _, sub in
                    subRowView(sub)
                }
            } else {
                // Standard single-value layout
                standardRow
            }
        }
        .background(comparison.hasImprovement ? comparison.color.opacity(0.05) : Color.clear)
        .cornerRadius(8)
    }

    // MARK: Standard (single-value) row
    private var standardRow: some View {
        HStack(spacing: 8) {
            Image(systemName: comparison.icon)
                .foregroundColor(comparison.color)
                .frame(width: 28)
            Text(comparison.label)
                .font(.subheadline)
                .lineLimit(1)
                .frame(width: 70, alignment: .leading)
            Spacer()
            Text(comparison.currentValue)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .frame(width: 70, alignment: .trailing)
            HStack(spacing: 4) {
                Text(comparison.optimalValue)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(comparison.hasImprovement ? .green : .primary)
                    .lineLimit(1)
                if comparison.hasImprovement {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.green)
                }
            }
            .frame(width: 80, alignment: .trailing)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
    }

    // MARK: Expanded layout — header row (icon + label only)
    private var expandedHeader: some View {
        HStack(spacing: 8) {
            Image(systemName: comparison.icon)
                .foregroundColor(comparison.color)
                .frame(width: 28)
            Text(comparison.label)
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)
            Spacer()
        }
        .padding(.top, 6)
        .padding(.horizontal, 8)
    }

    // MARK: Expanded layout — individual sub-row
    private func subRowView(_ sub: HabitSubRow) -> some View {
        HStack(spacing: 8) {
            // Indent to align label with the main label column
            Spacer().frame(width: 36)
            Text(sub.label)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false) // never truncate — label drives its own width
            Spacer()
            Text(sub.currentValue)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .frame(width: 70, alignment: .trailing)
            HStack(spacing: 4) {
                Text(sub.optimalValue)
                    .font(.subheadline)
                    .fontWeight(sub.hasImprovement ? .semibold : .medium)
                    .foregroundColor(sub.hasImprovement ? .green : .primary)
                    .lineLimit(1)
                if sub.hasImprovement {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption2)
                        .foregroundColor(.green)
                }
            }
            .frame(width: 80, alignment: .trailing)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .padding(.bottom, 2)
    }
}

// MARK: - Energy Insights Section

struct EnergyInsightsSection: View {
    let comparisons: [HealthHabitComparison]
    let peakHour: Int?
    let lowEnergyHour: Int?

    private var strengths: [HealthHabitComparison] {
        comparisons.filter { !$0.hasImprovement }
    }

    private var topImprovements: [HealthHabitComparison] {
        Array(comparisons.filter { $0.hasImprovement }.prefix(2))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundColor(.purple)
                Text("Your Energy Snapshot")
                    .font(.headline)
                    .fontWeight(.semibold)
            }

            // Peak + Dip windows
            if peakHour != nil || lowEnergyHour != nil {
                HStack(spacing: 10) {
                    if let peak = peakHour {
                        EnergyWindowBadge(icon: "bolt.fill",  label: "Peak", time: formatHourRange(peak, span: 2), color: .green)
                    }
                    if let dip = lowEnergyHour {
                        EnergyWindowBadge(icon: "moon.zzz.fill", label: "Dip",  time: formatHourRange(dip, span: 2),  color: .orange)
                    }
                    Spacer()
                }
            }

            // Strengths
            if !strengths.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("You're already nailing", systemImage: "checkmark.seal.fill")
                        .font(.subheadline).fontWeight(.semibold).foregroundColor(.green)
                    HStack(spacing: 6) {
                        ForEach(Array(strengths.prefix(5).enumerated()), id: \.offset) { _, comp in
                            Label(comp.label, systemImage: comp.icon)
                                .font(.caption)
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(Color.green.opacity(0.12))
                                .foregroundColor(.green)
                                .cornerRadius(20)
                        }
                        Spacer()
                    }
                }
            }

            // Top improvements
            if !topImprovements.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Quick wins", systemImage: "arrow.up.circle.fill")
                        .font(.subheadline).fontWeight(.semibold).foregroundColor(.blue)
                    ForEach(Array(topImprovements.enumerated()), id: \.offset) { _, comp in
                        HStack(spacing: 10) {
                            Image(systemName: comp.icon)
                                .foregroundColor(comp.color).frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(comp.label)
                                    .font(.subheadline).fontWeight(.medium)
                                Text(improvementDetail(comp))
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 8).padding(.horizontal, 12)
                        .background(comp.color.opacity(0.08))
                        .cornerRadius(10)
                    }
                }
            }
        }
        .padding(16)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(16)
    }

    private func formatHourRange(_ hour: Int, span: Int) -> String {
        let end = (hour + span) % 24
        return "\(formatHour(hour)) – \(formatHour(end))"
    }

    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(h) \(period)"
    }

    private func improvementDetail(_ comp: HealthHabitComparison) -> String {
        // For expanded rows use the first sub-row that needs improvement
        if let subRows = comp.subRows, let first = subRows.first(where: { $0.hasImprovement }) {
            return "\(first.currentValue) → \(first.optimalValue)"
        }
        guard !comp.currentValue.isEmpty, !comp.optimalValue.isEmpty else {
            return "Optimize \(comp.label.lowercased())"
        }
        return "\(comp.currentValue) → \(comp.optimalValue)"
    }
}

struct EnergyWindowBadge: View {
    let icon: String
    let label: String
    let time: String
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption).foregroundColor(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(color)
                Text(time)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.primary)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(color.opacity(0.10))
        .cornerRadius(12)
    }
}

// MARK: - Schedule Comparison Section

struct ScheduleComparisonSection: View {
    let schedule: ScheduleComparison
    
    /// Activities that actually moved (for Key Changes section)
    private var activitiesThatMoved: [OptimizedActivity] {
        schedule.activities.filter { $0.shouldMove }
    }
    
    /// Sort activities by optimized start hour for display
    private var sortedActivities: [OptimizedActivity] {
        schedule.activities.sorted { $0.optimizedStartHour < $1.optimizedStartHour }
    }
    
    /// Total number of activities in the schedule
    private var totalActivities: Int {
        schedule.activities.count
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Section header
            HStack {
                Image(systemName: "calendar")
                    .foregroundColor(.blue)
                Text("Schedule Optimization")
                    .font(.headline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Text("\(totalActivities) activities")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            if schedule.activities.isEmpty {
                // No activities
                HStack {
                    Image(systemName: "calendar.badge.exclamationmark")
                        .foregroundColor(.orange)
                    Text("No activities scheduled")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.orange.opacity(0.1))
                .cornerRadius(12)
            } else {
                // Vertical schedule comparison
                VerticalScheduleComparison(activities: sortedActivities, wakeHour: schedule.wakeHour, bedHour: schedule.bedHour)
            }
        }
        .padding(16)
        .background(Color.gray.opacity(0.05))
        .cornerRadius(16)
    }
}

// MARK: - Vertical Schedule Comparison

struct VerticalScheduleComparison: View {
    let activities: [OptimizedActivity]
    let wakeHour: Int
    let bedHour: Int
    
    private var displayHours: [Int] {
        if wakeHour < bedHour {
            return Array(wakeHour..<bedHour)
        } else {
            return Array(wakeHour..<24) + Array(0..<bedHour)
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Time")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                    .frame(width: 50, alignment: .leading)
                
                Text("Current")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                
                Text("Optimized")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
            .background(Color.gray.opacity(0.1))
            .cornerRadius(8)
            
            ForEach(Array(getTimeSlotRows().enumerated()), id: \.offset) { index, row in
                TimeSlotRowView(row: row, isEven: index % 2 == 0)
            }
        }
    }
    
    private func buildScheduleMaps() -> (current: [Int: OptimizedActivity], optimized: [Int: OptimizedActivity]) {
        var currentMap: [Int: OptimizedActivity] = [:]
        var optimizedMap: [Int: OptimizedActivity] = [:]
        
        for activity in activities {
            for i in 0..<activity.durationHours {
                let hour = (activity.originalStartHour + i) % 24
                currentMap[hour] = activity
            }
            
            for i in 0..<activity.durationHours {
                let hour = (activity.optimizedStartHour + i) % 24
                optimizedMap[hour] = activity
            }
        }
        
        return (currentMap, optimizedMap)
    }
    
    private func getTimeSlotRows() -> [TimeSlotRow] {
        let (currentMap, optimizedMap) = buildScheduleMaps()
        
        var rows: [TimeSlotRow] = []
        
        for hour in displayHours {
            let currentActivity = currentMap[hour]
            let optimizedActivity = optimizedMap[hour]
            
            let isCurrentStart = currentActivity != nil && currentActivity!.originalStartHour == hour
            let isOptimizedStart = optimizedActivity != nil && optimizedActivity!.optimizedStartHour == hour
            
            rows.append(TimeSlotRow(
                hour: hour,
                currentActivity: currentActivity,
                optimizedActivity: optimizedActivity,
                isCurrentBlockStart: isCurrentStart,
                isOptimizedBlockStart: isOptimizedStart
            ))
        }
        
        return rows
    }
}

/// Represents a time slot row with activities from both schedules
struct TimeSlotRow: Identifiable {
    let id = UUID()
    let hour: Int
    let currentActivity: OptimizedActivity?
    let optimizedActivity: OptimizedActivity?
    let isCurrentBlockStart: Bool
    let isOptimizedBlockStart: Bool
    
    var timeLabel: String {
        formatHour(hour)
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour)\(period)"
    }
}

struct TimeSlotRowView: View {
    let row: TimeSlotRow
    let isEven: Bool
    
    var body: some View {
        HStack(spacing: 0) {
            // Time column
            Text(row.timeLabel)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 50, alignment: .leading)
            
            // Current schedule column
            if let activity = row.currentActivity {
                ScheduleActivityPill(
                    activity: activity,
                    isOptimized: false,
                    isBlockStart: row.isCurrentBlockStart
                )
                .frame(maxWidth: .infinity)
            } else {
                Text("—")
                    .font(.caption)
                    .foregroundColor(.gray.opacity(0.3))
                    .frame(maxWidth: .infinity)
            }
            
            // Optimized schedule column
            if let activity = row.optimizedActivity {
                ScheduleActivityPill(
                    activity: activity,
                    isOptimized: true,
                    isBlockStart: row.isOptimizedBlockStart
                )
                .frame(maxWidth: .infinity)
            } else {
                Text("—")
                    .font(.caption)
                    .foregroundColor(.gray.opacity(0.3))
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(isEven ? Color.clear : Color.gray.opacity(0.03))
    }
}

/// Simple activity pill for schedule comparison - same display for all hours
struct ScheduleActivityPill: View {
    let activity: OptimizedActivity
    let isOptimized: Bool
    let isBlockStart: Bool  // Kept for API compatibility but not used
    
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: activity.type.icon)
                .font(.system(size: 10))
            Text(activity.type.displayName)
                .font(.caption)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(activity.type.color.opacity(0.15))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    isOptimized && activity.shouldMove ? Color.green : Color.clear,
                    lineWidth: 1.5
                )
        )
        .foregroundColor(activity.type.color)
    }
}

// MARK: - Schedule Change Row

struct ScheduleChangeRow: View {
    let activity: OptimizedActivity
    
    var body: some View {
        HStack(spacing: 12) {
            // Activity icon
            Image(systemName: activity.type.icon)
                .foregroundColor(activity.type.color)
                .frame(width: 24)
            
            // Activity name and reason
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.type.displayName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(getSimpleReason())
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Time change
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 4) {
                    Text(formatHour(activity.originalStartHour))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .strikethrough()
                    
                    Image(systemName: "arrow.right")
                        .font(.system(size: 8))
                        .foregroundColor(.secondary)
                    
                    Text(formatHour(activity.optimizedStartHour))
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.green)
                }
                
                if activity.improvementPercent > 0 {
                    Text("+\(Int(activity.improvementPercent))%")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.green)
                }
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(activity.type.color.opacity(0.1))
        .cornerRadius(10)
    }
    
    private func getSimpleReason() -> String {
        switch activity.type {
        case .deepWork:
            return "Peak focus time"
        case .creative:
            return "Creativity peaks"
        case .meeting:
            return "Social energy high"
        case .admin:
            return "Save focus hours"
        case .learning:
            return "Better retention"
        case .exercise:
            return "Energy boost"
        case .recovery:
            return "Natural dip time"
        default:
            return ""
        }
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour)\(period)"
    }
}

// MARK: - Extensions

extension OnboardingActivityType {
    var shortName: String {
        switch self {
        case .deepWork: return "Focus"
        case .creative: return "Create"
        case .meeting: return "Meet"
        case .admin: return "Admin"
        case .learning: return "Learn"
        case .exercise: return "Exercise"
        case .recovery: return "Rest"
        case .familyTime: return "Family"
        case .childcare: return "Kids"
        case .commute: return "Travel"
        }
    }
}

// MARK: - Preview

struct OptimizationSummaryView_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            OptimizationSummaryView(
                healthComparisons: [
                    HealthHabitComparison(
                        icon: "bed.double.fill",
                        label: "Sleep",
                        currentValue: "5.6h",
                        optimalValue: "8h",
                        color: .purple,
                        hasImprovement: true
                    ),
                    HealthHabitComparison(
                        icon: "cup.and.saucer.fill",
                        label: "Coffee",
                        currentValue: "7 AM",
                        optimalValue: "9 AM",
                        color: .brown,
                        hasImprovement: true
                    ),
                    HealthHabitComparison(
                        icon: "fork.knife",
                        label: "Meals",
                        currentValue: "⭐⭐",
                        optimalValue: "⭐⭐⭐⭐⭐",
                        color: .orange,
                        hasImprovement: true
                    ),
                    HealthHabitComparison(
                        icon: "figure.walk",
                        label: "Walk",
                        currentValue: "No",
                        optimalValue: "Yes",
                        color: .green,
                        hasImprovement: true
                    ),
                    HealthHabitComparison(
                        icon: "drop.fill",
                        label: "Hydration",
                        currentValue: "1L",
                        optimalValue: "2L",
                        color: .blue,
                        hasImprovement: true
                    ),
                    HealthHabitComparison(
                        icon: "sun.max.fill",
                        label: "Light",
                        currentValue: "5 min",
                        optimalValue: "30 min",
                        color: .yellow,
                        hasImprovement: true
                    )
                ],
                scheduleComparison: ScheduleComparison(
                    activities: [
                        OptimizedActivity(
                            type: .deepWork,
                            originalStartHour: 10,
                            optimizedStartHour: 9,
                            durationHours: 2,
                            improvement: 0.5,
                            improvementPercent: 38,
                            reason: "Peak focus time",
                            isFixed: false
                        ),
                        OptimizedActivity(
                            type: .admin,
                            originalStartHour: 13,
                            optimizedStartHour: 14,
                            durationHours: 1,
                            improvement: 0.1,
                            improvementPercent: 8,
                            reason: "Save peak hours",
                            isFixed: false
                        ),
                        OptimizedActivity(
                            type: .creative,
                            originalStartHour: 14,
                            optimizedStartHour: 13,
                            durationHours: 2,
                            improvement: 0.08,
                            improvementPercent: 6,
                            reason: "Creativity peaks",
                            isFixed: false
                        )
                    ],
                    workStartHour: 8,
                    workEndHour: 18
                ),
                overallImprovement: 36.0
            )
            .padding()
        }
        .background(Color.gray.opacity(0.1))
    }
}
