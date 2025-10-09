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
        // Use centralized ScheduleManager for consistent suggestion logic
        // This ensures Home and Schedule pages show the same suggestions
        let calendarManager = CalendarManager.shared

        // Get all suggestions from ScheduleManager (includes sleep time filtering)
        let allSuggestions = ScheduleManager.getSuggestedFocusBlocks(
            currentTime: currentTime,
            focusBlockManager: focusBlockManager,
            calendarEvents: calendarManager.todayEvents.filter { !$0.isAllDay }
        )

        // Filter to only available suggestions for today, limit to 3
        let availableSuggestions = ScheduleManager.getAvailableSuggestions(
            allSuggestions: allSuggestions,
            for: 0, // Today only
            currentTime: currentTime
        )

        return Array(availableSuggestions.prefix(3))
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
