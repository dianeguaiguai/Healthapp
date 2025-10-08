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
                
                // Energy Alignment Banner
                EnergyAlignmentBanner()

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
            EnergyActivityScheduleDetailView()
        }
    }
}

// MARK: - Energy Activity Schedule Detail View
struct EnergyActivityScheduleDetailView: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @Environment(\.dismiss) private var dismiss
    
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
                        
                        // Overall Alignment Score
                        HStack {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Overall Alignment")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(getOverallAlignmentColor())
                                        .frame(width: 12, height: 12)
                                    Text("\(getOverallAlignmentScore())%")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                }
                            }
                            Spacer()
                        }
                        
                        Text("Measures how well your activities match your energy levels. Calculated by comparing energy availability vs activity demands (±1.5 tolerance).")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .padding(.leading, 8)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    
                    // Simplified Energy Timeline (8 AM - 10 PM)
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Today's Energy Pattern")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 24)
                        
                        VStack(spacing: 8) {
                            ForEach(8..<23, id: \.self) { hour in
                                SimplifiedHourRow(hour: hour)
                            }
                        }
                        .padding(.horizontal, 24)
                    }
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
    
    private func getOverallAlignmentScore() -> Int {
        let recentBlocks = getFilteredBlocks()
        guard !recentBlocks.isEmpty else { return 75 }
        
        var alignedCount = 0
        for block in recentBlocks {
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let energyScore = focusBlockManager.getUserActivityEnergyScore(for: block.type, hour: hour)
            let activityDemand = SmartRecommendationEngine.getActivityEnergyDemand(for: ActivityTypeMapper.activityType(for: block.type))
            
            let isAligned = abs(energyScore - activityDemand) <= 1.5
            if isAligned {
                alignedCount += 1
            }
        }
        
        return Int((Double(alignedCount) / Double(recentBlocks.count)) * 100)
    }
    
    private func getOverallAlignmentColor() -> Color {
        let score = getOverallAlignmentScore()
        switch score {
        case 80...100: return Color.emeraldGreen
        case 60..<80: return .orange
        default: return .red
        }
    }
    
    private func getFilteredBlocks() -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }
}

// MARK: - Simplified Hour Row
struct SimplifiedHourRow: View {
    let hour: Int
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    
    var body: some View {
        HStack(spacing: 12) {
            // Time label
            Text(formatHour(hour))
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
                .frame(width: 50, alignment: .leading)
            
            // Energy bar
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(height: 16)
                
                RoundedRectangle(cornerRadius: 8)
                    .fill(getEnergyBarGradient())
                    .frame(width: getEnergyBarWidth(), height: 16)
            }
            .frame(maxWidth: .infinity)
            
            // Activity info
            Text(getActivityInfo())
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.secondary.opacity(0.05))
        .cornerRadius(8)
    }
    
    private func formatHour(_ hour: Int) -> String {
        if hour == 12 { return "12pm" }
        else if hour > 12 { return "\(hour - 12)pm" }
        else { return "\(hour)am" }
    }
    
    private func getEnergyBarGradient() -> LinearGradient {
        let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
        let thermalColor = getThermalColor(for: energyScore)
        
        return LinearGradient(
            gradient: Gradient(colors: [
                thermalColor.opacity(0.3),
                thermalColor
            ]),
            startPoint: .leading,
            endPoint: .trailing
        )
    }
    
    private func getEnergyBarWidth() -> CGFloat {
        let energyScore = focusBlockManager.getUserEnergyScore(for: hour)
        let normalizedScore = max(0, min(6, energyScore))
        let widthPercentage = normalizedScore / 6.0
        return CGFloat(20 + (widthPercentage * 180))
    }
    
    private func getActivityInfo() -> String {
        let blocks = getActivityBlocks(for: hour)
        if blocks.isEmpty {
            return "Free"
        } else {
            return blocks.first?.type.rawValue ?? "Busy"
        }
    }
    
    private func getActivityBlocks(for hour: Int) -> [FocusBlockManager.FocusBlock] {
        let recentBlocks = getFilteredBlocks()
        return recentBlocks.filter { block in
            let blockHour = Calendar.current.component(.hour, from: block.startTime)
            return blockHour == hour
        }
    }
    
    private func getFilteredBlocks() -> [FocusBlockManager.FocusBlock] {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        return focusBlockManager.focusBlocks.filter { $0.startTime >= cutoffDate }
    }
    
    private func getThermalColor(for energyScore: Double) -> Color {
        switch energyScore {
        case 5.5...6.0: return Color.red.opacity(0.9)
        case 4.5..<5.5: return Color.orange.opacity(0.9)
        case 3.5..<4.5: return Color.yellow.opacity(0.8)
        case 2.5..<3.5: return Color.cyan.opacity(0.8)
        case 1.5..<2.5: return Color.blue.opacity(0.8)
        case 0.0..<1.5: return Color.blue.opacity(0.6)
        default: return .gray
        }
    }
}
