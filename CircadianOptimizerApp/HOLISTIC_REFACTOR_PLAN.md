# 🏗️ Holistic Refactor Plan - Focus Block Creation Flow
**Date**: January 15, 2025
**Status**: APPROVED - Ready for Implementation
**Priority**: CRITICAL - Systematic refactor to eliminate architectural anti-patterns

---

## 📋 Executive Summary

### Current Architectural Anti-Patterns

1. **Duplicate Logic Scattered Across Components**
   - Conflict detection duplicated in `UnifiedSuggestionEngine`, `FocusBlockManager`, `SmartFocusBlockCreator`
   - Energy scoring duplicated with hardcoded vs calculated values
   - Context detection duplicated in multiple views

2. **Static Data Causing Staleness**
   - `SmartFocusBlockCreator.config` is immutable (`let`), never updates after block completion/deletion
   - Causes system to use outdated context (e.g., still thinks active block exists after completion)

3. **Incomplete Abstraction**
   - Calendar event exclusion logic partially implemented
   - Active block's calendar events not excluded in `UnifiedSuggestionEngine`
   - Missing unified error handling and validation

### Proposed Solution: Services Layer Architecture

**5 Core Services as Single Sources of Truth:**

```
Services Layer:
├── ConflictDetectionService (conflict logic, exclusions)
├── EnergyScoringService (unified energy calculations)
├── ContextProviderService (reactive context awareness)
├── ErrorHandlingService (user-friendly messages)
└── ValidationService (input sanitization, data validation)
```

**Benefits:**
- ✅ Single source of truth for each concern
- ✅ Reactive updates via `@Published` properties
- ✅ Eliminates duplicate logic
- ✅ Systematic error handling
- ✅ Testable, maintainable architecture

---

## 🎯 Phase 1: Foundation Services (IMMEDIATE)

### 1.1 ConflictDetectionService.swift

**Purpose**: Single source of truth for all conflict detection logic

**Location**: `CircadianOptimizerApp/Services/ConflictDetectionService.swift`

#### Complete Interface Definition

```swift
import Foundation
import EventKit
import Combine

class ConflictDetectionService: ObservableObject {
    // MARK: - Singleton
    static let shared = ConflictDetectionService()

    // MARK: - Dependencies
    private let calendarManager: CalendarManager
    private let focusBlockManager: FocusBlockManager

    // MARK: - Published State (for reactive UI updates)
    @Published private(set) var lastConflictCheck: Date?
    @Published private(set) var conflictDetails: ConflictDetails?

    // MARK: - Initialization
    private init(
        calendarManager: CalendarManager = .shared,
        focusBlockManager: FocusBlockManager = .shared
    ) {
        self.calendarManager = calendarManager
        self.focusBlockManager = focusBlockManager
    }

    // MARK: - Public Methods

    /// Unified conflict detection with comprehensive exclusion logic
    /// - Parameters:
    ///   - startTime: Proposed focus block start time
    ///   - duration: Proposed duration in seconds
    ///   - excludingBlockId: Focus block ID to exclude (for editing)
    ///   - context: Creation context for additional exclusion rules
    /// - Returns: Conflict result with detailed information
    func checkConflict(
        startTime: Date,
        duration: TimeInterval,
        excludingBlockId: UUID? = nil,
        context: FocusBlockCreationContext? = nil
    ) -> ConflictResult

    /// Get detailed conflict information for user display
    /// - Returns: Human-readable conflict description with resolution suggestions
    func getConflictDescription() -> String?

    /// Check if specific time slot is available
    /// - Parameters:
    ///   - startTime: Start time to check
    ///   - duration: Duration to check
    ///   - excludingBlockId: Optional block ID to exclude
    /// - Returns: Boolean indicating availability
    func isTimeSlotAvailable(
        startTime: Date,
        duration: TimeInterval,
        excludingBlockId: UUID? = nil
    ) -> Bool
}

// MARK: - Supporting Types

struct ConflictResult {
    let hasConflict: Bool
    let conflictType: ConflictType?
    let conflictingEvents: [ConflictingEvent]
    let resolutionSuggestions: [String]
}

enum ConflictType {
    case focusBlock(id: UUID, title: String)
    case calendarEvent(eventId: String, title: String)
    case both
}

struct ConflictingEvent {
    let id: String
    let title: String
    let startTime: Date
    let endTime: Date
    let source: EventSource
}

enum EventSource {
    case focusBlock
    case calendar
}

struct ConflictDetails {
    let checkTime: Date
    let proposedSlot: TimeInterval
    let conflicts: [ConflictingEvent]
}

enum FocusBlockCreationContext {
    case hasActiveBlock(id: UUID, calendarEventIds: Set<String>)
    case planningMode(date: Date)
    case noActiveBlock
    case editing(id: UUID, title: String)
}
```

#### Implementation Algorithm

```swift
// ALGORITHM: Unified Conflict Detection
func checkConflict(...) -> ConflictResult {
    // Step 1: Initialize result containers
    var conflictingEvents: [ConflictingEvent] = []
    var resolutionSuggestions: [String] = []

    // Step 2: Build exclusion set based on context
    var excludedFocusBlockIds: Set<UUID> = []
    var excludedCalendarEventIds: Set<String> = []
    var editingTitle: String? = nil

    // Handle different contexts
    switch context {
    case .hasActiveBlock(let id, let eventIds):
        excludedFocusBlockIds.insert(id)
        excludedCalendarEventIds.formUnion(eventIds)

    case .editing(let id, let title):
        excludedFocusBlockIds.insert(id)
        editingTitle = title
        if let eventId = focusBlockManager.focusBlocks.first(where: { $0.id == id })?.eventIdentifier {
            excludedCalendarEventIds.insert(eventId)
        }

    case .planningMode, .noActiveBlock:
        break
    }

    if let excludingBlockId = excludingBlockId {
        excludedFocusBlockIds.insert(excludingBlockId)
    }

    // Step 3: Check focus block conflicts
    let endTime = startTime.addingTimeInterval(duration)
    for block in focusBlockManager.focusBlocks {
        // Skip excluded blocks
        guard !excludedFocusBlockIds.contains(block.id) else { continue }

        // Check overlap
        let blockEnd = block.startTime.addingTimeInterval(block.duration)
        if max(startTime, block.startTime) < min(endTime, blockEnd) {
            conflictingEvents.append(ConflictingEvent(
                id: block.id.uuidString,
                title: block.title,
                startTime: block.startTime,
                endTime: blockEnd,
                source: .focusBlock
            ))
        }
    }

    // Step 4: Check calendar conflicts with enhanced exclusion
    guard calendarManager.authorizationStatus == .fullAccess ||
          calendarManager.authorizationStatus == .authorized else {
        // No calendar access - skip calendar checks
        return buildResult(conflicts: conflictingEvents, suggestions: &resolutionSuggestions)
    }

    let predicate = calendarManager.eventStore.predicateForEvents(
        withStart: startTime,
        end: endTime,
        calendars: nil
    )
    let calendarEvents = calendarManager.eventStore.events(matching: predicate)

    for event in calendarEvents {
        // Skip excluded calendar events
        if let eventId = event.eventIdentifier, excludedCalendarEventIds.contains(eventId) {
            continue
        }

        // Skip all-day events
        guard !event.isAllDay else { continue }

        // Skip duplicate focus block events (title/time matching)
        if let editingTitle = editingTitle,
           let eventTitle = event.title,
           eventTitle.hasPrefix("🎯"),
           eventTitle.contains(editingTitle),
           let eventStart = event.startDate,
           let eventEnd = event.endDate,
           abs(eventStart.timeIntervalSince(startTime)) < 1.0,
           abs(eventEnd.timeIntervalSince(endTime)) < 1.0 {
            continue
        }

        // Check overlap
        guard let eventStart = event.startDate, let eventEnd = event.endDate else { continue }
        if max(startTime, eventStart) < min(endTime, eventEnd) {
            conflictingEvents.append(ConflictingEvent(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title ?? "Unknown Event",
                startTime: eventStart,
                endTime: eventEnd,
                source: .calendar
            ))
        }
    }

    // Step 5: Generate resolution suggestions
    if !conflictingEvents.isEmpty {
        resolutionSuggestions = generateResolutionSuggestions(
            for: conflictingEvents,
            proposedStart: startTime,
            proposedDuration: duration
        )
    }

    // Step 6: Update published state
    DispatchQueue.main.async {
        self.lastConflictCheck = Date()
        self.conflictDetails = ConflictDetails(
            checkTime: Date(),
            proposedSlot: duration,
            conflicts: conflictingEvents
        )
    }

    return buildResult(conflicts: conflictingEvents, suggestions: &resolutionSuggestions)
}

// Helper: Generate resolution suggestions
private func generateResolutionSuggestions(
    for conflicts: [ConflictingEvent],
    proposedStart: Date,
    proposedDuration: TimeInterval
) -> [String] {
    var suggestions: [String] = []

    // Find earliest conflict end time
    if let earliestEnd = conflicts.map({ $0.endTime }).min() {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        suggestions.append("Try starting at \(formatter.string(from: earliestEnd))")
    }

    // Check if shortening duration would help
    let focusBlockConflicts = conflicts.filter { $0.source == .focusBlock }
    if !focusBlockConflicts.isEmpty {
        suggestions.append("Edit or delete conflicting focus block")
    }

    let calendarConflicts = conflicts.filter { $0.source == .calendar }
    if !calendarConflicts.isEmpty {
        suggestions.append("Move or cancel calendar event")
    }

    return suggestions
}
```

#### Integration Pattern

**Before (SmartFocusBlockCreator.swift)**:
```swift
// Duplicate conflict logic
let hasConflict = focusBlockManager.hasConflict(
    startTime: selectedStartTime,
    duration: selectedDuration,
    excludingId: existingBlockToEdit?.id
)
```

**After (Using Service)**:
```swift
// Unified service call
let conflictResult = ConflictDetectionService.shared.checkConflict(
    startTime: selectedStartTime,
    duration: selectedDuration,
    excludingBlockId: existingBlockToEdit?.id,
    context: config.context
)

if conflictResult.hasConflict {
    // Show conflict UI with suggestions
    showConflictAlert(
        message: ConflictDetectionService.shared.getConflictDescription() ?? "Time slot unavailable",
        suggestions: conflictResult.resolutionSuggestions
    )
}
```

---

### 1.2 EnergyScoringService.swift

**Purpose**: Unified energy score calculations (no more hardcoded values)

**Location**: `CircadianOptimizerApp/Services/EnergyScoringService.swift`

#### Complete Interface Definition

```swift
import Foundation
import Combine

class EnergyScoringService: ObservableObject {
    // MARK: - Singleton
    static let shared = EnergyScoringService()

    // MARK: - Dependencies
    private let focusBlockManager: FocusBlockManager

    // MARK: - Published State
    @Published private(set) var cachedScores: [String: EnergyScore] = [:]

    // MARK: - Cache Configuration
    private let cacheValidityDuration: TimeInterval = 60 // 1 minute

    // MARK: - Initialization
    private init(focusBlockManager: FocusBlockManager = .shared) {
        self.focusBlockManager = focusBlockManager
    }

    // MARK: - Public Methods

    /// Calculate energy score for activity at specific time
    /// - Parameters:
    ///   - activityType: Type of activity (work, creative, etc.)
    ///   - time: When the activity will occur
    ///   - mode: Calculation mode (TCM or Smart)
    ///   - useCache: Whether to use cached value if available
    /// - Returns: Energy score with metadata
    func calculateEnergyScore(
        for activityType: FocusBlockManager.FocusBlockType,
        at time: Date,
        mode: EnergyCalculationMode,
        useCache: Bool = true
    ) -> EnergyScore

    /// Get energy level (1-6) for specific time
    /// - Parameters:
    ///   - time: Time to check
    ///   - mode: Calculation mode
    /// - Returns: Energy level integer
    func getEnergyLevel(at time: Date, mode: EnergyCalculationMode) -> Int

    /// Get color representation for energy level
    /// - Parameter level: Energy level (1-6)
    /// - Returns: SwiftUI Color
    func getEnergyColor(for level: Int) -> Color

    /// Clear cache (call when user updates preferences)
    func invalidateCache()
}

// MARK: - Supporting Types

struct EnergyScore {
    let score: Double // 0.0 to 1.0
    let level: Int // 1 to 6
    let calculationTime: Date
    let mode: EnergyCalculationMode
    let metadata: EnergyScoreMetadata
}

struct EnergyScoreMetadata {
    let tcmPhase: String
    let optimalActivities: [String]
    let recommendation: String
}

enum EnergyCalculationMode {
    case tcm // Traditional Chinese Medicine
    case smart // Smart mode with learning
    case hybrid // Combination of both
}
```

#### Implementation Algorithm

```swift
// ALGORITHM: Unified Energy Score Calculation
func calculateEnergyScore(
    for activityType: FocusBlockManager.FocusBlockType,
    at time: Date,
    mode: EnergyCalculationMode,
    useCache: Bool = true
) -> EnergyScore {

    // Step 1: Check cache
    let cacheKey = "\(activityType.rawValue)_\(time.timeIntervalSince1970)_\(mode)"
    if useCache,
       let cached = cachedScores[cacheKey],
       Date().timeIntervalSince(cached.calculationTime) < cacheValidityDuration {
        return cached
    }

    // Step 2: Calculate based on mode
    let score: Double
    let level: Int
    let tcmPhase: String

    switch mode {
    case .tcm:
        (score, level, tcmPhase) = calculateTCMScore(for: activityType, at: time)

    case .smart:
        (score, level, tcmPhase) = calculateSmartScore(for: activityType, at: time)

    case .hybrid:
        let tcmResult = calculateTCMScore(for: activityType, at: time)
        let smartResult = calculateSmartScore(for: activityType, at: time)
        // Weighted average: 60% smart, 40% TCM
        score = (smartResult.0 * 0.6) + (tcmResult.0 * 0.4)
        level = Int((Double(smartResult.1) * 0.6) + (Double(tcmResult.1) * 0.4))
        tcmPhase = tcmResult.2
    }

    // Step 3: Generate metadata
    let metadata = EnergyScoreMetadata(
        tcmPhase: tcmPhase,
        optimalActivities: getOptimalActivities(for: tcmPhase),
        recommendation: generateRecommendation(score: score, activityType: activityType)
    )

    // Step 4: Create result
    let result = EnergyScore(
        score: score,
        level: level,
        calculationTime: Date(),
        mode: mode,
        metadata: metadata
    )

    // Step 5: Cache result
    cachedScores[cacheKey] = result

    return result
}

// TCM calculation
private func calculateTCMScore(
    for activityType: FocusBlockManager.FocusBlockType,
    at time: Date
) -> (score: Double, level: Int, phase: String) {
    let calendar = Calendar.current
    let hour = calendar.component(.hour, from: time)

    // Get TCM phase and base energy
    let tcmPhase = getTCMPhase(for: hour)
    let baseEnergy = getTCMBaseEnergy(for: tcmPhase)

    // Adjust for activity type
    let activityMultiplier = getTCMActivityMultiplier(phase: tcmPhase, activity: activityType)
    let score = baseEnergy * activityMultiplier
    let level = energyScoreToLevel(score)

    return (score, level, tcmPhase)
}

// Smart mode calculation (uses user feedback)
private func calculateSmartScore(
    for activityType: FocusBlockManager.FocusBlockType,
    at time: Date
) -> (score: Double, level: Int, phase: String) {
    // Use FocusBlockManager's existing getUserActivityEnergyScore
    let score = focusBlockManager.getUserActivityEnergyScore(
        for: activityType,
        at: time,
        energyDisplayMode: true
    )

    let level = energyScoreToLevel(score)
    let tcmPhase = getTCMPhase(for: Calendar.current.component(.hour, from: time))

    return (score, level, tcmPhase)
}

// Convert score (0.0-1.0) to level (1-6)
private func energyScoreToLevel(_ score: Double) -> Int {
    switch score {
    case 0.9...1.0: return 6
    case 0.75..<0.9: return 5
    case 0.6..<0.75: return 4
    case 0.4..<0.6: return 3
    case 0.2..<0.4: return 2
    default: return 1
    }
}
```

#### Integration Pattern

**Before (Multiple locations with different logic)**:
```swift
// SmartFocusBlockCreator - hardcoded
let energyScore = 100.0 // ❌ Hardcoded

// ScheduleView - calculated
let energyScore = focusBlockManager.getUserActivityEnergyScore(...) // ✅ Calculated
```

**After (Single source of truth)**:
```swift
// All locations use unified service
let energyResult = EnergyScoringService.shared.calculateEnergyScore(
    for: .work,
    at: suggestedTime,
    mode: energyDisplayMode ? .smart : .tcm
)

// Display with consistent formatting
Text("\(Int(energyResult.score * 100))% Energy")
Circle()
    .fill(EnergyScoringService.shared.getEnergyColor(for: energyResult.level))
```

---

### 1.3 ContextProviderService.swift

**Purpose**: Reactive context awareness (replaces static config)

**Location**: `CircadianOptimizerApp/Services/ContextProviderService.swift`

#### Complete Interface Definition

```swift
import Foundation
import Combine
import SwiftUI

class ContextProviderService: ObservableObject {
    // MARK: - Singleton
    static let shared = ContextProviderService()

    // MARK: - Dependencies
    private let focusBlockManager: FocusBlockManager
    private let calendarManager: CalendarManager

    // MARK: - Published State (AUTO-UPDATES!)
    @Published private(set) var currentContext: FocusBlockCreationContext
    @Published private(set) var nextAvailableSlot: Date?
    @Published private(set) var activeBlock: FocusBlockManager.FocusBlock?
    @Published private(set) var isOutsideWakeWindow: Bool = false

    // MARK: - Private State
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization
    private init(
        focusBlockManager: FocusBlockManager = .shared,
        calendarManager: CalendarManager = .shared
    ) {
        self.focusBlockManager = focusBlockManager
        self.calendarManager = calendarManager

        // Initialize context
        self.currentContext = .noActiveBlock

        // Set up reactive updates
        setupReactiveUpdates()
    }

    // MARK: - Public Methods

    /// Get current creation context (always up-to-date)
    func getContext() -> FocusBlockCreationContext {
        return currentContext
    }

    /// Get next available time slot with conflict detection
    /// - Parameters:
    ///   - after: Starting point for search (default: now)
    ///   - duration: Required duration
    ///   - maxLookAhead: Max hours to search ahead
    /// - Returns: Next available slot or nil
    func findNextAvailableSlot(
        after: Date = Date(),
        duration: TimeInterval = 3600,
        maxLookAhead: Int = 8
    ) -> Date?

    /// Force context refresh (call after manual state changes)
    func refreshContext()

    /// Check if time is outside wake/sleep window
    func isOutsideWakeWindow(at time: Date = Date()) -> Bool
}

// MARK: - Private Methods

extension ContextProviderService {

    private func setupReactiveUpdates() {
        // Listen to focus block changes
        NotificationCenter.default.publisher(for: NSNotification.Name("FocusBlocksChanged"))
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateContext()
            }
            .store(in: &cancellables)

        // Listen to calendar changes
        NotificationCenter.default.publisher(for: NSNotification.Name("CalendarEventsChanged"))
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateContext()
            }
            .store(in: &cancellables)

        // Update every minute to handle time-based context changes
        Timer.publish(every: 60, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateContext()
            }
            .store(in: &cancellables)

        // Initial update
        updateContext()
    }

    private func updateContext() {
        let now = Date()

        // Check for active block
        if let active = focusBlockManager.focusBlocks.first(where: { block in
            block.startTime <= now &&
            block.startTime.addingTimeInterval(block.duration) > now &&
            block.completionStatus != .completed
        }) {
            // Active block exists
            let calendarEventIds = Set([active.eventIdentifier].compactMap { $0 })
            currentContext = .hasActiveBlock(id: active.id, calendarEventIds: calendarEventIds)
            activeBlock = active
        } else {
            // No active block
            currentContext = .noActiveBlock
            activeBlock = nil
        }

        // Update next available slot
        nextAvailableSlot = findNextAvailableSlot()

        // Update wake window status
        isOutsideWakeWindow = isOutsideWakeWindow(at: now)

        AppLogger.debug("[CONTEXT] Updated: \(currentContext)", category: .schedule)
    }
}
```

#### Implementation Algorithm

```swift
// ALGORITHM: Find Next Available Slot with Conflict Detection
func findNextAvailableSlot(
    after: Date = Date(),
    duration: TimeInterval = 3600,
    maxLookAhead: Int = 8
) -> Date? {

    let calendar = Calendar.current
    var searchTime = after

    // Step 1: Round up to next hour
    let minute = calendar.component(.minute, from: searchTime)
    if minute > 0 {
        searchTime = calendar.date(byAdding: .hour, value: 1, to: searchTime) ?? searchTime
        searchTime = calendar.date(bySetting: .minute, value: 0, of: searchTime) ?? searchTime
    }

    // Step 2: Search for available slot
    for hourOffset in 0..<maxLookAhead {
        guard let candidateTime = calendar.date(byAdding: .hour, value: hourOffset, to: searchTime) else {
            continue
        }

        let hour = calendar.component(.hour, from: candidateTime)

        // Skip hours outside wake window
        if isOutsideWakeWindow(at: candidateTime) {
            continue
        }

        // Step 3: Check conflicts using ConflictDetectionService
        let conflictResult = ConflictDetectionService.shared.checkConflict(
            startTime: candidateTime,
            duration: duration,
            excludingBlockId: nil,
            context: currentContext
        )

        // Step 4: Return first available slot
        if !conflictResult.hasConflict {
            AppLogger.debug("[CONTEXT] Found available slot at \(candidateTime)", category: .schedule)
            return candidateTime
        }
    }

    AppLogger.warning("[CONTEXT] No available slots found in next \(maxLookAhead) hours", category: .schedule)
    return nil
}

// Check wake window
func isOutsideWakeWindow(at time: Date = Date()) -> Bool {
    let calendar = Calendar.current
    let currentHour = calendar.component(.hour, from: time)

    let wakeTime = UserPreferencesManager.shared.wakeTime
    let sleepTime = UserPreferencesManager.shared.sleepTime
    let wakeHour = calendar.component(.hour, from: wakeTime)
    let sleepHour = calendar.component(.hour, from: sleepTime)

    let isWithinWakeWindow: Bool
    if sleepHour > wakeHour {
        // Normal case: wake at 7am, sleep at 11pm
        isWithinWakeWindow = currentHour >= wakeHour && currentHour < sleepHour
    } else {
        // Crosses midnight: wake at 7am, sleep at 2am
        isWithinWakeWindow = currentHour >= wakeHour || currentHour < sleepHour
    }

    return !isWithinWakeWindow
}
```

#### Integration Pattern

**Before (Static, never updates)**:
```swift
// SmartFocusBlockCreator.swift
let config: SmartFocusBlockCreatorConfig // ❌ Immutable!

// After block completion, context is STALE
if let activeBlock = getActiveBlock() {
    config = .init(context: .hasActiveBlock(activeBlock)) // ❌ Never happens!
}
```

**After (Reactive, always current)**:
```swift
// SmartFocusBlockCreator.swift
@StateObject private var contextProvider = ContextProviderService.shared

// Context auto-updates when blocks change!
var body: some View {
    VStack {
        // Always uses current context
        if case .hasActiveBlock(let id, _) = contextProvider.currentContext {
            Text("Active: \(id)")
        }

        // Always shows latest available slot
        if let nextSlot = contextProvider.nextAvailableSlot {
            Text("Next: \(nextSlot)")
        }
    }
    // No manual refresh needed - service updates automatically!
}
```

---

### 1.4 ErrorHandlingService.swift

**Purpose**: User-friendly error messages with recovery suggestions

**Location**: `CircadianOptimizerApp/Services/ErrorHandlingService.swift`

#### Complete Interface Definition

```swift
import Foundation
import SwiftUI

class ErrorHandlingService {
    // MARK: - Singleton
    static let shared = ErrorHandlingService()

    private init() {}

    // MARK: - Public Methods

    /// Convert technical error to user-friendly message
    /// - Parameters:
    ///   - error: The technical error
    ///   - context: Where the error occurred
    /// - Returns: User-friendly error info
    func getUserFriendlyError(
        from error: Error,
        context: ErrorContext
    ) -> UserFriendlyError

    /// Get recovery suggestions for specific error
    /// - Parameter error: The error
    /// - Returns: Array of actionable suggestions
    func getRecoverySuggestions(for error: Error) -> [RecoverySuggestion]

    /// Log error with appropriate severity
    /// - Parameters:
    ///   - error: The error
    ///   - context: Where it occurred
    ///   - severity: Error severity
    func logError(
        _ error: Error,
        context: ErrorContext,
        severity: ErrorSeverity = .error
    )
}

// MARK: - Supporting Types

struct UserFriendlyError {
    let title: String
    let message: String
    let icon: String // SF Symbol name
    let severity: ErrorSeverity
    let recoverySuggestions: [RecoverySuggestion]
}

struct RecoverySuggestion {
    let title: String
    let action: RecoveryAction
}

enum RecoveryAction {
    case retry
    case changeTime
    case editConflict
    case cancel
    case custom(action: () -> Void)
}

enum ErrorContext {
    case focusBlockCreation
    case focusBlockEdit
    case focusBlockDeletion
    case calendarSync
    case energyCalculation
    case validation
}

enum ErrorSeverity {
    case warning
    case error
    case critical
}
```

#### Implementation Examples

```swift
// ALGORITHM: User-Friendly Error Mapping
func getUserFriendlyError(
    from error: Error,
    context: ErrorContext
) -> UserFriendlyError {

    // Map technical errors to user messages
    switch error {

    // Validation errors
    case FocusBlockValidationError.titleTooShort:
        return UserFriendlyError(
            title: "Title Required",
            message: "Please enter a title for your focus block (at least 2 characters).",
            icon: "exclamationmark.triangle",
            severity: .warning,
            recoverySuggestions: [
                RecoverySuggestion(title: "Add Title", action: .retry)
            ]
        )

    case FocusBlockValidationError.durationTooShort:
        return UserFriendlyError(
            title: "Duration Too Short",
            message: "Focus blocks must be at least 15 minutes long for effective deep work.",
            icon: "clock.badge.exclamationmark",
            severity: .warning,
            recoverySuggestions: [
                RecoverySuggestion(title: "Increase Duration", action: .retry)
            ]
        )

    case FocusBlockValidationError.hasConflict:
        return UserFriendlyError(
            title: "Time Conflict",
            message: "This time overlaps with another focus block or calendar event.",
            icon: "exclamationmark.octagon",
            severity: .error,
            recoverySuggestions: [
                RecoverySuggestion(title: "Choose Different Time", action: .changeTime),
                RecoverySuggestion(title: "Edit Conflicting Event", action: .editConflict)
            ]
        )

    // Calendar errors
    case CalendarIntegrationError.permissionDenied:
        return UserFriendlyError(
            title: "Calendar Access Needed",
            message: "To sync focus blocks with your calendar, please grant calendar permission in Settings.",
            icon: "calendar.badge.exclamationmark",
            severity: .warning,
            recoverySuggestions: [
                RecoverySuggestion(title: "Open Settings", action: .custom(action: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                })),
                RecoverySuggestion(title: "Continue Without Calendar", action: .retry)
            ]
        )

    // Network/data errors
    case let nsError as NSError where nsError.domain == NSURLErrorDomain:
        return UserFriendlyError(
            title: "Connection Issue",
            message: "Unable to sync with cloud. Your changes are saved locally.",
            icon: "wifi.slash",
            severity: .warning,
            recoverySuggestions: [
                RecoverySuggestion(title: "Retry", action: .retry),
                RecoverySuggestion(title: "Continue Offline", action: .cancel)
            ]
        )

    // Generic fallback
    default:
        return UserFriendlyError(
            title: "Something Went Wrong",
            message: "We encountered an unexpected issue. Please try again.",
            icon: "exclamationmark.circle",
            severity: .error,
            recoverySuggestions: [
                RecoverySuggestion(title: "Try Again", action: .retry),
                RecoverySuggestion(title: "Cancel", action: .cancel)
            ]
        )
    }
}
```

#### Integration Pattern

**Before (Technical errors shown to user)**:
```swift
// SmartFocusBlockCreator.swift:1711
catch {
    // TODO: Show user-friendly error message ❌
    print(error.localizedDescription) // Technical error!
}
```

**After (User-friendly with recovery)**:
```swift
catch {
    let friendlyError = ErrorHandlingService.shared.getUserFriendlyError(
        from: error,
        context: .focusBlockCreation
    )

    showErrorAlert(
        title: friendlyError.title,
        message: friendlyError.message,
        icon: friendlyError.icon,
        suggestions: friendlyError.recoverySuggestions
    )

    ErrorHandlingService.shared.logError(
        error,
        context: .focusBlockCreation,
        severity: friendlyError.severity
    )
}
```

---

### 1.5 ValidationService.swift

**Purpose**: Input sanitization and comprehensive data validation

**Location**: `CircadianOptimizerApp/Services/ValidationService.swift`

#### Complete Interface Definition

```swift
import Foundation

class ValidationService {
    // MARK: - Singleton
    static let shared = ValidationService()

    private init() {}

    // MARK: - Public Methods

    /// Validate focus block data before creation/update
    /// - Parameter block: Focus block to validate
    /// - Returns: Validation result with specific errors
    func validateFocusBlock(_ block: FocusBlockManager.FocusBlock) -> ValidationResult

    /// Sanitize user input (trim, limit length, remove invalid chars)
    /// - Parameter input: Raw user input
    /// - Returns: Sanitized string
    func sanitizeInput(_ input: String) -> String

    /// Validate energy level is within bounds
    /// - Parameter level: Energy level to check
    /// - Returns: True if valid (1-6), false otherwise
    func isValidEnergyLevel(_ level: Int) -> Bool

    /// Filter invalid focus blocks from collection
    /// - Parameter blocks: Array of blocks
    /// - Returns: Only valid blocks
    func filterValidBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock]
}

// MARK: - Supporting Types

struct ValidationResult {
    let isValid: Bool
    let errors: [ValidationError]
    let warnings: [ValidationWarning]

    var errorMessages: [String] {
        errors.map { $0.message }
    }
}

enum ValidationError {
    case titleEmpty
    case titleTooShort(minimum: Int)
    case titleTooLong(maximum: Int)
    case durationTooShort(minimum: TimeInterval)
    case durationTooLong(maximum: TimeInterval)
    case invalidEnergyLevel(value: Int)
    case startTimeInPast
    case endTimeBeforeStart

    var message: String {
        switch self {
        case .titleEmpty:
            return "Title cannot be empty"
        case .titleTooShort(let min):
            return "Title must be at least \(min) characters"
        case .titleTooLong(let max):
            return "Title cannot exceed \(max) characters"
        case .durationTooShort(let min):
            return "Duration must be at least \(Int(min/60)) minutes"
        case .durationTooLong(let max):
            return "Duration cannot exceed \(Int(max/3600)) hours"
        case .invalidEnergyLevel(let value):
            return "Invalid energy level: \(value). Must be 1-6"
        case .startTimeInPast:
            return "Start time cannot be in the past"
        case .endTimeBeforeStart:
            return "End time must be after start time"
        }
    }
}

enum ValidationWarning {
    case energyMismatch(suggested: Int, selected: Int)
    case longDuration(hours: Int)
    case outsideWakeWindow

    var message: String {
        switch self {
        case .energyMismatch(let suggested, let selected):
            return "Suggested energy is \(suggested), but you selected \(selected)"
        case .longDuration(let hours):
            return "Focus block is \(hours) hours long. Consider breaking into shorter blocks"
        case .outsideWakeWindow:
            return "This time is outside your typical wake hours"
        }
    }
}
```

#### Implementation Algorithm

```swift
// ALGORITHM: Comprehensive Validation
func validateFocusBlock(_ block: FocusBlockManager.FocusBlock) -> ValidationResult {
    var errors: [ValidationError] = []
    var warnings: [ValidationWarning] = []

    // Step 1: Title validation
    let sanitizedTitle = sanitizeInput(block.title)
    if sanitizedTitle.isEmpty {
        errors.append(.titleEmpty)
    } else if sanitizedTitle.count < 2 {
        errors.append(.titleTooShort(minimum: 2))
    } else if sanitizedTitle.count > 100 {
        errors.append(.titleTooLong(maximum: 100))
    }

    // Step 2: Duration validation
    if block.duration < 15 * 60 { // 15 minutes
        errors.append(.durationTooShort(minimum: 15 * 60))
    } else if block.duration > 8 * 3600 { // 8 hours
        errors.append(.durationTooLong(maximum: 8 * 3600))
    }

    // Duration warning for very long blocks
    if block.duration > 4 * 3600 {
        warnings.append(.longDuration(hours: Int(block.duration / 3600)))
    }

    // Step 3: Time validation
    let now = Date()
    if block.startTime < now.addingTimeInterval(-60) { // Allow 1 min grace period
        errors.append(.startTimeInPast)
    }

    let endTime = block.startTime.addingTimeInterval(block.duration)
    if endTime <= block.startTime {
        errors.append(.endTimeBeforeStart)
    }

    // Step 4: Energy level validation
    if let energyLevel = block.reportedEnergyLevel {
        if !isValidEnergyLevel(energyLevel) {
            errors.append(.invalidEnergyLevel(value: energyLevel))
        }
    }

    // Step 5: Wake window check
    if ContextProviderService.shared.isOutsideWakeWindow(at: block.startTime) {
        warnings.append(.outsideWakeWindow)
    }

    return ValidationResult(
        isValid: errors.isEmpty,
        errors: errors,
        warnings: warnings
    )
}

// Sanitize input
func sanitizeInput(_ input: String) -> String {
    var sanitized = input.trimmingCharacters(in: .whitespacesAndNewlines)

    // Remove control characters
    sanitized = sanitized.filter { !$0.isNewline && !$0.isControl }

    // Limit length
    if sanitized.count > 100 {
        sanitized = String(sanitized.prefix(100))
    }

    return sanitized
}

// Validate energy level
func isValidEnergyLevel(_ level: Int) -> Bool {
    return level >= 1 && level <= 6
}

// Filter valid blocks (FIXES Issue #1 from diagnostics)
func filterValidBlocks(_ blocks: [FocusBlockManager.FocusBlock]) -> [FocusBlockManager.FocusBlock] {
    return blocks.filter { block in
        // Must have valid energy level if present
        if let energyLevel = block.reportedEnergyLevel {
            guard isValidEnergyLevel(energyLevel) else {
                AppLogger.warning("Filtered invalid block '\(block.title)' with energy level \(energyLevel)", category: .validation)
                return false
            }
        }

        // Must have positive duration
        guard block.duration > 0 else {
            AppLogger.warning("Filtered invalid block '\(block.title)' with zero/negative duration", category: .validation)
            return false
        }

        return true
    }
}
```

#### Integration Pattern

**Before (Validation scattered, incomplete)**:
```swift
// QualityAssessmentEngine.swift - CRASHES on invalid energy
let validBlocks = blocks.filter { $0.reportedEnergyLevel != nil } // ❌ Doesn't check range!
```

**After (Centralized, robust)**:
```swift
// QualityAssessmentEngine.swift
let validBlocks = ValidationService.shared.filterValidBlocks(blocks)

// SmartFocusBlockCreator.swift - validate before save
let validationResult = ValidationService.shared.validateFocusBlock(focusBlock)
guard validationResult.isValid else {
    let error = ErrorHandlingService.shared.getUserFriendlyError(
        from: FocusBlockValidationError.validationFailed(validationResult.errorMessages),
        context: .focusBlockCreation
    )
    showError(error)
    return
}
```

---

## 🎯 Phase 2: Service Integration (NEXT WEEK)

### 2.1 Update SmartFocusBlockCreator.swift

**Changes Required**:

1. **Replace static config with reactive context**:
```swift
// REMOVE
let config: SmartFocusBlockCreatorConfig

// ADD
@StateObject private var contextProvider = ContextProviderService.shared
@StateObject private var conflictDetector = ConflictDetectionService.shared
@StateObject private var energyScorer = EnergyScoringService.shared
```

2. **Use services in suggestions**:
```swift
// Before
let hasConflict = focusBlockManager.hasConflict(...)

// After
let conflictResult = conflictDetector.checkConflict(
    startTime: startTime,
    duration: duration,
    context: contextProvider.currentContext
)
```

3. **Use unified energy scoring**:
```swift
// Before
let energyScore = 100.0 // Hardcoded

// After
let energyResult = energyScorer.calculateEnergyScore(
    for: activityType,
    at: time,
    mode: energyDisplayMode ? .smart : .tcm
)
```

4. **Use error service**:
```swift
// Before
// TODO: Show user-friendly error message

// After
catch {
    let friendlyError = ErrorHandlingService.shared.getUserFriendlyError(
        from: error,
        context: .focusBlockCreation
    )
    showErrorAlert(friendlyError)
}
```

### 2.2 Update UnifiedSuggestionEngine.swift

**Fix active block calendar exclusion**:
```swift
// In hasConflict() method, REPLACE:
let hasCalendarConflict = calendarManager.hasCalendarConflict(
    startTime: startTime,
    duration: duration
)

// WITH:
let conflictResult = ConflictDetectionService.shared.checkConflict(
    startTime: startTime,
    duration: duration,
    excludingBlockId: excludingId,
    context: ContextProviderService.shared.currentContext
)
let hasCalendarConflict = conflictResult.hasConflict
```

### 2.3 Update ScheduleView.swift

**Fix naive time slot calculation**:
```swift
// REPLACE getNextAvailableTimeSlot() with:
private func getNextAvailableTimeSlot() -> Date? {
    return ContextProviderService.shared.findNextAvailableSlot(
        after: Date(),
        duration: 3600, // 1 hour default
        maxLookAhead: 8
    )
}
```

### 2.4 Update QualityAssessmentEngine.swift

**Filter invalid blocks**:
```swift
// At start of validateFocusBlocks():
let validBlocks = ValidationService.shared.filterValidBlocks(blocks)
guard !validBlocks.isEmpty else {
    throw QualityAssessmentError.noValidBlocks
}

// Continue with validBlocks instead of blocks
```

---

## 🎯 Phase 3: Cleanup & Optimization (WEEK 3)

### 3.1 Remove Duplicate Logic

**Files to clean**:
1. `FocusBlockManager.swift` - Remove conflict detection (use service)
2. `SmartFocusBlockCreator.swift` - Remove energy calculation (use service)
3. `CalendarManager.swift` - Keep only EventKit operations, remove conflict logic

### 3.2 Deprecation Path

```swift
// Mark old methods as deprecated
@available(*, deprecated, message: "Use ConflictDetectionService.shared.checkConflict() instead")
func hasConflict(...) -> Bool {
    // Forward to service
    return ConflictDetectionService.shared.checkConflict(...).hasConflict
}
```

### 3.3 Performance Optimization

1. **Batch conflict checks** for suggestions
2. **Parallel energy calculations** using DispatchQueue.concurrentPerform
3. **Optimize cache invalidation** strategy

---

## 🎯 Phase 4: Testing & Validation (WEEK 4)

### 4.1 Unit Tests

**Create test files**:
- `ConflictDetectionServiceTests.swift`
- `EnergyScoringServiceTests.swift`
- `ContextProviderServiceTests.swift`
- `ErrorHandlingServiceTests.swift`
- `ValidationServiceTests.swift`

**Test scenarios**:
```swift
func testConflictDetection_ExcludesActiveBlock() {
    // Setup active block
    let activeBlock = FocusBlock(...)
    let context = FocusBlockCreationContext.hasActiveBlock(
        id: activeBlock.id,
        calendarEventIds: Set([activeBlock.eventIdentifier!])
    )

    // Test conflict check excludes active block
    let result = ConflictDetectionService.shared.checkConflict(
        startTime: activeBlock.startTime,
        duration: activeBlock.duration,
        context: context
    )

    XCTAssertFalse(result.hasConflict, "Should not conflict with itself")
}

func testContextProvider_UpdatesAfterCompletion() {
    // Setup active block
    let activeBlock = FocusBlock(...)
    focusBlockManager.addFocusBlock(activeBlock)

    // Verify active context
    XCTAssertTrue(contextProvider.currentContext == .hasActiveBlock(...))

    // Complete block
    focusBlockManager.completeBlock(activeBlock.id)

    // Wait for reactive update
    let expectation = XCTestExpectation(description: "Context updates")
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
        XCTAssertTrue(self.contextProvider.currentContext == .noActiveBlock)
        expectation.fulfill()
    }

    wait(for: [expectation], timeout: 1.0)
}
```

### 4.2 Integration Tests

**End-to-end flows**:
1. Create focus block → Verify no self-conflict
2. Complete active block → Verify context updates → Verify next suggestion correct
3. Edit block → Verify duplicate calendar events excluded
4. Invalid energy level → Verify filtered, no crash

### 4.3 Manual Testing Checklist

- [ ] Create focus block from HomeView suggestion
- [ ] Create focus block from ScheduleView "Find Time"
- [ ] Edit existing block (verify no self-conflict)
- [ ] Complete active block (verify suggestions update)
- [ ] Delete block (verify next available slot recalculates)
- [ ] Test with calendar permission denied
- [ ] Test with invalid data (energy level 0)
- [ ] Test cross-day conflicts (23:45-01:15)

---

## 📊 Issues Resolved Mapping

| Issue | Root Cause | Service Solution | Phase |
|-------|-----------|-----------------|-------|
| **#1: Invalid Energy Validation** | No range check before quality assessment | `ValidationService.filterValidBlocks()` | Phase 1 |
| **#2: Error Handling Gaps** | TODO comments instead of user messages | `ErrorHandlingService.getUserFriendlyError()` | Phase 1 |
| **#3: Energy Score Inconsistency** | Hardcoded vs calculated scores | `EnergyScoringService.calculateEnergyScore()` | Phase 1 |
| **#4: Context Awareness Issues** | Static config never updates | `ContextProviderService` reactive updates | Phase 1 |
| **#5: Active Block Calendar Conflicts** | UnifiedSuggestionEngine doesn't exclude calendar events | `ConflictDetectionService` with context | Phase 2 |
| **#6: Stale Next Available Time** | Naive calculation, no conflict check | `ContextProviderService.findNextAvailableSlot()` | Phase 2 |
| **#7: Conflict Detection Logging** | Basic logs, no details | `ConflictDetectionService.conflictDetails` | Phase 1 |
| **#8: Cross-Day Conflicts** | Incomplete midnight handling | Enhanced in `ConflictDetectionService` | Phase 2 |

---

## 📈 Success Metrics

### Functional Metrics
- ✅ Zero quality assessment crashes from invalid energy levels
- ✅ Zero self-conflict errors when editing blocks
- ✅ Correct "next" suggestions after active block completion
- ✅ Accurate next available time after any CRUD operation
- ✅ 100% user-friendly error messages (no TODOs)

### Performance Metrics
- ✅ Conflict detection < 200ms
- ✅ Energy score calculation < 100ms (with caching)
- ✅ Context update latency < 300ms

### Code Quality Metrics
- ✅ Zero duplicate conflict detection logic
- ✅ Zero duplicate energy calculation logic
- ✅ Single source of truth for each concern
- ✅ 100% test coverage for services

---

## 🚀 Benefits Over Patchy Fixes

### Architectural Benefits
1. **Single Source of Truth**: Each service owns one concern
2. **Reactive by Design**: Context always current, no manual refresh
3. **Testable**: Services can be unit tested in isolation
4. **Maintainable**: Changes in one place propagate everywhere
5. **Scalable**: Easy to add new features (e.g., recurring blocks)

### User Experience Benefits
1. **No More Stale Data**: Context updates automatically
2. **Consistent Information**: Same energy scores everywhere
3. **Helpful Errors**: Clear messages with recovery actions
4. **Reliable Conflict Detection**: No false positives

### Developer Experience Benefits
1. **Less Code Duplication**: ~40% reduction in conflict/energy code
2. **Clearer Intent**: Service names make purpose obvious
3. **Easier Debugging**: Centralized logging in services
4. **Safer Changes**: Services have well-defined contracts

---

## 🛠️ Implementation Checklist

### Phase 1: Foundation (Week 1)
- [ ] Create `Services/` directory
- [ ] Implement `ConflictDetectionService.swift`
- [ ] Implement `EnergyScoringService.swift`
- [ ] Implement `ContextProviderService.swift`
- [ ] Implement `ErrorHandlingService.swift`
- [ ] Implement `ValidationService.swift`
- [ ] Write unit tests for each service
- [ ] Update logging to use services

### Phase 2: Integration (Week 2)
- [ ] Update `SmartFocusBlockCreator.swift` to use services
- [ ] Update `UnifiedSuggestionEngine.swift` to use services
- [ ] Update `ScheduleView.swift` to use services
- [ ] Update `QualityAssessmentEngine.swift` to use services
- [ ] Update `HomeView.swift` to use services
- [ ] Fix all TODO error messages
- [ ] Integration testing

### Phase 3: Cleanup (Week 3)
- [ ] Remove duplicate conflict logic from `FocusBlockManager`
- [ ] Remove duplicate energy logic from components
- [ ] Add deprecation warnings to old methods
- [ ] Update documentation
- [ ] Code review

### Phase 4: Testing & Validation (Week 4)
- [ ] Complete unit test suite
- [ ] Run integration tests
- [ ] Manual testing checklist
- [ ] Performance benchmarks
- [ ] User acceptance testing
- [ ] Production deployment

---

## 📝 Migration Guide for Colleagues

### Quick Reference: Before → After

#### Conflict Detection
```swift
// BEFORE
let hasConflict = focusBlockManager.hasConflict(
    startTime: time,
    duration: duration,
    excludingId: block?.id
)

// AFTER
let result = ConflictDetectionService.shared.checkConflict(
    startTime: time,
    duration: duration,
    excludingBlockId: block?.id,
    context: ContextProviderService.shared.currentContext
)

if result.hasConflict {
    // Show suggestions
    showConflictAlert(suggestions: result.resolutionSuggestions)
}
```

#### Energy Scoring
```swift
// BEFORE (hardcoded)
let energyScore = 100.0

// BEFORE (inconsistent calculation)
let energyScore = focusBlockManager.getUserActivityEnergyScore(...)

// AFTER (unified)
let energyResult = EnergyScoringService.shared.calculateEnergyScore(
    for: activityType,
    at: time,
    mode: energyDisplayMode ? .smart : .tcm
)
Text("\(Int(energyResult.score * 100))% Energy")
```

#### Context Awareness
```swift
// BEFORE (static)
let config = SmartFocusBlockCreatorConfig(context: .noActiveBlock)

// AFTER (reactive)
@StateObject private var contextProvider = ContextProviderService.shared

var body: some View {
    // Auto-updates when context changes!
    switch contextProvider.currentContext {
    case .hasActiveBlock(let id, _):
        Text("Active: \(id)")
    case .noActiveBlock:
        Text("No active block")
    }
}
```

#### Error Handling
```swift
// BEFORE
catch {
    // TODO: Show user-friendly error message
    print(error)
}

// AFTER
catch {
    let friendlyError = ErrorHandlingService.shared.getUserFriendlyError(
        from: error,
        context: .focusBlockCreation
    )

    showAlert(
        title: friendlyError.title,
        message: friendlyError.message,
        suggestions: friendlyError.recoverySuggestions
    )
}
```

#### Validation
```swift
// BEFORE (scattered checks)
guard !title.isEmpty else { return }
guard duration > 0 else { return }

// AFTER (comprehensive)
let validation = ValidationService.shared.validateFocusBlock(block)
guard validation.isValid else {
    showErrors(validation.errorMessages)
    return
}

// Show warnings (non-blocking)
if !validation.warnings.isEmpty {
    showWarnings(validation.warnings.map { $0.message })
}
```

---

## 🔍 Debugging Guide

### Common Issues After Migration

**Issue**: Context not updating after block completion
**Solution**: Ensure `FocusBlocksChanged` notification is posted:
```swift
NotificationCenter.default.post(name: NSNotification.Name("FocusBlocksChanged"), object: nil)
```

**Issue**: Energy scores still hardcoded
**Solution**: Search for `= 100.0` or `= 90.0` and replace with service call

**Issue**: Conflicts still detected incorrectly
**Solution**: Verify context is passed to `ConflictDetectionService.checkConflict()`

### Service Health Checks

```swift
// Add to development menu
func debugServices() {
    // Check context
    print("Context: \(ContextProviderService.shared.currentContext)")
    print("Next slot: \(ContextProviderService.shared.nextAvailableSlot)")

    // Check conflicts
    let conflicts = ConflictDetectionService.shared.conflictDetails
    print("Last check: \(conflicts?.checkTime)")
    print("Conflicts: \(conflicts?.conflicts.count ?? 0)")

    // Check energy cache
    print("Cached scores: \(EnergyScoringService.shared.cachedScores.count)")
}
```

---

**Document Status**: ✅ READY FOR IMPLEMENTATION
**Next Action**: Begin Phase 1 - Create 5 foundation services
**Estimated Effort**: 4 weeks (1 week per phase)
**Risk Level**: LOW (services are isolated, can be implemented incrementally)
