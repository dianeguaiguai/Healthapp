//
//  OptimalDayCard.swift
//  CircadianOptimizerApp
//
//  Collapsible card showing the user's optimal daily schedule template
//

import SwiftUI

struct OptimalDayCard: View {
    @ObservedObject var scheduleManager = OptimizedScheduleManager.shared
    @ObservedObject var focusBlockManager: FocusBlockManager
    
    @State private var showingApplyConfirmation = false
    @State private var showingEditTemplate = false
    
    var body: some View {
        if scheduleManager.hasSchedule {
            VStack(spacing: 0) {
                // Header (always visible)
                headerView
                
                // Expandable content
                if scheduleManager.isExpanded {
                    expandedContent
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .background(Color.white)
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.08), radius: 8, y: 2)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: scheduleManager.isExpanded)
            .sheet(isPresented: $showingApplyConfirmation) {
                ApplyTemplateSheet(
                    scheduleManager: scheduleManager,
                    focusBlockManager: focusBlockManager
                )
            }
            .sheet(isPresented: $showingEditTemplate) {
                EditTemplateSheet(focusBlockManager: focusBlockManager)
            }
        }
    }
    
    // MARK: - Header View
    
    private var headerView: some View {
        Button(action: {
            scheduleManager.toggleExpanded()
            HapticManager.shared.impact(style: .light)
        }) {
            HStack(spacing: 12) {
                // Icon
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.1))
                        .frame(width: 40, height: 40)
                    
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 18))
                        .foregroundColor(.blue)
                }
                
                // Title and subtitle
                VStack(alignment: .leading, spacing: 2) {
                    Text("My Optimal Day")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Based on your circadian rhythm")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Expand/collapse indicator
                Image(systemName: scheduleManager.isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(16)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Expanded Content
    
    private var expandedContent: some View {
        VStack(spacing: 16) {
            Divider()
                .padding(.horizontal, 16)
            
            // Schedule grid
            scheduleGrid
                .padding(.horizontal, 16)
            
            // Action buttons
            actionButtons
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
        }
    }
    
    // MARK: - Schedule Grid
    
    private var scheduleGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Group activities by time period
            let activities = scheduleManager.optimizedSchedule?.sortedActivities ?? []
            
            if activities.isEmpty {
                Text("No schedule set up yet")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                // Early morning activities (before 5 AM)
                let earlyMorning = activities.filter { $0.optimizedStartHour < 5 }
                if !earlyMorning.isEmpty {
                    sectionHeader("EARLY MORNING")
                    ForEach(earlyMorning) { activity in
                        activityRow(activity)
                    }
                }
                
                // Morning activities (5 AM - 12 PM)
                let morning = activities.filter { $0.optimizedStartHour >= 5 && $0.optimizedStartHour < 12 }
                if !morning.isEmpty {
                    sectionHeader("MORNING")
                        .padding(.top, earlyMorning.isEmpty ? 0 : 8)
                    ForEach(morning) { activity in
                        activityRow(activity)
                    }
                }
                
                // Afternoon activities (12 PM - 5 PM)
                let afternoon = activities.filter { $0.optimizedStartHour >= 12 && $0.optimizedStartHour < 17 }
                if !afternoon.isEmpty {
                    sectionHeader("AFTERNOON")
                        .padding(.top, 8)
                    ForEach(afternoon) { activity in
                        activityRow(activity)
                    }
                }
                
                // Evening activities (5 PM+)
                let evening = activities.filter { $0.optimizedStartHour >= 17 }
                if !evening.isEmpty {
                    sectionHeader("EVENING")
                        .padding(.top, 8)
                    ForEach(evening) { activity in
                        activityRow(activity)
                    }
                }
            }
        }
    }
    
    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption)
            .fontWeight(.semibold)
            .foregroundColor(.secondary)
    }
    
    private func activityRow(_ activity: SavedOptimizedActivity) -> some View {
        HStack(spacing: 12) {
            // Time
            Text(activity.formattedTimeRange)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 70, alignment: .leading)
            
            // Activity pill
            HStack(spacing: 6) {
                Image(systemName: activity.icon)
                    .font(.system(size: 12))
                Text(activity.displayName)
                    .font(.subheadline)
                
                if activity.isFixed {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
            }
            .foregroundColor(activity.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(activity.color.opacity(0.1))
            .cornerRadius(8)
            
            Spacer()
        }
    }
    
    // MARK: - Action Buttons
    
    private var actionButtons: some View {
        HStack(spacing: 12) {
            // Apply to Today button
            Button(action: {
                showingApplyConfirmation = true
                HapticManager.shared.impact(style: .medium)
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "calendar.badge.plus")
                    Text("Apply to Today")
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.blue)
                .cornerRadius(10)
            }
            
            // Edit Template button
            Button(action: {
                showingEditTemplate = true
                HapticManager.shared.impact(style: .light)
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "pencil")
                    Text("Edit")
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.blue)
                .frame(width: 80)
                .padding(.vertical, 12)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(10)
            }
        }
    }
}

// MARK: - Apply Template Sheet

/// Represents a template activity adjusted to an available time slot for today
struct SchedulableActivity: Identifiable {
    let id: UUID
    let templateActivity: SavedOptimizedActivity
    let adjustedStartHour: Int  // The actual hour it will be scheduled at today
    let durationHours: Int
    let isTimeShifted: Bool     // Whether it was moved from its template time
    
    var displayName: String { templateActivity.displayName }
    var icon: String { templateActivity.icon }
    var color: Color { templateActivity.color }
    var focusBlockType: FocusBlockType? { templateActivity.focusBlockType }
    
    var formattedTimeRange: String {
        let endHour = (adjustedStartHour + durationHours) % 24
        func formatHour(_ h: Int) -> String {
            let period = h >= 12 ? "PM" : "AM"
            let display = h == 0 ? 12 : (h > 12 ? h - 12 : h)
            return "\(display)\(period)"
        }
        if durationHours == 1 {
            return formatHour(adjustedStartHour)
        } else {
            return "\(formatHour(adjustedStartHour))-\(formatHour(endHour))"
        }
    }
}

struct ApplyTemplateSheet: View {
    @ObservedObject var scheduleManager: OptimizedScheduleManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    @Environment(\.dismiss) var dismiss
    
    @State private var selectedActivities: Set<UUID> = []
    @State private var isApplying = false
    @State private var schedulableActivities: [SchedulableActivity] = []
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header info
                VStack(spacing: 8) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 40))
                        .foregroundColor(.blue)
                    
                    Text("Apply Template to Today")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    let currentHour = Calendar.current.component(.hour, from: Date())
                    let period = currentHour >= 12 ? "PM" : "AM"
                    let displayHour = currentHour == 0 ? 12 : (currentHour > 12 ? currentHour - 12 : currentHour)
                    Text("Showing available activities from \(displayHour) \(period) onwards")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 20)
                .padding(.bottom, 24)
                
                // Activity list
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(schedulableActivities) { activity in
                            activitySelectionRow(activity)
                        }
                        
                        if schedulableActivities.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "checkmark.circle")
                                    .font(.system(size: 30))
                                    .foregroundColor(.green)
                                
                                Text("All Done for Today")
                                    .font(.headline)
                                
                                Text("No remaining template activities to schedule. All activities are either completed, currently active, or there's no available time slot.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(24)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                
                // Apply button
                if !schedulableActivities.isEmpty {
                    VStack(spacing: 12) {
                        Divider()
                        
                        Button(action: applySelectedActivities) {
                            HStack {
                                if isApplying {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "checkmark.circle.fill")
                                    Text("Create \(selectedActivities.count) Focus Block\(selectedActivities.count == 1 ? "" : "s")")
                                }
                            }
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(selectedActivities.isEmpty ? Color.gray : Color.blue)
                            .cornerRadius(12)
                        }
                        .disabled(selectedActivities.isEmpty || isApplying)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            schedulableActivities = buildSchedulableActivities()
            // Pre-select all
            selectedActivities = Set(schedulableActivities.map { $0.id })
        }
    }
    
    // MARK: - Build Schedulable Activities
    
    /// Show template activities at their original template times.
    /// Simply filter out: past activities, fixed activities, and those conflicting with existing blocks.
    private func buildSchedulableActivities() -> [SchedulableActivity] {
        guard let schedule = scheduleManager.optimizedSchedule else { return [] }
        
        let calendar = Calendar.current
        let now = Date()
        let currentHour = calendar.component(.hour, from: now)
        let currentMinute = calendar.component(.minute, from: now)
        
        // If we're past minute 0 of the current hour, that hour's :00 is already in the past.
        // FocusBlockManager rejects blocks with past start times, so the earliest
        // schedulable hour is the next full hour.
        let earliestHour = currentMinute > 0 ? currentHour + 1 : currentHour
        
        // Get occupied hours from existing focus blocks today
        let occupiedHours = getOccupiedHoursToday()
        
        var result: [SchedulableActivity] = []
        
        for activity in schedule.activities {
            // Skip fixed activities (childcare, commute, family time)
            guard !activity.isFixed else { continue }
            // Must map to a focus block type
            guard activity.focusBlockType != nil else { continue }
            // Must start at or after the earliest schedulable hour
            guard activity.optimizedStartHour >= earliestHour else { continue }
            
            // Check if the slot conflicts with existing focus blocks
            var hasConflict = false
            for h in activity.optimizedStartHour..<(activity.optimizedStartHour + activity.durationHours) {
                if occupiedHours.contains(h) {
                    hasConflict = true
                    break
                }
            }
            if hasConflict { continue }
            
            // Show at the original template time — no shifting
            let schedulable = SchedulableActivity(
                id: UUID(),
                templateActivity: activity,
                adjustedStartHour: activity.optimizedStartHour,
                durationHours: activity.durationHours,
                isTimeShifted: false
            )
            result.append(schedulable)
        }
        
        return result.sorted { $0.adjustedStartHour < $1.adjustedStartHour }
    }
    
    /// Get hours that are already occupied by focus blocks today
    private func getOccupiedHoursToday() -> Set<Int> {
        let calendar = Calendar.current
        var occupiedHours: Set<Int> = []
        
        for block in focusBlockManager.focusBlocks {
            guard calendar.isDateInToday(block.startTime) else { continue }
            
            let blockStartHour = calendar.component(.hour, from: block.startTime)
            let blockDurationHours = max(1, Int(ceil(block.duration / 3600)))
            
            for h in blockStartHour..<(blockStartHour + blockDurationHours) {
                occupiedHours.insert(h)
            }
        }
        
        return occupiedHours
    }
    
    // MARK: - UI Components
    
    private func activitySelectionRow(_ activity: SchedulableActivity) -> some View {
        Button(action: {
            if selectedActivities.contains(activity.id) {
                selectedActivities.remove(activity.id)
            } else {
                selectedActivities.insert(activity.id)
            }
            HapticManager.shared.impact(style: .light)
        }) {
            HStack(spacing: 12) {
                // Checkbox
                Image(systemName: selectedActivities.contains(activity.id) ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(selectedActivities.contains(activity.id) ? .blue : .gray)
                
                // Time
                VStack(alignment: .leading, spacing: 2) {
                    Text(activity.formattedTimeRange)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    if activity.isTimeShifted {
                        Text("moved from \(activity.templateActivity.formattedTime)")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
                .frame(width: 90, alignment: .leading)
                
                // Activity info
                HStack(spacing: 6) {
                    Image(systemName: activity.icon)
                        .font(.system(size: 14))
                    Text(activity.displayName)
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                .foregroundColor(activity.color)
                
                Spacer()
                
                // Duration
                if activity.durationHours > 1 {
                    Text("\(activity.durationHours)h")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(4)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(selectedActivities.contains(activity.id) ? activity.color.opacity(0.08) : Color.gray.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(selectedActivities.contains(activity.id) ? activity.color.opacity(0.3) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Apply Action
    
    private func applySelectedActivities() {
        isApplying = true
        
        let activitiesToCreate = schedulableActivities.filter { selectedActivities.contains($0.id) }
        let today = Date()
        let calendar = Calendar.current
        
        for activity in activitiesToCreate {
            guard let blockType = activity.focusBlockType else { continue }
            
            // Create start time for today using the adjusted hour
            var components = calendar.dateComponents([.year, .month, .day], from: today)
            components.hour = activity.adjustedStartHour
            components.minute = 0
            
            guard var startTime = calendar.date(from: components) else { continue }
            
            // Safety: if the computed start time is in the past (e.g., 16:00 when it's 16:05),
            // use 1 minute from now so FocusBlockManager doesn't reject it
            if startTime <= today {
                startTime = today.addingTimeInterval(60)
            }
            
            // Duration in seconds
            let durationSeconds = TimeInterval(activity.durationHours * 3600)
            
            // Get TCM phase for this time
            let tcmPhase = EnergyHelpers.getTCMPhase(for: activity.adjustedStartHour)
            
            // Create focus block
            let block = FocusBlock(
                title: activity.displayName,
                startTime: startTime,
                duration: durationSeconds,
                tcmPhase: tcmPhase.character,
                type: blockType
            )
            
            // Add to focus block manager
            do {
                try focusBlockManager.addFocusBlock(block)
                AppLogger.info("📅 [SCHEDULE] Created focus block: \(blockType.rawValue) at \(activity.formattedTimeRange)\(activity.isTimeShifted ? " (shifted from \(activity.templateActivity.formattedTime))" : "")", category: .schedule)
            } catch {
                AppLogger.error("❌ [SCHEDULE] Failed to create focus block: \(error)", category: .schedule)
            }
        }
        
        HapticManager.shared.notification(type: .success)
        isApplying = false
        dismiss()
    }
}

// MARK: - Edit Template Sheet

struct EditTemplateSheet: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack {
                TypicalDayEditView(
                    focusBlockManager: focusBlockManager,
                    onSave: {
                        dismiss()
                    }
                )
            }
            .navigationTitle("Edit My Optimal Day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Typical Day Edit View (Time & Calendar Aware)

struct TypicalDayEditView: View {
    @ObservedObject var focusBlockManager: FocusBlockManager
    let onSave: () -> Void
    
    @State private var hourlyActivities: [Int: OnboardingActivityType] = [:]
    @State private var workStartHour: Int = 6
    @State private var workEndHour: Int = 18
    @State private var occupiedHours: [Int: String] = [:]  // hour -> existing block name
    @State private var scrollProxy: ScrollViewProxy? = nil
    
    private var currentHour: Int {
        Calendar.current.component(.hour, from: Date())
    }
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 20) {
                    // Work hours section
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Work Hours")
                            .font(.headline)
                        
                        HStack {
                            Picker("Start", selection: $workStartHour) {
                                ForEach(4..<12, id: \.self) { hour in
                                    Text(formatHour(hour)).tag(hour)
                                }
                            }
                            .pickerStyle(.menu)
                            
                            Text("to")
                                .foregroundColor(.secondary)
                            
                            Picker("End", selection: $workEndHour) {
                                ForEach(14..<23, id: \.self) { hour in
                                    Text(formatHour(hour)).tag(hour)
                                }
                            }
                            .pickerStyle(.menu)
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.05))
                    .cornerRadius(12)
                    
                    // Time context hint
                    if currentHour >= workStartHour && currentHour < workEndHour {
                        HStack(spacing: 8) {
                            Image(systemName: "clock.fill")
                                .font(.system(size: 14))
                                .foregroundColor(.blue)
                            Text("It's \(formatHour(currentHour)) now. Past hours are locked.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 4)
                    }
                    
                    // Activities section
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Daily Activities")
                            .font(.headline)
                            .padding(.bottom, 8)
                        
                        ForEach(workStartHour..<workEndHour, id: \.self) { hour in
                            activityRow(for: hour)
                                .id("hour-\(hour)")
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.05))
                    .cornerRadius(12)
                    
                    // Re-optimize button (only optimizes future hours)
                    Button(action: reOptimize) {
                        HStack {
                            Image(systemName: "sparkles")
                            Text("Re-optimize Remaining Hours")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.purple)
                        .cornerRadius(12)
                    }
                    
                    // Save button
                    Button(action: saveAndDismiss) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Save Template")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .cornerRadius(12)
                    }
                }
                .padding()
            }
            .onAppear {
                loadCurrentSchedule()
                loadOccupiedHours()
                // Auto-scroll to current hour after a brief delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    let scrollTarget = max(currentHour - 1, workStartHour)
                    if scrollTarget >= workStartHour && scrollTarget < workEndHour {
                        withAnimation {
                            proxy.scrollTo("hour-\(scrollTarget)", anchor: .top)
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Activity Row
    
    private func activityRow(for hour: Int) -> some View {
        let isPast = hour < currentHour
        let isCurrentHourSlot = hour == currentHour
        let existingBlock = occupiedHours[hour]
        let isOccupied = existingBlock != nil
        
        return HStack(spacing: 8) {
            // Time label
            Text(formatHour(hour))
                .font(.subheadline)
                .fontWeight(isCurrentHourSlot ? .semibold : .regular)
                .foregroundColor(isPast ? .secondary.opacity(0.5) : (isCurrentHourSlot ? .blue : .secondary))
                .frame(width: 55, alignment: .leading)
            
            // Now indicator
            if isCurrentHourSlot {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 6, height: 6)
            }
            
            if isPast {
                // Past hour: show template activity but greyed out and locked
                HStack(spacing: 6) {
                    if let activity = hourlyActivities[hour] {
                        Image(systemName: activity.icon)
                            .font(.system(size: 12))
                        Text(activity.displayName)
                            .font(.subheadline)
                    } else {
                        Text("—")
                            .font(.subheadline)
                    }
                    
                    Spacer()
                    
                    if isOccupied {
                        // Show what's actually scheduled
                        Text(existingBlock ?? "")
                            .font(.caption2)
                            .foregroundColor(.green)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.green.opacity(0.1))
                            .cornerRadius(4)
                    }
                    
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                }
                .foregroundColor(.secondary.opacity(0.5))
                .padding(.vertical, 4)
            } else if isOccupied {
                // Future hour but already has a focus block: show as booked
                HStack(spacing: 6) {
                    Picker("Activity", selection: Binding(
                        get: { hourlyActivities[hour] ?? .admin },
                        set: { hourlyActivities[hour] = $0 }
                    )) {
                        ForEach(OnboardingActivityType.allCases, id: \.self) { type in
                            HStack {
                                Image(systemName: type.icon)
                                Text(type.displayName)
                            }
                            .tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                    
                    // Booked indicator
                    Text("Booked")
                        .font(.caption2)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(4)
                }
                .padding(.vertical, 4)
            } else {
                // Future available hour: fully editable
                Picker("Activity", selection: Binding(
                    get: { hourlyActivities[hour] ?? .admin },
                    set: { hourlyActivities[hour] = $0 }
                )) {
                    ForEach(OnboardingActivityType.allCases, id: \.self) { type in
                        HStack {
                            Image(systemName: type.icon)
                            Text(type.displayName)
                        }
                        .tag(type)
                    }
                }
                .pickerStyle(.menu)
                .padding(.vertical, 4)
            }
        }
        .padding(.vertical, 2)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isCurrentHourSlot ? Color.blue.opacity(0.06) : (isPast ? Color.gray.opacity(0.03) : Color.clear))
        )
    }
    
    // MARK: - Helpers
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour) \(period)"
    }
    
    /// Load existing focus blocks for today to determine occupied hours
    private func loadOccupiedHours() {
        let calendar = Calendar.current
        occupiedHours.removeAll()
        
        for block in focusBlockManager.focusBlocks {
            guard calendar.isDateInToday(block.startTime) else { continue }
            
            let blockStartHour = calendar.component(.hour, from: block.startTime)
            let blockDurationHours = max(1, Int(ceil(block.duration / 3600)))
            
            for h in blockStartHour..<(blockStartHour + blockDurationHours) {
                occupiedHours[h] = block.title
            }
        }
    }
    
    private func loadCurrentSchedule() {
        if let schedule = OptimizedScheduleManager.shared.optimizedSchedule {
            workStartHour = schedule.workStartHour
            workEndHour = schedule.workEndHour
            
            for activity in schedule.activities {
                if let type = activity.type {
                    for i in 0..<activity.durationHours {
                        let hour = activity.optimizedStartHour + i
                        if hour >= workStartHour && hour < workEndHour {
                            hourlyActivities[hour] = type
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Actions
    
    private func reOptimize() {
        // Only re-optimize future hours; preserve past hours as-is
        let futureActivities = hourlyActivities.filter { $0.key >= currentHour }
        
        // Build a UserTypicalDay from future activities only
        let typicalDay = UserTypicalDay(
            hourlyActivities: futureActivities,
            workStartHour: max(workStartHour, currentHour),
            workEndHour: workEndHour
        )
        
        let wakeHour = Calendar.current.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        
        var energyProfile: [Int: Double] = [:]
        for hour in 0..<24 {
            let hoursAfterWake = (hour - wakeHour + 24) % 24
            switch hoursAfterWake {
            case 0..<2: energyProfile[hour] = 0.5
            case 2..<4: energyProfile[hour] = 0.85
            case 4..<6: energyProfile[hour] = 0.9
            case 6..<8: energyProfile[hour] = 0.75
            case 8..<10: energyProfile[hour] = 0.5
            case 10..<12: energyProfile[hour] = 0.65
            case 12..<14: energyProfile[hour] = 0.7
            case 14..<16: energyProfile[hour] = 0.55
            default: energyProfile[hour] = 0.3
            }
        }
        
        let result = ActivityOptimizer.shared.optimizeActivities(
            typicalDay: typicalDay,
            baselineEnergyProfile: energyProfile,
            wakeHour: wakeHour
        )
        
        // Only update future hours, keep past hours unchanged
        for hour in currentHour..<workEndHour {
            hourlyActivities.removeValue(forKey: hour)
        }
        for activity in result.optimizedActivities {
            if let type = OnboardingActivityType(rawValue: activity.type.rawValue) {
                for i in 0..<activity.durationHours {
                    let hour = activity.optimizedStartHour + i
                    if hour >= currentHour && hour < workEndHour {
                        hourlyActivities[hour] = type
                    }
                }
            }
        }
        
        HapticManager.shared.notification(type: .success)
        AppLogger.info("📅 [SCHEDULE] Re-optimized remaining hours with \(result.optimizedActivities.count) activities", category: .energy)
    }
    
    private func saveAndDismiss() {
        let activities = buildActivitiesFromHourly()
        
        OptimizedScheduleManager.shared.saveEditedSchedule(
            activities: activities,
            workStartHour: workStartHour,
            workEndHour: workEndHour
        )
        
        AppLogger.info("📅 [SCHEDULE] User saved edited template with \(activities.count) activity blocks", category: .energy)
        HapticManager.shared.notification(type: .success)
        onSave()
    }
    
    /// Groups consecutive hours with the same activity type into single multi-hour blocks
    private func buildActivitiesFromHourly() -> [SavedOptimizedActivity] {
        var activities: [SavedOptimizedActivity] = []
        let sortedHours = (workStartHour..<workEndHour).sorted()
        
        var currentType: OnboardingActivityType? = nil
        var blockStartHour: Int = 0
        var blockDuration: Int = 0
        
        for hour in sortedHours {
            let type = hourlyActivities[hour]
            
            if let type = type {
                if type == currentType {
                    blockDuration += 1
                } else {
                    if let prevType = currentType {
                        let isFixed = prevType == .familyTime || prevType == .childcare || prevType == .commute
                        activities.append(SavedOptimizedActivity(
                            type: prevType,
                            startHour: blockStartHour,
                            durationHours: blockDuration,
                            isFixed: isFixed
                        ))
                    }
                    currentType = type
                    blockStartHour = hour
                    blockDuration = 1
                }
            } else {
                if let prevType = currentType {
                    let isFixed = prevType == .familyTime || prevType == .childcare || prevType == .commute
                    activities.append(SavedOptimizedActivity(
                        type: prevType,
                        startHour: blockStartHour,
                        durationHours: blockDuration,
                        isFixed: isFixed
                    ))
                    currentType = nil
                    blockDuration = 0
                }
            }
        }
        
        if let lastType = currentType {
            let isFixed = lastType == .familyTime || lastType == .childcare || lastType == .commute
            activities.append(SavedOptimizedActivity(
                type: lastType,
                startHour: blockStartHour,
                durationHours: blockDuration,
                isFixed: isFixed
            ))
        }
        
        return activities
    }
}

// MARK: - Preview

struct OptimalDayCard_Previews: PreviewProvider {
    static var previews: some View {
        VStack {
            OptimalDayCard(focusBlockManager: FocusBlockManager())
        }
        .padding()
        .background(Color.gray.opacity(0.1))
    }
}
