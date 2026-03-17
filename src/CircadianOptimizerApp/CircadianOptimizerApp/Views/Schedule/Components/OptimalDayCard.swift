//
//  OptimalDayCard.swift
//  CircadianOptimizerApp
//
//  Collapsible card showing the user's optimal daily schedule template
//

import SwiftUI
import EventKit

struct OptimalDayCard: View {
    var targetDate: Date = Date()
    var isInSheet: Bool = false

    @ObservedObject var scheduleManager = OptimizedScheduleManager.shared
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var calendarManager = CalendarManager.shared

    private var isTomorrow: Bool {
        Calendar.current.isDateInTomorrow(targetDate)
    }

    @State private var snapshotPlanForSheet: TodayComposedPlan?
    @State private var editingActivity: ResolvedActivity?
    @State private var editingCalendarEvent: CalendarEventEnvelope?
    @State private var planRefreshToken: Int = 0
    @State private var cachedPlan: TodayComposedPlan?
    @State private var refreshDebounceTask: DispatchWorkItem?
    
    private let todayPlanComposer = TodayPlanComposer()
    
    var body: some View {
        if scheduleManager.hasSchedule {
            VStack(spacing: 0) {
                // Header (always visible, hidden when shown inside a sheet)
                if !isInSheet {
                    headerView
                }

                // Expandable content (always shown when in sheet)
                if isInSheet || scheduleManager.isExpanded {
                    expandedContent
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .background(isInSheet ? Color.clear : Color.white)
            .cornerRadius(isInSheet ? 0 : 16)
            .shadow(color: isInSheet ? .clear : Color.black.opacity(0.08), radius: 8, y: 2)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: scheduleManager.isExpanded)
            .sheet(item: $snapshotPlanForSheet) { plan in
                ApplyTemplateSheet(
                    composedPlan: plan,
                    focusBlockManager: focusBlockManager,
                    targetDate: targetDate
                )
            }
            .sheet(item: $editingActivity, onDismiss: {
                planRefreshToken += 1
            }) { activity in
                InlineActivityEditorSheet(
                    activity: activity,
                    scheduleManager: scheduleManager,
                    targetDate: targetDate
                )
            }
            .sheet(item: $editingCalendarEvent, onDismiss: {
                planRefreshToken += 1
            }) { event in
                CalendarEventOverrideSheet(event: event)
            }
            .onAppear { refreshComposedPlan() }
            .onChange(of: planRefreshToken) { refreshComposedPlan() }
            .onReceive(calendarManager.$todayEvents) { _ in scheduleRefresh() }
            .onReceive(focusBlockManager.$focusBlocks) { _ in scheduleRefresh() }
            .onReceive(scheduleManager.$optimizedSchedule) { _ in scheduleRefresh() }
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
                    Text(isTomorrow ? "Tomorrow's Optimal Day" : "My Optimal Day")
                        .font(.headline)
                        .foregroundColor(.primary)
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
            let events = isTomorrow ? calendarManager.fetchTomorrowEvents() : calendarManager.todayEvents
            let nowForCompose = isTomorrow ? Calendar.current.startOfDay(for: targetDate) : Date()
            let plan = cachedPlan ?? todayPlanComposer.compose(
                schedule: scheduleManager.optimizedSchedule,
                todayEvents: events,
                focusBlocks: focusBlockManager.focusBlocks,
                now: nowForCompose,
                targetDate: targetDate
            )
            let activities = plan.resolvedActivities
            let timelineRows = mergedTimelineRows(from: plan)
            let unscheduled = activities.filter { $0.status == .unscheduled }
            
            if timelineRows.isEmpty && unscheduled.isEmpty {
                Text("No schedule set up yet")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                // Early morning activities (before 5 AM)
                let earlyMorning = timelineRows.filter { $0.startHour < 5 }
                if !earlyMorning.isEmpty {
                    sectionHeader("EARLY MORNING")
                    ForEach(earlyMorning) { row in
                        timelineRow(row)
                    }
                }
                
                // Morning activities (5 AM - 12 PM)
                let morning = timelineRows.filter { $0.startHour >= 5 && $0.startHour < 12 }
                if !morning.isEmpty {
                    sectionHeader("MORNING")
                        .padding(.top, earlyMorning.isEmpty ? 0 : 8)
                    ForEach(morning) { row in
                        timelineRow(row)
                    }
                }
                
                // Afternoon activities (12 PM - 5 PM)
                let afternoon = timelineRows.filter { $0.startHour >= 12 && $0.startHour < 17 }
                if !afternoon.isEmpty {
                    sectionHeader("AFTERNOON")
                        .padding(.top, 8)
                    ForEach(afternoon) { row in
                        timelineRow(row)
                    }
                }
                
                // Evening activities (5 PM+)
                let evening = timelineRows.filter { $0.startHour >= 17 }
                if !evening.isEmpty {
                    sectionHeader("EVENING")
                        .padding(.top, 8)
                    ForEach(evening) { row in
                        timelineRow(row)
                    }
                }

                if !unscheduled.isEmpty {
                    sectionHeader("UNSCHEDULED")
                        .padding(.top, 8)
                    ForEach(unscheduled) { activity in
                        editableActivityRow(activity)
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
    
    private func activityRow(_ activity: ResolvedActivity, onRemove: (() -> Void)? = nil) -> some View {
        HStack(spacing: 12) {
            // Time
            Text(activity.displayTimeRange)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 98, alignment: .leading)

            // Activity pill
            HStack(spacing: 6) {
                Image(systemName: activity.icon)
                    .font(.system(size: 12))
                VStack(alignment: .leading, spacing: 0) {
                    Text(activity.displayName)
                        .font(.subheadline)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if activity.status == .conflict {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.orange)
                } else if activity.status == .locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                } else if activity.status == .moved {
                    Image(systemName: activity.source == .calendarLock ? "calendar.badge.exclamationmark" : "arrow.right.circle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.orange)
                } else if activity.status == .unscheduled {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.red)
                }
            }
            .foregroundColor(activity.status == .unscheduled ? .gray : activity.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
            .background((activity.status == .unscheduled ? Color.gray : activity.color).opacity(0.1))
            .cornerRadius(8)

            // Remove button for locked/conflict activities, or spacer otherwise
            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(.secondary.opacity(0.4))
                }
                .buttonStyle(.plain)
            } else {
                Spacer()
            }
        }
    }
    
    private func calendarRow(_ event: CalendarEventEnvelope) -> some View {
        HStack(spacing: 12) {
            Text(formatCalendarEventRange(start: event.start, end: event.end))
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 98, alignment: .leading)

            HStack(spacing: 6) {
                Image(systemName: "calendar")
                    .font(.system(size: 12))
                Text(event.title)
                    .font(.subheadline)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "lock.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            .foregroundColor(calendarColor(for: event.category))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
            .background(calendarColor(for: event.category).opacity(0.1))
            .cornerRadius(8)

            Spacer()
        }
    }
    
    private func calendarColor(for category: CalendarEventCategory) -> Color {
        switch category {
        case .deepWork: return .blue
        case .meeting: return .indigo
        case .admin: return .orange
        case .learning: return .green
        case .exercise: return .pink
        case .recovery: return .mint
        case .familyPersonal, .childcare: return .teal
        case .commute: return .gray
        case .ignore, .unknown: return .secondary
        }
    }
    
    private func timelineRow(_ row: TimelineRow) -> some View {
        switch row.kind {
        case .calendar(let event):
            return AnyView(editableCalendarRow(event))
        case .activity(let activity):
            return AnyView(editableActivityRow(activity))
        case .focusBlock(let block):
            return AnyView(focusBlockRow(block))
        }
    }

    private func editableCalendarRow(_ event: CalendarEventEnvelope) -> some View {
        Button(action: {
            editingCalendarEvent = event
            HapticManager.shared.impact(style: .light)
        }) {
            calendarRow(event)
        }
        .buttonStyle(.plain)
    }

    private func focusBlockRow(_ block: FocusBlock) -> some View {
        let endTime = block.startTime.addingTimeInterval(block.duration)
        let startHour = Calendar.current.component(.hour, from: block.startTime)
        let startMinute = Calendar.current.component(.minute, from: block.startTime)
        let endHour = Calendar.current.component(.hour, from: endTime)
        let endMinute = Calendar.current.component(.minute, from: endTime)
        let timeRange = String(format: "%02d:%02d-%02d:%02d", startHour, startMinute, endHour, endMinute)

        return HStack(spacing: 12) {
            Text(timeRange)
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 98, alignment: .leading)

            HStack(spacing: 6) {
                Image(systemName: block.type.icon)
                    .font(.system(size: 12))
                Text(block.title)
                    .font(.subheadline)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }
            .foregroundColor(block.type.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
            .background(block.type.color.opacity(0.15))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(block.type.color.opacity(0.4), lineWidth: 1)
            )

            Spacer()
        }
    }

    private func editableActivityRow(_ activity: ResolvedActivity) -> some View {
        let isRemovable = activity.status == .locked || activity.status == .conflict || activity.status == .moved
        let onRemove: (() -> Void)? = isRemovable ? { skipActivityToday(activity) } : nil

        return Button(action: {
            editingActivity = activity
            HapticManager.shared.impact(style: .light)
        }) {
            activityRow(activity, onRemove: onRemove)
        }
        .buttonStyle(.plain)
    }

    private func skipActivityToday(_ activity: ResolvedActivity) {
        let registry = TodaySkipRegistry()
        registry.skip(activity.id, date: targetDate)
        HapticManager.shared.impact(style: .medium)
        planRefreshToken += 1
    }
    
    private func mergedTimelineRows(from plan: TodayComposedPlan) -> [TimelineRow] {
        var rows: [TimelineRow] = []
        rows.append(contentsOf: plan.calendarEvents.map { TimelineRow(kind: .calendar($0)) })
        // Show today's existing focus blocks explicitly — priority: calendar > focus blocks > template activities.
        rows.append(contentsOf: plan.todayFocusBlocks
            .filter { $0.status != .completed }
            .map { TimelineRow(kind: .focusBlock($0)) }
        )
        rows.append(contentsOf: plan.resolvedActivities.compactMap { activity in
            guard activity.status != .unscheduled, activity.resolvedStartMinute != nil else { return nil }
            return TimelineRow(kind: .activity(activity))
        })
        return rows.sorted { lhs, rhs in
            if lhs.startSortMinutes == rhs.startSortMinutes {
                // Priority at tie: calendar > focus block > template activity
                if case .calendar = lhs.kind { return true }
                if case .calendar = rhs.kind { return false }
                if case .focusBlock = lhs.kind, case .activity = rhs.kind { return true }
                if case .activity = lhs.kind, case .focusBlock = rhs.kind { return false }
            }
            return lhs.startSortMinutes < rhs.startSortMinutes
        }
    }
    
    private func formatCalendarEventRange(start: Date, end: Date) -> String {
        let startHour = Calendar.current.component(.hour, from: start)
        let startMinute = Calendar.current.component(.minute, from: start)
        let endHour = Calendar.current.component(.hour, from: end)
        let endMinute = Calendar.current.component(.minute, from: end)
        
        func format(_ hour: Int, _ minute: Int) -> String {
            return String(format: "%02d:%02d", hour, minute)
        }
        
        return "\(format(startHour, startMinute))-\(format(endHour, endMinute))"
    }
    
    private func scheduleRefresh() {
        refreshDebounceTask?.cancel()
        let task = DispatchWorkItem { refreshComposedPlan() }
        refreshDebounceTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: task)
    }

    private func refreshComposedPlan() {
        let events = isTomorrow ? calendarManager.fetchTomorrowEvents() : calendarManager.todayEvents
        let nowForCompose = isTomorrow ? Calendar.current.startOfDay(for: targetDate) : Date()
        cachedPlan = todayPlanComposer.compose(
            schedule: scheduleManager.optimizedSchedule,
            todayEvents: events,
            focusBlocks: focusBlockManager.focusBlocks,
            now: nowForCompose,
            targetDate: targetDate
        )
    }

    private var composedPlan: TodayComposedPlan {
        _ = planRefreshToken
        let events = isTomorrow ? calendarManager.fetchTomorrowEvents() : calendarManager.todayEvents
        let nowForCompose = isTomorrow ? Calendar.current.startOfDay(for: targetDate) : Date()
        return todayPlanComposer.compose(
            schedule: scheduleManager.optimizedSchedule,
            todayEvents: events,
            focusBlocks: focusBlockManager.focusBlocks,
            now: nowForCompose,
            targetDate: targetDate
        )
    }
    
    // MARK: - Action Buttons
    
    private var actionButtons: some View {
        HStack(spacing: 12) {
            // Apply to Today button
            Button(action: {
                let snapshot = cachedPlan ?? composedPlan
                snapshotPlanForSheet = snapshot
                HapticManager.shared.impact(style: .medium)
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "calendar.badge.plus")
                    Text(isTomorrow ? "Apply to Tomorrow" : "Apply to Today")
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
                HapticManager.shared.impact(style: .light)
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "hand.tap")
                    Text("Tap blocks to edit")
                }
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.blue)
                .frame(width: 160)
                .padding(.vertical, 12)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(10)
            }
            .disabled(true)
        }
    }
}

// MARK: - Derived Today Plan Models

private enum ResolvedActivityStatus {
    case scheduled
    case moved
    case unscheduled
    case locked
    case conflict  // Fixed activity whose preferred slot overlaps a calendar event or focus block
}

private enum ResolvedActivitySource {
    case template
    case pastTimeLock
    case calendarLock
    case focusBlockLock
}

private struct ResolvedActivity: Identifiable {
    let id: UUID
    let templateActivity: SavedOptimizedActivity
    let resolvedStartMinute: Int?
    let durationMinutes: Int
    let status: ResolvedActivityStatus
    let reason: String
    let source: ResolvedActivitySource
    let resolvedType: OnboardingActivityType?

    var displayName: String { resolvedType?.displayName ?? templateActivity.displayName }
    var icon: String { resolvedType?.icon ?? templateActivity.icon }
    var color: Color { resolvedType?.color ?? templateActivity.color }
    var focusBlockType: FocusBlockType? { resolvedType?.toFocusBlockType() ?? templateActivity.focusBlockType }
    var resolvedStartHour: Int? { resolvedStartMinute.map { $0 / 60 } }

    var displayTimeRange: String {
        guard let startMinute = resolvedStartMinute else { return "No available slot" }
        let endMinute = (startMinute + durationMinutes) % (24 * 60)

        func formatMinute(_ totalMinutes: Int) -> String {
            let hour = (totalMinutes / 60) % 24
            let minute = totalMinutes % 60
            return String(format: "%02d:%02d", hour, minute)
        }

        return "\(formatMinute(startMinute))-\(formatMinute(endMinute))"
    }
}

fileprivate struct TodayComposedPlan: Identifiable {
    let id = UUID()
    let resolvedActivities: [ResolvedActivity]
    let calendarEvents: [CalendarEventEnvelope]
    let todayFocusBlocks: [FocusBlock]
}

private enum TimelineRowKind {
    case calendar(CalendarEventEnvelope)
    case activity(ResolvedActivity)
    case focusBlock(FocusBlock)
}

private struct TimelineRow: Identifiable {
    let kind: TimelineRowKind
    
    var id: String {
        switch kind {
        case .calendar(let event):
            return "calendar-\(event.id)"
        case .activity(let activity):
            return "activity-\(activity.id.uuidString)"
        case .focusBlock(let block):
            return "focusblock-\(block.id.uuidString)"
        }
    }

    var startHour: Int {
        switch kind {
        case .calendar(let event):
            return Calendar.current.component(.hour, from: event.start)
        case .activity(let activity):
            return activity.resolvedStartHour ?? 99
        case .focusBlock(let block):
            return Calendar.current.component(.hour, from: block.startTime)
        }
    }

    var startSortMinutes: Int {
        switch kind {
        case .calendar(let event):
            let hour = Calendar.current.component(.hour, from: event.start)
            let minute = Calendar.current.component(.minute, from: event.start)
            return (hour * 60) + minute
        case .activity(let activity):
            return activity.resolvedStartMinute ?? (99 * 60)
        case .focusBlock(let block):
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let minute = Calendar.current.component(.minute, from: block.startTime)
            return (hour * 60) + minute
        }
    }
}

private enum CalendarEventCategory: String, Codable {
    case deepWork
    case meeting
    case admin
    case learning
    case exercise
    case recovery
    case familyPersonal
    case commute
    case childcare
    case ignore
    case unknown
}

private struct CalendarEventEnvelope: Identifiable {
    let id: String
    let eventId: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let calendarId: String
    let calendarTitle: String
    let sourceId: String
    let sourceTitle: String
    let isSubscribedLike: Bool
    let isHolidayLike: Bool
    let isIgnored: Bool
    let category: CalendarEventCategory
    let confidence: Double
    let reasons: [String]
}

private enum CalendarOverrideDecision: String, Codable {
    case include
    case ignore
}

private struct CalendarOverrideStore: Codable {
    var calendarDecisions: [String: CalendarOverrideDecision] = [:]
    var titlePatternDecisions: [String: CalendarOverrideDecision] = [:]
    var categoryDecisions: [CalendarEventCategory: CalendarOverrideDecision] = [:]
    /// User-assigned category remaps: exact title → category
    var titleCategoryOverrides: [String: CalendarEventCategory] = [:]
    /// User-assigned category remaps: calendarId → category
    var calendarCategoryOverrides: [String: CalendarEventCategory] = [:]
}

private struct CalendarOverrideRegistry {
    private static let key = "calendarOverrideRegistry.v1"
    
    private var store: CalendarOverrideStore
    
    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(CalendarOverrideStore.self, from: data) {
            self.store = decoded
        } else {
            self.store = CalendarOverrideStore()
        }
    }
    
    func decision(
        calendarId: String,
        title: String,
        category: CalendarEventCategory
    ) -> CalendarOverrideDecision? {
        if let calendarDecision = store.calendarDecisions[calendarId] {
            return calendarDecision
        }
        
        let lowerTitle = title.lowercased()
        for (pattern, decision) in store.titlePatternDecisions {
            if lowerTitle.contains(pattern.lowercased()) {
                return decision
            }
        }
        
        return store.categoryDecisions[category]
    }
    
    mutating func setCalendarDecision(_ decision: CalendarOverrideDecision?, for calendarId: String) {
        store.calendarDecisions[calendarId] = decision
        persist()
    }

    mutating func setTitlePatternDecision(_ decision: CalendarOverrideDecision?, pattern: String) {
        store.titlePatternDecisions[pattern] = decision
        persist()
    }

    mutating func setCategoryDecision(_ decision: CalendarOverrideDecision?, category: CalendarEventCategory) {
        store.categoryDecisions[category] = decision
        persist()
    }

    /// Set or clear a user-assigned category for a specific event title.
    mutating func setTitleCategoryOverride(_ category: CalendarEventCategory?, title: String) {
        store.titleCategoryOverrides[title] = category
        persist()
    }

    /// Set or clear a user-assigned category for all events from a calendar.
    mutating func setCalendarCategoryOverride(_ category: CalendarEventCategory?, calendarId: String) {
        store.calendarCategoryOverrides[calendarId] = category
        persist()
    }

    /// Returns a user-assigned category override if one exists for this event.
    func overriddenCategory(calendarId: String, title: String) -> CalendarEventCategory? {
        if let cat = store.titleCategoryOverrides[title] { return cat }
        return store.calendarCategoryOverrides[calendarId]
    }
    
    private func persist() {
        if let encoded = try? JSONEncoder().encode(store) {
            UserDefaults.standard.set(encoded, forKey: Self.key)
        }
    }
}

private struct TodayActivityOverride: Codable {
    let typeRawValue: String
    let startMinute: Int
    let durationMinutes: Int
    
    var type: OnboardingActivityType? {
        OnboardingActivityType(rawValue: typeRawValue)
    }
}

/// Persists activities the user has chosen to skip for a specific day.
private struct TodaySkipRegistry {
    private static let key = "todaySkipRegistry.v1"

    private func dateKey(for date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: date)
    }

    func isSkipped(_ id: UUID, date: Date) -> Bool {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let decoded = try? JSONDecoder().decode([String: [String]].self, from: data)
        else { return false }
        return decoded[dateKey(for: date)]?.contains(id.uuidString) ?? false
    }

    func skip(_ id: UUID, date: Date) {
        var map = load()
        let key = dateKey(for: date)
        var ids = Set(map[key] ?? [])
        ids.insert(id.uuidString)
        map[key] = Array(ids)
        save(map)
    }

    private func load() -> [String: [String]] {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let decoded = try? JSONDecoder().decode([String: [String]].self, from: data)
        else { return [:] }
        return decoded
    }

    private func save(_ map: [String: [String]]) {
        if let encoded = try? JSONEncoder().encode(map) {
            UserDefaults.standard.set(encoded, forKey: Self.key)
        }
    }
}

private struct TodayActivityOverrideRegistry {
    private static let key = "todayActivityOverrides.v1"
    
    private func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    func overrides(for date: Date) -> [String: TodayActivityOverride] {
        guard let data = UserDefaults.standard.data(forKey: Self.key),
              let decoded = try? JSONDecoder().decode([String: [String: TodayActivityOverride]].self, from: data)
        else { return [:] }
        return decoded[dateKey(for: date)] ?? [:]
    }
    
    func setOverride(activityId: UUID, date: Date, override: TodayActivityOverride) {
        var decoded: [String: [String: TodayActivityOverride]] = [:]
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let existing = try? JSONDecoder().decode([String: [String: TodayActivityOverride]].self, from: data) {
            decoded = existing
        }
        let keyForDate = dateKey(for: date)
        var map = decoded[keyForDate] ?? [:]
        map[activityId.uuidString] = override
        decoded[keyForDate] = map
        if let encoded = try? JSONEncoder().encode(decoded) {
            UserDefaults.standard.set(encoded, forKey: Self.key)
        }
    }
}

// MARK: - Today Plan Composer

private struct TodayPlanComposer {
    func compose(
        schedule: SavedOptimizedSchedule?,
        todayEvents: [EKEvent],
        focusBlocks: [FocusBlock],
        now: Date,
        targetDate: Date = Date()
    ) -> TodayComposedPlan {
        guard let schedule else {
            let cal = Calendar.current
            let todayBlocks = focusBlocks.filter { cal.isDate($0.startTime, inSameDayAs: targetDate) }
            return TodayComposedPlan(resolvedActivities: [], calendarEvents: [], todayFocusBlocks: todayBlocks)
        }

        let calendar = Calendar.current
        let todayFocusBlocks = focusBlocks.filter { calendar.isDate($0.startTime, inSameDayAs: targetDate) }
        let slotMinutes = 30
        let minutesPerDay = 24 * 60
        let slotsPerDay = minutesPerDay / slotMinutes
        let activityOverrides = TodayActivityOverrideRegistry().overrides(for: now)
        let earliestSchedulableMinute = roundUpToSlotBoundary(
            minuteOfDay(now, calendar: calendar),
            slotMinutes: slotMinutes
        )

        var lockedSources: [Int: Set<ResolvedActivitySource>] = [:]
        let overrideRegistry = CalendarOverrideRegistry()
        let skipRegistry = TodaySkipRegistry()

        // Lock past slots to avoid "today plan" suggesting already-missed slots.
        let earliestSlot = min(slotsPerDay, max(0, earliestSchedulableMinute / slotMinutes))
        if earliestSlot > 0 {
            for slot in 0..<earliestSlot {
                lockedSources[slot, default: []].insert(.pastTimeLock)
            }
        }

        let normalizedEvents = normalizeCalendarEvents(todayEvents, overrideRegistry: overrideRegistry)
        let visibleCalendarEvents = deduplicateVisibleEvents(
            normalizedEvents.filter { !$0.isIgnored && !$0.isAllDay }
        )

        // Calendar locks: include only non-ignored, time-specific commitments at 30-min precision.
        for event in visibleCalendarEvents {
            let startMinute = minuteOfDay(event.start, calendar: calendar)
            let endMinute = max(startMinute + slotMinutes, minuteOfDay(event.end, calendar: calendar))
            lockRange(
                startMinute: startMinute,
                durationMinutes: endMinute - startMinute,
                source: .calendarLock,
                lockMap: &lockedSources,
                slotMinutes: slotMinutes
            )
        }

        // Existing focus blocks lock the corresponding slots.
        for block in focusBlocks where calendar.isDate(block.startTime, inSameDayAs: targetDate) {
            let blockStartMinute = minuteOfDay(block.startTime, calendar: calendar)
            let durationMinutes = max(slotMinutes, Int(ceil(block.duration / 60)))
            lockRange(
                startMinute: blockStartMinute,
                durationMinutes: durationMinutes,
                source: .focusBlockLock,
                lockMap: &lockedSources,
                slotMinutes: slotMinutes
            )
        }

        var resolved: [ResolvedActivity] = []
        let orderedActivities = schedule.activities.sorted { lhs, rhs in
            if lhs.optimizedStartHour != rhs.optimizedStartHour {
                return lhs.optimizedStartHour < rhs.optimizedStartHour
            }
            let lhsOverride = activityOverrides[lhs.id.uuidString] != nil
            let rhsOverride = activityOverrides[rhs.id.uuidString] != nil
            let lhsType = activityOverrides[lhs.id.uuidString]?.type ?? lhs.type
            let rhsType = activityOverrides[rhs.id.uuidString]?.type ?? rhs.type
            let lhsHard = lhsOverride || lhsType == .recovery || lhsType?.isFixed == true
            let rhsHard = rhsOverride || rhsType == .recovery || rhsType?.isFixed == true
            if lhsHard != rhsHard { return lhsHard && !rhsHard }
            return activityPriority(lhsType) > activityPriority(rhsType)
        }

        // Pass 1: Place fixed/life-commitment/recovery activities at their preferred slot.
        // Priority order: calendar events > existing focus blocks > fixed template activities.
        // Fixed activities cannot be moved, but we detect and surface conflicts rather than silently overlapping.
        for activity in orderedActivities {
            guard !skipRegistry.isSkipped(activity.id, date: now) else { continue }
            let override = activityOverrides[activity.id.uuidString]
            let effectiveType = override?.type ?? activity.type
            let durationMinutes = max(slotMinutes, override?.durationMinutes ?? (activity.durationHours * 60))
            // Treat as hard-locked: explicit today-override, recovery, or life commitments (family/childcare/lunch/commute).
            // NOTE: activity.isFixed (optimizer template flag) is intentionally excluded — those activities must still yield to calendar events.
            let isHardLockedTemplate = override != nil || effectiveType == .recovery || effectiveType?.isFixed == true
            guard isHardLockedTemplate else { continue }

            let preferredStartMinute = override?.startMinute ?? (activity.optimizedStartHour * 60)
            let startMinute = max(0, min(minutesPerDay - slotMinutes, preferredStartMinute))

            // Check if this slot conflicts with a calendar event or existing focus block.
            let slotFree = isRangeFree(
                startMinute: startMinute,
                durationMinutes: durationMinutes,
                lockedSources: lockedSources,
                slotMinutes: slotMinutes
            )
            let conflictSource = slotFree ? nil : dominantConflictSource(
                startMinute: startMinute,
                durationMinutes: durationMinutes,
                lockedSources: lockedSources,
                slotMinutes: slotMinutes
            )

            let status: ResolvedActivityStatus = conflictSource != nil ? .conflict : .locked
            let resolvedReason: String = {
                if let src = conflictSource {
                    switch src {
                    case .calendarLock: return "Conflicts with calendar event"
                    case .focusBlockLock: return "Conflicts with existing focus block"
                    case .pastTimeLock: return "Time has already passed"
                    case .template: return "Conflicts with another fixed activity"
                    }
                }
                if override != nil { return "Edited for today" }
                if effectiveType?.isFixed == true { return "Fixed commitment" }
                if effectiveType == .recovery { return "Recovery block kept fixed" }
                return "Fixed template activity"
            }()

            resolved.append(
                ResolvedActivity(
                    id: activity.id,
                    templateActivity: activity,
                    resolvedStartMinute: startMinute,
                    durationMinutes: durationMinutes,
                    status: status,
                    reason: resolvedReason,
                    source: conflictSource ?? .template,
                    resolvedType: effectiveType
                )
            )
            // Lock the slot regardless of conflict — fixed activities hold their time.
            lockRange(
                startMinute: startMinute,
                durationMinutes: durationMinutes,
                source: .template,
                lockMap: &lockedSources,
                slotMinutes: slotMinutes
            )
        }

        // Pass 2: place flexible activities (anything not handled by Pass 1).
        for activity in orderedActivities {
            guard !skipRegistry.isSkipped(activity.id, date: now) else { continue }
            let override = activityOverrides[activity.id.uuidString]
            let effectiveType = override?.type ?? activity.type
            let durationMinutes = max(slotMinutes, override?.durationMinutes ?? (activity.durationHours * 60))
            let isHardLockedTemplate = override != nil || effectiveType == .recovery || effectiveType?.isFixed == true
            if isHardLockedTemplate { continue }

            let preferredStartMinute = override?.startMinute ?? (activity.optimizedStartHour * 60)
            let latestAllowedStartMinute = latestAllowedStartMinute(for: effectiveType, durationMinutes: durationMinutes)
            let preferredAvailable = isRangeFree(
                startMinute: preferredStartMinute,
                durationMinutes: durationMinutes,
                lockedSources: lockedSources,
                slotMinutes: slotMinutes
            )
            let preferredWithinLatestBound = latestAllowedStartMinute.map { preferredStartMinute <= $0 } ?? true
            let preferredNotPast = preferredStartMinute >= earliestSchedulableMinute

            if preferredAvailable && preferredNotPast && preferredWithinLatestBound {
                resolved.append(
                    ResolvedActivity(
                        id: activity.id,
                        templateActivity: activity,
                        resolvedStartMinute: preferredStartMinute,
                        durationMinutes: durationMinutes,
                        status: .scheduled,
                        reason: "Scheduled at template time",
                        source: .template,
                        resolvedType: effectiveType
                    )
                )
                lockRange(
                    startMinute: preferredStartMinute,
                    durationMinutes: durationMinutes,
                    source: .template,
                    lockMap: &lockedSources,
                    slotMinutes: slotMinutes
                )
                continue
            }

            let searchStartMinute = max(
                roundUpToSlotBoundary(preferredStartMinute, slotMinutes: slotMinutes),
                earliestSchedulableMinute
            )
            if let movedStartMinute = findFirstFreeStartMinute(
                fromMinute: searchStartMinute,
                durationMinutes: durationMinutes,
                lockedSources: lockedSources,
                latestStartMinute: latestAllowedStartMinute,
                slotMinutes: slotMinutes
            ) {
                let dominantSource = dominantConflictSource(
                    startMinute: preferredStartMinute,
                    durationMinutes: durationMinutes,
                    lockedSources: lockedSources,
                    slotMinutes: slotMinutes
                )

                resolved.append(
                    ResolvedActivity(
                        id: activity.id,
                        templateActivity: activity,
                        resolvedStartMinute: movedStartMinute,
                        durationMinutes: durationMinutes,
                        status: .moved,
                        reason: reason(for: dominantSource, moved: true),
                        source: dominantSource,
                        resolvedType: effectiveType
                    )
                )
                lockRange(
                    startMinute: movedStartMinute,
                    durationMinutes: durationMinutes,
                    source: .template,
                    lockMap: &lockedSources,
                    slotMinutes: slotMinutes
                )
            } else if durationMinutes > slotMinutes,
                      let truncatedStart = findFirstFreeStartMinute(
                          fromMinute: searchStartMinute,
                          durationMinutes: slotMinutes,
                          lockedSources: lockedSources,
                          latestStartMinute: latestAllowedStartMinute,
                          slotMinutes: slotMinutes
                      ) {
                // Fallback: schedule in the best available partial slot (truncated to fit).
                let available = maxContiguousDuration(
                    fromMinute: truncatedStart,
                    lockedSources: lockedSources,
                    slotMinutes: slotMinutes
                )
                let truncatedDuration = min(durationMinutes, available)
                let dominantSource = dominantConflictSource(
                    startMinute: preferredStartMinute,
                    durationMinutes: durationMinutes,
                    lockedSources: lockedSources,
                    slotMinutes: slotMinutes
                )
                resolved.append(
                    ResolvedActivity(
                        id: activity.id,
                        templateActivity: activity,
                        resolvedStartMinute: truncatedStart,
                        durationMinutes: truncatedDuration,
                        status: .moved,
                        reason: reason(for: dominantSource, moved: true),
                        source: dominantSource,
                        resolvedType: effectiveType
                    )
                )
                lockRange(
                    startMinute: truncatedStart,
                    durationMinutes: truncatedDuration,
                    source: .template,
                    lockMap: &lockedSources,
                    slotMinutes: slotMinutes
                )
            } else {
                let dominantSource = dominantConflictSource(
                    startMinute: preferredStartMinute,
                    durationMinutes: durationMinutes,
                    lockedSources: lockedSources,
                    slotMinutes: slotMinutes
                )

                resolved.append(
                    ResolvedActivity(
                        id: activity.id,
                        templateActivity: activity,
                        resolvedStartMinute: nil,
                        durationMinutes: durationMinutes,
                        status: .unscheduled,
                        reason: reason(for: dominantSource, moved: false),
                        source: dominantSource,
                        resolvedType: effectiveType
                    )
                )
            }
        }

        return TodayComposedPlan(
            resolvedActivities: resolved,
            calendarEvents: visibleCalendarEvents,
            todayFocusBlocks: todayFocusBlocks
        )
    }

    private func minuteOfDay(_ date: Date, calendar: Calendar) -> Int {
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        return max(0, min((24 * 60) - 1, (hour * 60) + minute))
    }

    private func roundUpToSlotBoundary(_ minute: Int, slotMinutes: Int) -> Int {
        let bounded = max(0, min(24 * 60, minute))
        let remainder = bounded % slotMinutes
        if remainder == 0 { return bounded }
        return min(24 * 60, bounded + (slotMinutes - remainder))
    }

    private func deduplicateVisibleEvents(_ events: [CalendarEventEnvelope]) -> [CalendarEventEnvelope] {
        var seen: Set<String> = []
        var deduped: [CalendarEventEnvelope] = []
        for event in events.sorted(by: { $0.start < $1.start }) {
            let key = "\(event.eventId)|\(event.start.timeIntervalSince1970)|\(event.end.timeIntervalSince1970)|\(event.title.lowercased())"
            if seen.contains(key) { continue }
            seen.insert(key)
            deduped.append(event)
        }
        return deduped
    }

    private func isRangeFree(
        startMinute: Int,
        durationMinutes: Int,
        lockedSources: [Int: Set<ResolvedActivitySource>],
        slotMinutes: Int
    ) -> Bool {
        guard durationMinutes > 0 else { return false }
        guard startMinute >= 0, startMinute + durationMinutes <= 24 * 60 else { return false }

        let startSlot = max(0, startMinute / slotMinutes)
        let endSlotExclusive = min(48, Int(ceil(Double(startMinute + durationMinutes) / Double(slotMinutes))))
        for slot in startSlot..<endSlotExclusive {
            if let sources = lockedSources[slot], !sources.isEmpty {
                return false
            }
        }
        return true
    }

    /// Returns the maximum contiguous free duration (in minutes, rounded to slotMinutes)
    /// starting from `startMinute`. Used to truncate activities that partially fit.
    private func maxContiguousDuration(
        fromMinute startMinute: Int,
        lockedSources: [Int: Set<ResolvedActivitySource>],
        slotMinutes: Int
    ) -> Int {
        let startSlot = startMinute / slotMinutes
        var duration = 0
        var slot = startSlot
        while slot < 48 {
            if let sources = lockedSources[slot], !sources.isEmpty { break }
            duration += slotMinutes
            slot += 1
        }
        return duration
    }

    private func findFirstFreeStartMinute(
        fromMinute startMinute: Int,
        durationMinutes: Int,
        lockedSources: [Int: Set<ResolvedActivitySource>],
        latestStartMinute: Int? = nil,
        slotMinutes: Int
    ) -> Int? {
        guard durationMinutes > 0 else { return nil }
        let normalizedStart = roundUpToSlotBoundary(startMinute, slotMinutes: slotMinutes)
        let lastStartMinute = (24 * 60) - durationMinutes
        let boundedLastStart = latestStartMinute.map { min(lastStartMinute, $0) } ?? lastStartMinute
        guard normalizedStart <= boundedLastStart else { return nil }

        var candidate = normalizedStart
        while candidate <= boundedLastStart {
            if isRangeFree(
                startMinute: candidate,
                durationMinutes: durationMinutes,
                lockedSources: lockedSources,
                slotMinutes: slotMinutes
            ) {
                return candidate
            }
            candidate += slotMinutes
        }
        return nil
    }

    private func latestAllowedStartMinute(for type: OnboardingActivityType?, durationMinutes: Int) -> Int? {
        switch type {
        case .deepWork:
            return max(0, (20 * 60) - durationMinutes)
        case .creative:
            return max(0, (21 * 60) - durationMinutes)
        case .learning:
            return max(0, (22 * 60) - durationMinutes)
        case .meeting, .admin:
            return max(0, (21 * 60) - durationMinutes)
        case .exercise:
            // Prevent very late exercise sessions.
            return max(0, (21 * 60) - durationMinutes)
        default:
            return nil
        }
    }

    private func activityPriority(_ type: OnboardingActivityType?) -> Int {
        switch type {
        case .familyTime, .childcare, .commute, .lunch:
            return 100
        case .recovery:
            return 90
        case .deepWork:
            return 80
        case .creative:
            return 70
        case .learning:
            return 60
        case .meeting:
            return 50
        case .admin:
            return 40
        case .exercise:
            return 30
        case nil:
            return 0
        }
    }

    private func lockRange(
        startMinute: Int,
        durationMinutes: Int,
        source: ResolvedActivitySource,
        lockMap: inout [Int: Set<ResolvedActivitySource>],
        slotMinutes: Int
    ) {
        guard durationMinutes > 0 else { return }
        guard startMinute >= 0, startMinute + durationMinutes <= 24 * 60 else { return }

        let startSlot = max(0, startMinute / slotMinutes)
        let endSlotExclusive = min(48, Int(ceil(Double(startMinute + durationMinutes) / Double(slotMinutes))))
        for slot in startSlot..<endSlotExclusive {
            lockMap[slot, default: []].insert(source)
        }
    }

    private func dominantConflictSource(
        startMinute: Int,
        durationMinutes: Int,
        lockedSources: [Int: Set<ResolvedActivitySource>],
        slotMinutes: Int
    ) -> ResolvedActivitySource {
        guard durationMinutes > 0 else { return .template }
        guard startMinute >= 0, startMinute + durationMinutes <= 24 * 60 else { return .pastTimeLock }

        var hasCalendar = false
        var hasFocus = false
        var hasPast = false

        let startSlot = max(0, startMinute / slotMinutes)
        let endSlotExclusive = min(48, Int(ceil(Double(startMinute + durationMinutes) / Double(slotMinutes))))
        for slot in startSlot..<endSlotExclusive {
            let sources = lockedSources[slot] ?? []
            if sources.contains(.calendarLock) { hasCalendar = true }
            if sources.contains(.focusBlockLock) { hasFocus = true }
            if sources.contains(.pastTimeLock) { hasPast = true }
        }

        if hasCalendar { return .calendarLock }
        if hasFocus { return .focusBlockLock }
        if hasPast { return .pastTimeLock }
        return .template
    }
    
    private func reason(for source: ResolvedActivitySource, moved: Bool) -> String {
        switch source {
        case .calendarLock:
            return moved ? "Moved due to calendar event" : "Blocked by calendar event"
        case .focusBlockLock:
            return moved ? "Moved due to existing focus block" : "Blocked by existing focus block"
        case .pastTimeLock:
            return moved ? "Moved because original time has passed" : "No slot left in remaining day"
        case .template:
            return moved ? "Moved to avoid conflict" : "No free time slot today"
        }
    }
    
    private func normalizeCalendarEvents(
        _ events: [EKEvent],
        overrideRegistry: CalendarOverrideRegistry
    ) -> [CalendarEventEnvelope] {
        events.map { event in
            let title = (event.title ?? "Untitled").trimmingCharacters(in: .whitespacesAndNewlines)
            let calendarId = event.calendar.calendarIdentifier
            let calendarTitle = event.calendar.title
            let sourceId = event.calendar.source.sourceIdentifier
            let sourceTitle = event.calendar.source.title
            
            let lowerTitle = title.lowercased()
            let lowerCalendarTitle = calendarTitle.lowercased()
            let lowerSourceTitle = sourceTitle.lowercased()
            
            let holidayKeywords = [
                "holiday", "public holiday", "bank holiday", "observed",
                "new year", "christmas", "thanksgiving", "easter"
            ]
            let subscriptionSignals = [
                "subscriptions", "subscribed", "holidays", "birthdays"
            ]
            
            let isHolidayLike = lowerTitle.containsAny(holidayKeywords) ||
                lowerCalendarTitle.containsAny(["holidays", "holiday"]) ||
                lowerSourceTitle.containsAny(["holiday"])
            
            let isSubscribedLike = lowerCalendarTitle.containsAny(subscriptionSignals) ||
                lowerSourceTitle.containsAny(subscriptionSignals)
            
            var category = deriveCategory(from: lowerTitle)

            var reasons: [String] = []
            if event.isAllDay { reasons.append("all-day event") }
            if isHolidayLike { reasons.append("holiday-like pattern") }
            if isSubscribedLike { reasons.append("subscription-like source/calendar") }

            // Apply user category override (takes precedence over rule-based derivation)
            let categoryOverride = overrideRegistry.overriddenCategory(calendarId: calendarId, title: title)
            if let cat = categoryOverride {
                category = cat
                reasons.append("user category: \(cat.rawValue)")
            }

            let overrideDecision = overrideRegistry.decision(
                calendarId: calendarId,
                title: title,
                category: category
            )

            let ignoredByRules = event.isAllDay || isHolidayLike || isSubscribedLike || title.hasPrefix("🎯")
            let isIgnored: Bool
            if let decision = overrideDecision {
                isIgnored = decision == .ignore
                reasons.append("user override: \(decision.rawValue)")
            } else if categoryOverride != nil {
                // User explicitly tagged this event — treat as included regardless of rules
                isIgnored = false
            } else {
                isIgnored = ignoredByRules
            }
            
            let confidence: Double = {
                if overrideDecision != nil { return 0.95 }
                if category != .unknown { return 0.8 }
                return 0.55
            }()
            
            return CalendarEventEnvelope(
                id: event.eventIdentifier ?? UUID().uuidString,
                eventId: event.eventIdentifier ?? UUID().uuidString,
                title: title.isEmpty ? "Untitled" : title,
                start: event.startDate,
                end: event.endDate,
                isAllDay: event.isAllDay,
                calendarId: calendarId,
                calendarTitle: calendarTitle,
                sourceId: sourceId,
                sourceTitle: sourceTitle,
                isSubscribedLike: isSubscribedLike,
                isHolidayLike: isHolidayLike,
                isIgnored: isIgnored,
                category: category,
                confidence: confidence,
                reasons: reasons
            )
        }
    }
    
    private func deriveCategory(from lowerTitle: String) -> CalendarEventCategory {
        if lowerTitle.containsAny(["deep work", "focus", "code", "coding", "build"]) { return .deepWork }
        if lowerTitle.containsAny(["meeting", "sync", "standup", "1:1", "call", "zoom"]) { return .meeting }
        if lowerTitle.containsAny(["email", "admin", "planning", "ops", "paperwork"]) { return .admin }
        if lowerTitle.containsAny(["learn", "study", "course", "reading", "lecture"]) { return .learning }
        if lowerTitle.containsAny(["gym", "workout", "run", "exercise", "training"]) { return .exercise }
        if lowerTitle.containsAny(["recover", "rest", "meditation", "breath", "nap"]) { return .recovery }
        if lowerTitle.containsAny(["family", "partner", "friends", "social"]) { return .familyPersonal }
        if lowerTitle.containsAny(["commute", "drive", "train", "travel"]) { return .commute }
        if lowerTitle.containsAny(["childcare", "daycare", "school pickup"]) { return .childcare }
        if lowerTitle.containsAny(["holiday", "public holiday"]) { return .ignore }
        return .unknown
    }
}

private extension String {
    func containsAny(_ terms: [String]) -> Bool {
        terms.contains { self.contains($0) }
    }
}

// MARK: - Calendar Event Override Sheet

private struct CalendarEventOverrideSheet: View {
    let event: CalendarEventEnvelope
    @Environment(\.dismiss) var dismiss
    @State private var registry = CalendarOverrideRegistry()

    private struct TagOption: Identifiable {
        let id: CalendarEventCategory
        let name: String
        let icon: String
        let color: Color
    }

    private let tagOptions: [TagOption] = [
        TagOption(id: .deepWork,      name: "Deep Work",      icon: "brain.head.profile", color: .blue),
        TagOption(id: .meeting,       name: "Meeting",        icon: "person.2.fill",      color: .indigo),
        TagOption(id: .admin,         name: "Admin",          icon: "doc.text.fill",      color: .orange),
        TagOption(id: .learning,      name: "Learning",       icon: "book.fill",          color: .green),
        TagOption(id: .exercise,      name: "Exercise",       icon: "figure.run",         color: .pink),
        TagOption(id: .recovery,      name: "Recovery",       icon: "leaf.fill",          color: .mint),
        TagOption(id: .familyPersonal,name: "Family/Personal",icon: "house.fill",         color: .teal),
        TagOption(id: .commute,       name: "Commute",        icon: "car.fill",           color: .gray),
        TagOption(id: .childcare,     name: "Childcare",      icon: "figure.and.child.holdinghands",  color: .pink),
    ]

    private var formattedTime: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return "\(fmt.string(from: event.start))–\(fmt.string(from: event.end))"
    }

    var body: some View {
        NavigationView {
            List {
                // Event info
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(event.title)
                            .font(.headline)
                        Text(formattedTime)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Text(event.calendarTitle)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                // Tag as
                Section("Tag as") {
                    ForEach(tagOptions) { option in
                        Button(action: {
                            registry.setTitleCategoryOverride(option.id, title: event.title)
                            dismiss()
                        }) {
                            HStack(spacing: 12) {
                                Image(systemName: option.icon)
                                    .foregroundColor(option.color)
                                    .frame(width: 20)
                                Text(option.name)
                                    .foregroundColor(.primary)
                                Spacer()
                                if event.category == option.id {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.secondary)
                                        .font(.system(size: 13, weight: .semibold))
                                }
                            }
                        }
                    }
                }

                // Ignore options
                Section("Ignore") {
                    Button(action: {
                        registry.setTitlePatternDecision(.ignore, pattern: event.title)
                        dismiss()
                    }) {
                        Label("Ignore \"\(event.title)\"", systemImage: "eye.slash")
                            .foregroundColor(.primary)
                    }
                    Button(action: {
                        registry.setCalendarDecision(.ignore, for: event.calendarId)
                        dismiss()
                    }) {
                        Label("Ignore all from \"\(event.calendarTitle)\"", systemImage: "calendar.badge.minus")
                            .foregroundColor(.primary)
                    }
                }
            }
            .navigationTitle("Edit Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Apply Template Sheet

/// Represents a template activity adjusted to an available time slot for today
struct SchedulableActivity: Identifiable {
    let id: UUID
    let templateActivity: SavedOptimizedActivity
    let resolvedType: OnboardingActivityType?
    let adjustedStartMinute: Int  // The actual minute offset it will be scheduled at today
    let durationMinutes: Int
    let isTimeShifted: Bool     // Whether it was moved from its template time

    var displayName: String { resolvedType?.displayName ?? templateActivity.displayName }
    var icon: String { resolvedType?.icon ?? templateActivity.icon }
    var color: Color { resolvedType?.color ?? templateActivity.color }
    var focusBlockType: FocusBlockType? { resolvedType?.toFocusBlockType() ?? templateActivity.focusBlockType }
    
    var formattedTimeRange: String {
        let endMinute = (adjustedStartMinute + durationMinutes) % (24 * 60)
        func formatMinute(_ totalMinutes: Int) -> String {
            let hour = (totalMinutes / 60) % 24
            let minute = totalMinutes % 60
            return String(format: "%02d:%02d", hour, minute)
        }
        return "\(formatMinute(adjustedStartMinute))-\(formatMinute(endMinute))"
    }
}

struct ApplyTemplateSheet: View {
    fileprivate let composedPlan: TodayComposedPlan
    @ObservedObject var focusBlockManager: FocusBlockManager
    var targetDate: Date = Date()
    @Environment(\.dismiss) var dismiss

    private var isTomorrow: Bool { Calendar.current.isDateInTomorrow(targetDate) }

    @State private var selectedActivities: Set<UUID> = []
    @State private var isApplying = false
    @State private var schedulableActivities: [SchedulableActivity] = []
    @State private var appliedSignatures: Set<String> = []

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header info
                VStack(spacing: 8) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 40))
                        .foregroundColor(.blue)
                    
                    Text(isTomorrow ? "Apply Template to Tomorrow" : "Apply Template to Today")
                        .font(.title2)
                        .fontWeight(.bold)

                    if isTomorrow {
                        Text("Showing all available activities for tomorrow")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        let currentHour = Calendar.current.component(.hour, from: Date())
                        let period = currentHour >= 12 ? "PM" : "AM"
                        let displayHour = currentHour == 0 ? 12 : (currentHour > 12 ? currentHour - 12 : currentHour)
                        Text("Showing available activities from \(displayHour) \(period) onwards")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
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

    /// Returns activities to show in the Apply sheet, using the already-composed plan snapshot
    /// from the main view to ensure times are identical. Filters: past, fixed life commitments,
    /// no focusBlockType, already-covered by focus blocks.
    private func buildSchedulableActivities() -> [SchedulableActivity] {
        let calendar = Calendar.current
        let currentMinuteOfDay: Int
        if calendar.isDateInToday(targetDate) {
            let now = Date()
            currentMinuteOfDay = (calendar.component(.hour, from: now) * 60) + calendar.component(.minute, from: now)
        } else {
            currentMinuteOfDay = 0 // All slots are future for tomorrow+
        }

        let result = composedPlan.resolvedActivities.compactMap { activity -> SchedulableActivity? in
            guard activity.status != .unscheduled else { return nil }
            guard activity.focusBlockType != nil else { return nil }
            let effectiveType = activity.resolvedType ?? activity.templateActivity.type
            guard let actType = effectiveType, !actType.isFixed else { return nil }
            guard let startMinute = activity.resolvedStartMinute else { return nil }
            guard startMinute >= currentMinuteOfDay else { return nil }
            guard !overlapsExistingFocusBlocks(startMinute: startMinute, durationMinutes: activity.durationMinutes) else { return nil }

            return SchedulableActivity(
                id: activity.id,
                templateActivity: activity.templateActivity,
                resolvedType: activity.resolvedType,
                adjustedStartMinute: startMinute,
                durationMinutes: activity.durationMinutes,
                isTimeShifted: activity.status == .moved
            )
        }.sorted { $0.adjustedStartMinute < $1.adjustedStartMinute }

        return result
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
                if activity.durationMinutes >= 60 {
                    Text("\(activity.durationMinutes / 60)h")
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
        let calendar = Calendar.current
        let now = Date()

        for activity in activitiesToCreate {
            guard let blockType = activity.focusBlockType else { continue }
            guard isValidFutureSlot(startMinute: activity.adjustedStartMinute, durationMinutes: activity.durationMinutes) else { continue }
            let signature = blockSignature(type: blockType, startMinute: activity.adjustedStartMinute, durationMinutes: activity.durationMinutes)
            guard !appliedSignatures.contains(signature) else {
                AppLogger.debug("  SKIP \(activity.displayName): duplicate signature '\(signature)'", category: .schedule)
                continue
            }
            guard !matchingBlockAlreadyExists(type: blockType, startMinute: activity.adjustedStartMinute, durationMinutes: activity.durationMinutes) else {
                AppLogger.debug("  SKIP \(activity.displayName): matchingBlockAlreadyExists at startMin=\(activity.adjustedStartMinute)", category: .schedule)
                continue
            }

            // Create start time anchored to targetDate using resolved minute precision
            var components = calendar.dateComponents([.year, .month, .day], from: targetDate)
            components.hour = activity.adjustedStartMinute / 60
            components.minute = activity.adjustedStartMinute % 60

            guard let startTime = calendar.date(from: components), startTime > now else { continue }
            
            // Duration in seconds
            let durationSeconds = TimeInterval(activity.durationMinutes * 60)
            
            // Get TCM phase for this time
            let tcmPhase = EnergyHelpers.getTCMPhase(for: activity.adjustedStartMinute / 60)
            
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
                appliedSignatures.insert(signature)
                AppLogger.info("📅 [SCHEDULE] Created focus block: \(blockType.rawValue) at \(activity.formattedTimeRange)\(activity.isTimeShifted ? " (shifted from \(activity.templateActivity.formattedTime))" : "")", category: .schedule)
            } catch {
                AppLogger.error("❌ [SCHEDULE] Failed to create focus block: \(error)", category: .schedule)
            }
        }
        
        HapticManager.shared.notification(type: .success)
        isApplying = false
        dismiss()
    }
    
    private func isValidFutureSlot(startMinute: Int, durationMinutes: Int) -> Bool {
        let calendar = Calendar.current
        let currentMinuteOfDay: Int
        if calendar.isDateInToday(targetDate) {
            let now = Date()
            currentMinuteOfDay = (calendar.component(.hour, from: now) * 60) + calendar.component(.minute, from: now)
        } else {
            currentMinuteOfDay = 0
        }
        guard startMinute >= currentMinuteOfDay else { return false }
        guard durationMinutes > 0 else { return false }
        guard startMinute + durationMinutes <= 24 * 60 else { return false }
        return !overlapsExistingFocusBlocks(startMinute: startMinute, durationMinutes: durationMinutes)
    }
    
    private func overlapsExistingFocusBlocks(startMinute: Int, durationMinutes: Int) -> Bool {
        let calendar = Calendar.current
        let candidateStart = startMinute
        let candidateEnd = startMinute + durationMinutes

        for block in focusBlockManager.focusBlocks {
            guard calendar.isDate(block.startTime, inSameDayAs: targetDate) else { continue }
            let blockStart = (calendar.component(.hour, from: block.startTime) * 60) + calendar.component(.minute, from: block.startTime)
            let blockDuration = max(1, Int(ceil(block.duration / 60)))
            let blockEnd = blockStart + blockDuration
            if candidateStart < blockEnd && blockStart < candidateEnd {
                return true
            }
        }
        return false
    }
    
    private func matchingBlockAlreadyExists(type: FocusBlockType, startMinute: Int, durationMinutes: Int) -> Bool {
        let calendar = Calendar.current
        for block in focusBlockManager.focusBlocks {
            guard calendar.isDate(block.startTime, inSameDayAs: targetDate) else { continue }
            guard block.type == type else { continue }
            let blockStart = (calendar.component(.hour, from: block.startTime) * 60) + calendar.component(.minute, from: block.startTime)
            let blockDuration = max(1, Int(ceil(block.duration / 60)))
            if blockStart == startMinute && blockDuration == durationMinutes {
                return true
            }
        }
        return false
    }
    
    private func blockSignature(type: FocusBlockType, startMinute: Int, durationMinutes: Int) -> String {
        "\(type.rawValue)|\(startMinute)|\(durationMinutes)"
    }
}

// MARK: - Edit Template Sheet

private struct InlineActivityEditorSheet: View {
    private let activity: ResolvedActivity
    private let targetDate: Date
    @ObservedObject var scheduleManager: OptimizedScheduleManager
    @Environment(\.dismiss) private var dismiss

    @State private var selectedType: OnboardingActivityType = .admin
    @State private var startMinute: Int = 9 * 60
    @State private var durationMinutes: Int = 60

    init(activity: ResolvedActivity, scheduleManager: OptimizedScheduleManager, targetDate: Date = Date()) {
        self.activity = activity
        self.targetDate = targetDate
        self._scheduleManager = ObservedObject(wrappedValue: scheduleManager)
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Block")
                        .font(.headline)
                    HStack(spacing: 8) {
                        Image(systemName: selectedType.icon)
                        Text(selectedType.displayName)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(selectedType.color)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(selectedType.color.opacity(0.08))
                .cornerRadius(12)
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Type")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Picker("Type", selection: $selectedType) {
                        ForEach(OnboardingActivityType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.gray.opacity(0.08))
                .cornerRadius(12)
                
                VStack(alignment: .leading, spacing: 12) {
                    Text("Start Time")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Picker("Start Time", selection: $startMinute) {
                        ForEach(Array(stride(from: 0, to: 24 * 60, by: 30)), id: \.self) { minute in
                            Text(String(format: "%02d:%02d", minute / 60, minute % 60)).tag(minute)
                        }
                    }
                    .pickerStyle(.menu)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.gray.opacity(0.08))
                .cornerRadius(12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Duration")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Stepper(value: $durationMinutes, in: 30...(12 * 60), step: 30) {
                        let h = durationMinutes / 60
                        let m = durationMinutes % 60
                        if h == 0 {
                            Text("30 min").font(.subheadline)
                        } else if m == 0 {
                            Text("\(h)h").font(.subheadline)
                        } else {
                            Text("\(h)h 30m").font(.subheadline)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.gray.opacity(0.08))
                .cornerRadius(12)
                
                Spacer()
                
                Button(action: saveChanges) {
                    Text("Save Changes")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.blue)
                        .cornerRadius(12)
                }
            }
            .padding(16)
            .navigationTitle("Edit Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .onAppear {
            selectedType = activity.resolvedType ?? activity.templateActivity.type ?? .admin
            let resolvedMinute = activity.resolvedStartMinute ?? (activity.templateActivity.optimizedStartHour * 60)
            // Round to nearest 30-min slot
            startMinute = (resolvedMinute / 30) * 30
            durationMinutes = max(30, (activity.durationMinutes / 30) * 30)
        }
    }
    
    private func saveChanges() {
        let overrideRegistry = TodayActivityOverrideRegistry()
        overrideRegistry.setOverride(
            activityId: activity.templateActivity.id,
            date: targetDate,
            override: TodayActivityOverride(
                typeRawValue: selectedType.rawValue,
                startMinute: startMinute,
                durationMinutes: max(30, durationMinutes)
            )
        )
        scheduleManager.objectWillChange.send()
        HapticManager.shared.notification(type: .success)
        dismiss()
    }
}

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
                        let isFixed = prevType.isFixed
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
            let isFixed = lastType.isFixed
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
