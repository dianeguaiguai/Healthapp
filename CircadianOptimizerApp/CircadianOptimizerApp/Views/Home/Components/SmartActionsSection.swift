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

                // Create Focus Block Button - Now integrated into suggestions
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    onCreateBlock()
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.plus")
                            .font(.title3)
                            .foregroundColor(.primaryRed)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Create Focus Block")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                                .fixedSize(horizontal: false, vertical: true)

                            Text("Perfect for \(getOptimalActivityType())")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .foregroundColor(.primary)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .background(Color.primaryRed.opacity(0.1))
                    .cornerRadius(12)
                }
                .buttonStyle(PlainButtonStyle())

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
                
                // Energy Alignment Banner - Moved to bottom
                EnergyAlignmentBanner()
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
    
    private func getOptimalActivityType() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 2..<4: return "deep work"
        case 4..<6: return "meetings"
        case 8..<10: return "focused learning"
        case 0..<2: return "planning tasks"
        case 10..<12: return "creative work"
        default: return "recovery"
        }
    }
}

// MARK: - Energy Alignment Banner
struct EnergyAlignmentBanner: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @State private var showingDetailedSchedule = false
    
    var body: some View {
        Button(action: {
            showingDetailedSchedule = true
            HapticManager.shared.impact(style: .light)
        }) {
            HStack(spacing: 12) {
                Image(systemName: "target")
                    .font(.title3)
                    .foregroundColor(.emeraldGreen)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Learn more about your Energy alignment")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.leading)
                    
                    Text("See how your activities match your energy levels")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.emeraldGreen.opacity(0.1))
            .cornerRadius(12)
        }
        .buttonStyle(PlainButtonStyle())
        .sheet(isPresented: $showingDetailedSchedule) {
            EnergyActivityOptimizationModal()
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
