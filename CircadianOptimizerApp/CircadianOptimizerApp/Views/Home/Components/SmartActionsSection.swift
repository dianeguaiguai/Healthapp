import Foundation
import SwiftUI

struct SmartActionsSection: View {
    let currentTime: Date
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    @Binding var selectedTab: Tab

    var body: some View {
        CardView {
            VStack(spacing: Spacing.md) {
                HStack {
                    Label("Today's Suggestions", systemImage: "lightbulb.fill")
                        .font(.h4)
                        .foregroundColor(.primaryRed)
                    
                    Spacer()
                }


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

        do {
            try focusBlockManager.addFocusBlock(block)
            HapticManager.shared.notification(type: .success)
        } catch {
            AppLogger.error("Failed to add focus block: \(error.localizedDescription)", category: .focusBlock)
            HapticManager.shared.notification(type: .error)
            // TODO: Show user-friendly error message
        }
    }

    private func getSmartSuggestions() -> [SuggestedFocusBlock] {
        // ✅ Use shared optimal schedule engine for consistency
        return OptimalScheduleEngine.generateTodayOptimalSchedule(
            currentTime: currentTime,
            focusBlockManager: focusBlockManager,
            calendarManager: CalendarManager.shared,
            energyDisplayMode: true,
            maxSuggestions: 3
        )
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
