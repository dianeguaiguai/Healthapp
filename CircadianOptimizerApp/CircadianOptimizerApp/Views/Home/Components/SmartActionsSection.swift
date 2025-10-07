import Foundation
import SwiftUI

struct SmartActionsSection: View {
    let currentTime: Date
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    @Binding var selectedTab: Tab

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Label("Today's Suggestions", systemImage: "lightbulb.fill")
                        .font(.headline)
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

                VStack(spacing: 12) {
                    ForEach(getSmartSuggestions(), id: \.id) { suggestion in
                        SmartSuggestionRow(
                            suggestion: suggestion,
                            onAdd: {
                                addFocusBlockDirectly(from: suggestion)
                            }
                        )
                    }

                    if getSmartSuggestions().isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "moon.stars.fill")
                                .font(.title2)
                                .foregroundColor(.secondary)
                            Text("Great day! No more optimal times today.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            Text("Check back tomorrow for new suggestions.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                }
            }
            .padding(20)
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
        let calendarManager = CalendarManager()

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
