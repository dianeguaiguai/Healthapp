# Create Focus Block Flow Architecture

## Overview

The Create Focus Block flow is a critical user journey that allows users to create focus blocks through multiple entry points and interfaces. This document outlines the complete architecture, including the recent improvements for Priority 1 and Priority 2 implementations.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                        Entry Points                             │
├─────────────────────────────────────────────────────────────────┤
│  MainAppView (.create tab)  │  HomeView (SmartActionsSection)   │
│  └─ Action Sheet           │  └─ Direct Navigation             │
│      ├─ Suggest My Next    │                                   │
│      └─ Find Time for      │                                   │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                    SmartFocusBlockCreator                       │
├─────────────────────────────────────────────────────────────────┤
│  Configuration: SmartFocusBlockCreatorConfig                    │
│  ├─ CreationFlow: .adaptiveInterface | .findTime               │
│  ├─ CreationContext: noActiveBlock | hasActiveBlock | etc.     │
│  └─ CreationSource: user | suggestion | energyClock            │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                      Flow Selection                             │
├─────────────────────────────────────────────────────────────────┤
│  Adaptive Interface        │  Find Time Flow                    │
│  └─ Smart Suggestions     │  └─ Traditional Steps              │
│      ├─ Activity Selection │      ├─ Activity Selection         │
│      ├─ Time Selection     │      ├─ Time Selection             │
│      ├─ Duration Selection │      ├─ Duration Selection         │
│      └─ Summary           │      └─ Summary                     │
└─────────────────────────────────────────────────────────────────┘
                                │
                                ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Validation & Creation                        │
├─────────────────────────────────────────────────────────────────┤
│  FocusBlockValidator → FocusBlockManager → CalendarManager      │
│  ├─ Validation Layer     │  ├─ CRUD Operations                │
│  ├─ Error Handling       │  ├─ Loading States                 │
│  └─ User Feedback        │  └─ Calendar Sync                  │
└─────────────────────────────────────────────────────────────────┘
```

## Core Components

### 1. Entry Points

#### MainAppView (.create tab)
- **Location**: `Views/MainAppView.swift`
- **Trigger**: User taps the `.create` tab
- **Behavior**: Shows action sheet with two options
- **Options**:
  - "Suggest My Next Focus" → Adaptive interface
  - "Find Time for My Activity" → Traditional flow

#### HomeView (SmartActionsSection)
- **Location**: `Views/Home/Components/SmartActionsSection.swift`
- **Trigger**: User taps "Create Focus Block" button
- **Behavior**: Direct navigation to SmartFocusBlockCreator

### 2. SmartFocusBlockCreator

#### Configuration
```swift
struct SmartFocusBlockCreatorConfig {
    let preselectedType: FocusBlockManager.FocusBlockType?
    let preferredStartTime: Date?
    let source: CreationSource
    let context: CreationContext
    let flow: CreationFlow
}
```

#### Creation Flows
- **Adaptive Interface** (`.adaptiveInterface`): Smart suggestions with AI-powered recommendations
- **Find Time Flow** (`.findTime`): Traditional step-by-step creation

#### Creation Contexts
- **No Active Block**: User has no active focus block
- **Has Active Block**: User has an active focus block
- **Has Conflicts**: Calendar conflicts detected
- **Planning Mode**: Planning for future time
- **Quick Create**: Immediate creation

### 3. Smart Suggestion Engine

#### SmartSuggestionEngine
- **Location**: `Shared/SmartFocusBlockCreator.swift` (lines 134-972)
- **Purpose**: Generate contextual suggestions based on user state
- **Features**:
  - Context-aware suggestions
  - Energy pattern matching
  - Conflict resolution
  - Active block handling

#### Suggestion Types
```swift
struct SmartSuggestion {
    let activity: FocusBlockManager.FocusBlockType
    let startTime: Date
    let duration: TimeInterval
    let energyScore: Double
    let reason: String
    let action: SuggestionAction
    let isQuickAction: Bool
    let isActiveBlock: Bool
}
```

### 4. Validation & Creation Pipeline

#### FocusBlockValidator
- **Location**: `Utils/FocusBlockValidation.swift`
- **Purpose**: Comprehensive validation before creation
- **Validations**:
  - Title validation (non-empty)
  - Duration validation (15-240 minutes)
  - Time slot validation (not in past)
  - Overlap detection
  - Daily limit enforcement (12 blocks max)
  - Calendar conflict detection

#### FocusBlockManager
- **Location**: `Managers/FocusBlockManager.swift`
- **Purpose**: Core focus block management
- **Features**:
  - CRUD operations with validation
  - Loading state management
  - Calendar integration
  - Streak tracking
  - Data persistence

#### CalendarManager
- **Location**: `Managers/CalendarManager.swift`
- **Purpose**: Calendar integration and sync
- **Features**:
  - Event creation/update/deletion
  - Permission handling
  - Error handling with user feedback
  - Conflict detection

## Data Flow

### 1. User Interaction Flow
```
User Action → Entry Point → Configuration → Flow Selection → Validation → Creation → Feedback
```

### 2. Smart Suggestions Flow
```
Context Analysis → Energy Calculation → Conflict Detection → Suggestion Generation → UI Display
```

### 3. Validation Flow
```
Input Validation → Business Rules → Calendar Conflicts → Error Handling → Success/Failure
```

## Recent Improvements (Priority 1 & 2)

### Priority 1: Critical Fixes

#### 1. Orphaned Code Removal
- **Removed**: `CreateFocusBlockCard.swift` (unused component)
- **Audited**: `SmartSuggestionRowNew.swift` (confirmed as active)

#### 2. Duplicate Logic Extraction
- **Created**: `OptimalScheduleEngine.swift`
- **Purpose**: Shared schedule generation logic
- **Benefits**: Eliminated 88+ lines of duplicate code
- **Usage**: Both `SmartActionsSection` and `SmartFocusBlockCreator`

#### 3. Validation Layer
- **Created**: `FocusBlockValidation.swift`
- **Features**: Comprehensive validation with user-friendly error messages
- **Integration**: `FocusBlockManager.addFocusBlock()` now throws validation errors
- **Error Types**: Overlapping blocks, past time slots, invalid duration, etc.

### Priority 2: High-Impact Improvements

#### 1. Calendar Integration Enhancement
- **Created**: `CalendarIntegrationError.swift`
- **Features**: Structured error handling with recovery suggestions
- **Benefits**: Better user feedback and error recovery
- **Integration**: Enhanced `CalendarManager` with comprehensive error handling

#### 2. Loading State Management
- **Created**: `LoadingStateManager.swift`
- **Features**: Centralized loading state management
- **Benefits**: Better UX during async operations
- **Integration**: `FocusBlockManager` and `SmartFocusBlockCreator`

## File Structure

```
CircadianOptimizerApp/
├── Views/
│   ├── MainAppView.swift                    # Entry point (.create tab)
│   ├── Home/
│   │   ├── HomeView.swift                   # Home tab entry point
│   │   └── Components/
│   │       ├── SmartActionsSection.swift    # Direct creation button
│   │       └── MorningBriefingCard.swift    # Morning briefing CTA
│   └── Shared/
│       └── SmartFocusBlockCreator.swift     # Main creation interface
├── Managers/
│   ├── FocusBlockManager.swift              # Core focus block management
│   └── CalendarManager.swift                # Calendar integration
├── Utils/
│   ├── FocusBlockValidation.swift           # Validation layer
│   ├── CalendarIntegrationError.swift       # Calendar error handling
│   ├── LoadingStateManager.swift            # Loading state management
│   └── OptimalScheduleEngine.swift          # Shared schedule logic
└── Models/
    └── SmartFocusBlockCreatorModels.swift   # Configuration models
```

## Key Interfaces

### SmartFocusBlockCreatorConfig
```swift
struct SmartFocusBlockCreatorConfig {
    let preselectedType: FocusBlockManager.FocusBlockType?
    let preferredStartTime: Date?
    let source: CreationSource
    let context: CreationContext
    let flow: CreationFlow
}
```

### FocusBlockValidator
```swift
static func validateFocusBlock(
    _ block: FocusBlockManager.FocusBlock,
    existingBlocks: [FocusBlockManager.FocusBlock],
    calendarManager: CalendarManager? = nil
) -> FocusBlockValidationResult
```

### LoadingStateManager
```swift
func startLoading(operation: LoadingOperation, message: String? = nil, progress: Double? = nil)
func completeLoading(operation: LoadingOperation)
func isLoading(operation: LoadingOperation) -> Bool
```

## Error Handling

### Validation Errors
- **OverlappingBlocks**: Time slot conflicts
- **PastTimeSlot**: Cannot schedule in past
- **InvalidDuration**: Duration outside 15-240 minutes
- **EmptyTitle**: Title cannot be empty
- **MaximumBlocksReached**: Daily limit exceeded

### Calendar Errors
- **PermissionDenied**: Calendar access denied
- **EventCreationFailed**: Calendar event creation failed
- **EventNotFound**: Calendar event not found
- **NetworkUnavailable**: Network issues

## Performance Considerations

### Loading States
- **Focus Block Creation**: ~1 second with loading indicator
- **Calendar Sync**: ~3 seconds with progress feedback
- **Smart Suggestions**: ~0.5 seconds with loading overlay

### Caching
- **Schedule Generation**: Cached in `OptimalScheduleEngine`
- **Validation Results**: Cached in `FocusBlockValidator`
- **Calendar Events**: Cached in `CalendarManager`

## Testing Strategy

### Unit Tests
- **Validation Logic**: Test all validation scenarios
- **Error Handling**: Test error conditions and recovery
- **Loading States**: Test async operation handling

### Integration Tests
- **End-to-End Flow**: Complete creation flow
- **Calendar Integration**: Calendar sync scenarios
- **Error Recovery**: Error handling and user feedback

### UI Tests
- **User Interactions**: All entry points and flows
- **Loading States**: Visual feedback during operations
- **Error Messages**: User-friendly error display

## Future Enhancements

### Planned Improvements
1. **Smart Suggestions Enhancement**: More sophisticated AI recommendations
2. **Conflict Resolution**: Advanced conflict resolution strategies
3. **Bulk Operations**: Multiple focus block creation
4. **Templates**: Pre-defined focus block templates
5. **Analytics**: Usage analytics and optimization

### Technical Debt
1. **File Size**: `SmartFocusBlockCreator.swift` (2391 lines) - consider splitting
2. **Code Duplication**: Some remaining duplication in suggestion logic
3. **Error Handling**: More granular error types and recovery options

## Conclusion

The Create Focus Block flow architecture provides a robust, user-friendly system for focus block creation with comprehensive validation, error handling, and loading states. The recent Priority 1 and Priority 2 improvements have significantly enhanced the system's reliability, maintainability, and user experience.

The architecture supports multiple entry points, flexible configuration, and comprehensive error handling, making it a solid foundation for future enhancements and optimizations.
