import Foundation
import SwiftUI

struct SmartActionsSection: View {
    let currentTime: Date
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    @Binding var selectedTab: Tab
    let onCreateBlock: () -> Void

    var body: some View {
        CardView {
            VStack(spacing: Spacing.md) {
                HStack {
                    Label("Today's Suggestions", systemImage: "lightbulb.fill")
                        .font(.h4)
                        .foregroundColor(.primaryRed)
                    
                    Spacer()

                    Button("View Full Schedule") {
                        selectedTab = .schedule
                        HapticManager.shared.impact(style: .light)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.primaryRed)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }

                // Create Focus Block Button - Now integrated into suggestions
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    onCreateBlock()
                }) {
                    HStack(spacing: Spacing.md) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.h4)
                            .foregroundColor(.primaryRed)

                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text("Create Focus Block")
                                .font(.h4)
                                .foregroundColor(.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)

                            Text("Schedule your next focus session")
                                .font(.caption)
                                .foregroundColor(.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.textSecondary)
                    }
                    .foregroundColor(.textPrimary)
                    .padding(.vertical, Spacing.md)
                    .padding(.horizontal, Spacing.md)
                    .background(Color.primaryRedLight)
                    .cornerRadius(12)
                }
                .buttonStyle(PlainButtonStyle())

                VStack(spacing: Spacing.md) {
                    ForEach(getSmartSuggestions(), id: \.id) { suggestion in
                        SmartSuggestionRow(
                            suggestion: suggestion,
                            onAdd: {
                                addFocusBlockDirectly(from: suggestion)
                            }
                        )
                    }

                    if getSmartSuggestions().isEmpty {
                        VStack(spacing: Spacing.sm) {
                            Image(systemName: "moon.stars.fill")
                                .font(.h3)
                                .foregroundColor(.textTertiary)
                            Text("Great day! No more optimal times today.")
                                .font(.bodySecondary)
                                .foregroundColor(.textSecondary)
                            Text("Check back tomorrow for new suggestions.")
                                .font(.caption)
                                .foregroundColor(.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, Spacing.lg)
                    }
                }
            }
            .cardPadding()
        }
    }

    private func addFocusBlockDirectly(from suggestion: SuggestedFocusBlock) {
        // Create FocusBlock from suggestion
        let focusType = ActivityTypeMapper.focusType(for: suggestion.activityType)

        let block = FocusBlockManager.FocusBlock(
            title: suggestion.title,
            startTime: suggestion.startTime,
            duration: suggestion.duration,
            tcmPhase: suggestion.tcmPhase,
            type: focusType
        )

        focusBlockManager.addFocusBlock(block)
        HapticManager.shared.notification(type: .success)
    }

    private func getSmartSuggestions() -> [SuggestedFocusBlock] {
        // ✅ NEW: Use optimal schedule algorithm with conflict awareness
        let optimalSchedule = generateTodayOptimalSchedule(
            currentTime: currentTime,
            focusBlockManager: focusBlockManager,
            calendarManager: CalendarManager.shared,
            energyDisplayMode: true
        )

        return Array(optimalSchedule.prefix(3))
    }

    /// Generate optimal schedule for today with conflict awareness
    /// Same algorithm as tomorrow's schedule, but filters out existing blocks and calendar conflicts
    private func generateTodayOptimalSchedule(
        currentTime: Date,
        focusBlockManager: FocusBlockManager,
        calendarManager: CalendarManager,
        energyDisplayMode: Bool
    ) -> [SuggestedFocusBlock] {

        let calendar = Calendar.current
        let currentHour = calendar.component(.hour, from: currentTime)
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let sleepHour = calendar.component(.hour, from: sleepTime)

        // Scan from current hour to sleep time
        let endHour = sleepHour > currentHour ? sleepHour : sleepHour + 24

        var schedule: [(activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)] = []
        var currentBlock: (activity: FocusBlockManager.FocusBlockType, startHour: Int, endHour: Int, score: Double)?

        for hour in currentHour..<endHour {
            let normalizedHour = hour % 24
            let timeAt = calendar.date(bySettingHour: normalizedHour, minute: 0, second: 0, of: currentTime)!
            let hourEnd = calendar.date(byAdding: .hour, value: 1, to: timeAt)!

            // ✅ Skip if conflicts with existing focus block
            let hasExistingBlock = focusBlockManager.focusBlocks.contains { block in
                let blockStart = calendar.component(.hour, from: block.startTime)
                let blockEnd = calendar.component(.hour, from: block.endTime)
                return normalizedHour >= blockStart && normalizedHour < blockEnd
            }

            if hasExistingBlock { continue }

            // ✅ Skip if conflicts with calendar event
            let hasCalendarConflict = calendarManager.todayEvents.contains { event in
                !event.isAllDay && event.startDate < hourEnd && event.endDate > timeAt
            }

            if hasCalendarConflict { continue }

            // Find best activity for this hour
            var bestActivity: FocusBlockManager.FocusBlockType = .recovery
            var bestScore: Double = 0

            for activity in FocusBlockManager.FocusBlockType.allCases {
                let score = SmartRecommendationEngine.calculateActivityMatch(
                    energyScore: focusBlockManager.getUserActivityEnergyScore(for: activity, at: timeAt),
                    activityType: ActivityTypeMapper.activityType(for: activity)
                )

                if score > bestScore {
                    bestScore = score
                    bestActivity = activity
                }
            }

            // Group consecutive hours with same activity
            if let current = currentBlock, current.activity == bestActivity {
                currentBlock = (bestActivity, current.startHour, normalizedHour + 1, max(current.score, bestScore))
            } else {
                if let block = currentBlock {
                    schedule.append(block)
                }
                currentBlock = (bestActivity, normalizedHour, normalizedHour + 1, bestScore)
            }
        }

        if let block = currentBlock {
            schedule.append(block)
        }

        // Convert to SuggestedFocusBlock
        return schedule.map { block in
            let startTime = calendar.date(bySettingHour: block.startHour, minute: 0, second: 0, of: currentTime)!
            let duration = TimeInterval((block.endHour - block.startHour) * 3600)

            return SuggestedFocusBlock(
                id: UUID(),
                title: "\(block.activity.rawValue) Block",
                startTime: startTime,
                duration: duration,
                tcmPhase: SmartRecommendationEngine.getTCMPhaseForHour(block.startHour, focusBlockManager: focusBlockManager),
                reason: "Optimal \(block.activity.rawValue.lowercased()) window (\(Int(block.score))% match)",
                status: .available,
                activityType: ActivityTypeMapper.activityType(for: block.activity)
            )
        }
    }
    
}



// MARK: - Energy Activity Optimization Modal
/// Uses the exact same component as Coach view's EnergyActivityOptimizationCard
struct EnergyActivityOptimizationModal: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTimeRange: CoachView.InsightsTimeRange = .week
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Energy & Activity Schedule")
                                    .font(.largeTitle)
                                    .fontWeight(.bold)
                                
                                Text("How well your activities match your energy levels")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        
                        // Time Range Selector
                        HStack {
                            Text("Time Range:")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            
                            Spacer()
                            
                            Picker("Time Range", selection: $selectedTimeRange) {
                                Text("7 Days").tag(CoachView.InsightsTimeRange.week)
                                Text("30 Days").tag(CoachView.InsightsTimeRange.month)
                                Text("90 Days").tag(CoachView.InsightsTimeRange.threeMonths)
                            }
                            .pickerStyle(SegmentedPickerStyle())
                            .frame(width: 200)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    
                    // Energy Activity Optimization Card (Same as Coach view)
                    EnergyActivityOptimizationCard(
                        focusBlockManager: focusBlockManager,
                        energyDisplayMode: true, // Use Smart energy mode
                        timeRange: selectedTimeRange
                    )
                    .padding(.horizontal, 24)
                }
                .padding(.bottom, 100)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}
