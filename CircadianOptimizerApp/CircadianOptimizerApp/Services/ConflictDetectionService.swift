import Foundation
import EventKit

// MARK: - Conflict Detection Protocol

/// Protocol for detecting scheduling conflicts
/// Enables testing and future alternative implementations
protocol ConflictDetectionProtocol {
    /// Check if a time slot has any conflicts (focus blocks or calendar events)
    func hasConflict(
        startTime: Date,
        duration: TimeInterval,
        excludingBlockId: UUID?,
        excludingEventIds: Set<String>
    ) -> Bool

    /// Get detailed conflict information for a time slot
    func detectConflicts(
        startTime: Date,
        duration: TimeInterval,
        excludingBlockId: UUID?,
        excludingEventIds: Set<String>
    ) -> ConflictResult
}

// MARK: - Conflict Result Model

/// Detailed conflict detection result
struct ConflictResult {
    let hasFocusBlockConflict: Bool
    let hasCalendarConflict: Bool
    let conflictingBlocks: [FocusBlock]
    let conflictingEvents: [EKEvent]

    var hasAnyConflict: Bool {
        return hasFocusBlockConflict || hasCalendarConflict
    }

    var conflictCount: Int {
        return conflictingBlocks.count + conflictingEvents.count
    }
}

// MARK: - Conflict Detection Service

/// Centralized conflict detection service - single source of truth
/// Consolidates 4 previous implementations:
/// - UnifiedSuggestionEngine.hasConflict
/// - FocusBlockManager.hasConflict
/// - OptimalScheduleEngine inline checks
/// - ConflictEvaluator.evaluate
///
/// **Edge Cases Handled:**
/// - Completed blocks don't occupy time slots
/// - Uses actualEndTime for blocks stopped early
/// - Cross-day conflict detection
/// - Exclusion by block ID (for updates)
/// - Exclusion by calendar event IDs (for synced blocks)
/// - Tomorrow's events properly fetched
class ConflictDetectionService: ConflictDetectionProtocol {

    private let focusBlockManager: FocusBlockManager
    private let calendarManager: CalendarManager
    
    // Phase 2: Cache for conflict detection results
    private var conflictCache: [String: (result: ConflictResult, timestamp: Date)] = [:]
    private let cacheValidityDuration: TimeInterval = 5.0 // 5 seconds cache
    private let cacheLock = NSLock()
    
    // Debouncing for same-second calls
    private var lastCallTime: Date?
    private var lastCallKey: String?
    private var pendingResult: ConflictResult?

    init(focusBlockManager: FocusBlockManager, calendarManager: CalendarManager) {
        self.focusBlockManager = focusBlockManager
        self.calendarManager = calendarManager
    }

    // MARK: - Public Interface

    /// Simple conflict check - returns true if ANY conflict exists
    func hasConflict(
        startTime: Date,
        duration: TimeInterval,
        excludingBlockId: UUID? = nil,
        excludingEventIds: Set<String> = []
    ) -> Bool {
        let result = detectConflicts(
            startTime: startTime,
            duration: duration,
            excludingBlockId: excludingBlockId,
            excludingEventIds: excludingEventIds
        )
        return result.hasAnyConflict
    }

    /// Detailed conflict detection with all conflicting items
    func detectConflicts(
        startTime: Date,
        duration: TimeInterval,
        excludingBlockId: UUID? = nil,
        excludingEventIds: Set<String> = []
    ) -> ConflictResult {
        
        // Create cache key
        let cacheKey = createCacheKey(
            startTime: startTime,
            duration: duration,
            excludingBlockId: excludingBlockId,
            excludingEventIds: excludingEventIds
        )
        
        // Check cache first
        cacheLock.lock()
        if let cached = conflictCache[cacheKey],
           Date().timeIntervalSince(cached.timestamp) < cacheValidityDuration {
            cacheLock.unlock()
            return cached.result
        }
        cacheLock.unlock()
        
        // Debounce: If same call within same second, return pending result
        let now = Date()
        if let lastTime = lastCallTime,
           let lastKey = lastCallKey,
           lastKey == cacheKey,
           now.timeIntervalSince(lastTime) < 1.0,
           let pending = pendingResult {
            return pending
        }

        let endTime = startTime.addingTimeInterval(duration)

        // 1. Check focus block conflicts
        let conflictingBlocks = detectFocusBlockConflicts(
            startTime: startTime,
            endTime: endTime,
            excludingBlockId: excludingBlockId
        )

        // 2. Check calendar conflicts
        let conflictingEvents = detectCalendarConflicts(
            startTime: startTime,
            endTime: endTime,
            excludingEventIds: excludingEventIds
        )

        let result = ConflictResult(
            hasFocusBlockConflict: !conflictingBlocks.isEmpty,
            hasCalendarConflict: !conflictingEvents.isEmpty,
            conflictingBlocks: conflictingBlocks,
            conflictingEvents: conflictingEvents
        )
        
        // Cache the result
        cacheLock.lock()
        conflictCache[cacheKey] = (result, now)
        
        // Clean old cache entries (keep last 50)
        if conflictCache.count > 50 {
            let sorted = conflictCache.sorted { $0.value.timestamp < $1.value.timestamp }
            for (key, _) in sorted.prefix(conflictCache.count - 50) {
                conflictCache.removeValue(forKey: key)
            }
        }
        cacheLock.unlock()
        
        // Update debounce tracking
        lastCallTime = now
        lastCallKey = cacheKey
        pendingResult = result

        return result
    }
    
    /// Create cache key from conflict detection parameters
    private func createCacheKey(
        startTime: Date,
        duration: TimeInterval,
        excludingBlockId: UUID?,
        excludingEventIds: Set<String>
    ) -> String {
        let roundedTime = Int(startTime.timeIntervalSince1970)
        let roundedDuration = Int(duration)
        let blockId = excludingBlockId?.uuidString ?? "nil"
        let eventIds = excludingEventIds.sorted().joined(separator: ",")
        return "\(roundedTime)-\(roundedDuration)-\(blockId)-\(eventIds)"
    }

    // MARK: - Focus Block Conflict Detection

    private func detectFocusBlockConflicts(
        startTime: Date,
        endTime: Date,
        excludingBlockId: UUID?
    ) -> [FocusBlock] {

        let conflictingBlocks = focusBlockManager.focusBlocks.filter { block in
            // Skip excluded block (e.g., when updating)
            if let excludingBlockId = excludingBlockId, block.id == excludingBlockId {
                return false
            }

            // Skip completed blocks - they don't occupy time slots anymore
            // This is critical for proper scheduling after a block is finished
            guard block.status != .completed else {
                return false
            }

            // Check if blocks are on same day OR span across days
            let calendar = Calendar.current
            let isSameDay = calendar.isDate(startTime, inSameDayAs: block.startTime)
            let spansDays = !calendar.isDate(startTime, inSameDayAs: block.actualEndTime) ||
                           !calendar.isDate(block.startTime, inSameDayAs: endTime)

            // Only check overlap for blocks on same day or spanning days
            guard isSameDay || spansDays else {
                return false
            }

            // Use actualEndTime to handle blocks stopped early correctly
            // This ensures we don't treat stopped blocks as occupying their full planned duration
            let blockEndTime = block.actualEndTime

            // Check for time overlap: blocks overlap if one starts before the other ends
            let overlapStart = max(startTime, block.startTime)
            let overlapEnd = min(endTime, blockEndTime)

            let hasOverlap = overlapStart < overlapEnd

            return hasOverlap
        }

        return conflictingBlocks
    }

    // MARK: - Calendar Conflict Detection

    private func detectCalendarConflicts(
        startTime: Date,
        endTime: Date,
        excludingEventIds: Set<String>
    ) -> [EKEvent] {

        let calendar = Calendar.current
        let isToday = calendar.isDateInToday(startTime)
        let isTomorrow = calendar.isDateInTomorrow(startTime)

        // Get relevant calendar events based on date
        let events: [EKEvent]
        if isToday {
            events = calendarManager.todayEvents
        } else if isTomorrow {
            events = calendarManager.fetchTomorrowEvents()
        } else {
            // For dates beyond tomorrow, we don't have cached events
            // Could extend to fetch arbitrary date ranges in the future
            return []
        }

        // Filter for conflicting events
        let conflictingEvents = events.filter { event in
            // Skip excluded event IDs (e.g., the event created for this focus block)
            if excludingEventIds.contains(event.eventIdentifier) {
                return false
            }

            // Skip all-day events - they don't block specific time slots
            guard !event.isAllDay else {
                return false
            }

            // Check for time overlap
            guard let eventStart = event.startDate, let eventEnd = event.endDate else {
                return false
            }

            let hasOverlap = eventStart < endTime && eventEnd > startTime

            return hasOverlap
        }

        return conflictingEvents
    }

    // MARK: - Convenience Methods

    /// Check if a specific hour has conflicts (for hourly scheduling)
    func hasHourConflict(hour: Int, on date: Date, excludingBlockId: UUID? = nil) -> Bool {
        guard let hourStart = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: date) else {
            return false
        }

        return hasConflict(
            startTime: hourStart,
            duration: 3600, // 1 hour
            excludingBlockId: excludingBlockId,
            excludingEventIds: []
        )
    }

    /// Find next available time slot after a given date
    func findNextAvailableSlot(
        after startDate: Date,
        duration: TimeInterval,
        maxSearchHours: Int = 12
    ) -> Date? {

        let calendar = Calendar.current
        var candidate = startDate
        let searchEndDate = calendar.date(byAdding: .hour, value: maxSearchHours, to: startDate) ?? startDate

        // Search in 15-minute increments
        while candidate < searchEndDate {
            if !hasConflict(startTime: candidate, duration: duration) {
                return candidate
            }

            candidate = calendar.date(byAdding: .minute, value: 15, to: candidate) ?? candidate
        }

        return nil // No available slot found
    }
}

// MARK: - Calendar Extension for Tomorrow Check

private extension Calendar {
    func isDateInTomorrow(_ date: Date) -> Bool {
        guard let tomorrow = self.date(byAdding: .day, value: 1, to: Date()) else {
            return false
        }
        return self.isDate(date, inSameDayAs: tomorrow)
    }
}
