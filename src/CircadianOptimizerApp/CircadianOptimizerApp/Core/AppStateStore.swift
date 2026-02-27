import Foundation
import SwiftUI
import Combine
import HealthKit

// MARK: - Centralized App State Store
///
/// Single source of truth for all app state, replacing scattered @Published properties
/// Performance Benefits:
/// - Reduces memory overhead from 221 individual @Published properties
/// - Minimizes UI update cycles through selective state observation
/// - Enables efficient state debugging and testing
/// - Provides clear data flow architecture
///
@MainActor
class AppStateStore: ObservableObject {

    // MARK: - Singleton
    static let shared = AppStateStore()

    // MARK: - Core State Domains
    @Published private(set) var energyState = EnergyState()
    @Published private(set) var healthState = HealthState()
    @Published private(set) var permissionState = PermissionState()
    @Published private(set) var uiState = UIState()
    @Published private(set) var userState = UserState()

    // MARK: - State Update Methods

    /// Update energy-related state
    func updateEnergyState(_ updates: (inout EnergyState) -> Void) {
        updates(&energyState)
    }

    /// Update health-related state
    func updateHealthState(_ updates: (inout HealthState) -> Void) {
        updates(&healthState)
    }

    /// Update permission-related state
    func updatePermissionState(_ updates: (inout PermissionState) -> Void) {
        updates(&permissionState)
    }

    /// Update UI-related state
    func updateUIState(_ updates: (inout UIState) -> Void) {
        updates(&uiState)
    }

    /// Update user preference state
    func updateUserState(_ updates: (inout UserState) -> Void) {
        updates(&userState)
    }

    private init() {
        setupStateObservers()
    }

    private func setupStateObservers() {
        // TODO: Add cross-state observers for derived state calculations
        // e.g., when health state changes, trigger energy recalculation
    }
}

// MARK: - Energy State Domain
struct EnergyState {
    // Current energy metrics
    var currentEnergyScore: Double = 0.0
    var currentEnergyPercentage: Int = 0
    var lastEnergyUpdate: Date = .distantPast

    // Pillar breakdown (3-pillar mitochondrial model)
    var metabolicScore: Double = 0.0
    var circadianScore: Double = 0.0
    var neuralScore: Double = 0.0

    // Analytics and patterns
    var energyPatterns: EnergyPatternAnalysis?
    var detectedProblems: [EnergyProblem] = []
    var lastAnalysisDate: Date = .distantPast

    // Cache management
    var cacheValidUntil: Date = .distantPast
    var isCalculating: Bool = false
    var cachedMitochondrialResult: CellularEnergyResult?
    
    // Scientific breakdown (for 3-pillar display)
    var cachedScientificBreakdown: ScientificPillarBreakdown?

    // Performance: Decay-on-render properties
    struct DecayableScore {
        let baseScore: Double
        let timestamp: Date
        let decayRate: Double

        var current: Double {
            let timeSince = Date().timeIntervalSince(timestamp)
            return baseScore * exp(-decayRate * timeSince)
        }
    }

    var caffeineEffect: DecayableScore?
    var exerciseBoost: DecayableScore?
}

// MARK: - Health State Domain
struct HealthState {
    // Sleep data
    var lastNightSleep: TimeInterval = 0
    var sleepEfficiency: Double = 0.0
    var sleepDebt: TimeInterval = 0
    var lastNightBedtime: Date?
    var todayWakeTime: Date?
    var sleepTrend: SleepTrend = .neutral

    // Exercise and activity
    var todayExerciseDuration: TimeInterval = 0
    var hasRecentWorkout: Bool = false
    var lastWorkoutDate: Date?

    // Biometrics
    var heartRateVariability: Double = 0
    var restingHeartRate: Double = 0
    var recoveryScore: RecoveryScore = .unknown

    // Data freshness
    var lastHealthDataUpdate: Date = .distantPast
    var healthDataSyncInProgress: Bool = false

    enum SleepTrend {
        case better, neutral, worse
    }

    enum RecoveryScore {
        case excellent, good, fair, poor, unknown

        var color: Color {
            switch self {
            case .excellent: return .green
            case .good: return .blue
            case .fair: return .orange
            case .poor: return .red
            case .unknown: return .gray
            }
        }
    }
}

// MARK: - Permission State Domain
struct PermissionState {
    // HealthKit permissions
    var healthKitStatus: HKAuthorizationStatus = .notDetermined
    var healthKitEnabled: Bool = false

    // Location permissions
    var locationEnabled: Bool = false
    var locationAuthorizationStatus: LocationAuthStatus = .notDetermined

    // Calendar and notifications
    var calendarEnabled: Bool = false
    var notificationsEnabled: Bool = false

    // Permission request state
    var permissionRequestInProgress: Bool = false
    var lastPermissionRequestDate: Date = .distantPast

    enum LocationAuthStatus {
        case notDetermined, denied, authorizedWhenInUse, authorizedAlways
    }
}

// MARK: - UI State Domain
struct UIState {
    // Loading and progress
    var isLoading: Bool = false
    var loadingProgress: Double? = nil
    var currentOperation: LoadingOperation? = nil

    // Navigation state
    var selectedTab: Int = 0
    var navigationPath: [String] = []
    var presentedSheet: PresentedSheet? = nil

    // Celebrations and notifications
    var showCelebration: Bool = false
    var currentCelebration: CelebrationData? = nil
    var inAppNotifications: [InAppNotification] = []

    // Error handling
    var lastError: AppError? = nil
    var showingError: Bool = false

    enum LoadingOperation {
        case healthDataSync, energyCalculation, dataExport, aiAnalysis

        var description: String {
            switch self {
            case .healthDataSync: return "Syncing health data..."
            case .energyCalculation: return "Calculating energy score..."
            case .dataExport: return "Exporting data..."
            case .aiAnalysis: return "Analyzing patterns..."
            }
        }
    }

    enum PresentedSheet {
        case energyClock, settings, mealEntry, recoverySession, aiChat
    }
}

// MARK: - User State Domain
struct UserState {
    // Schedule preferences
    var wakeTime: Date = Calendar.current.date(from: DateComponents(hour: 7)) ?? Date()
    var sleepTime: Date = Calendar.current.date(from: DateComponents(hour: 23)) ?? Date()

    // Personal metrics
    var age: Int? = nil
    var weight: Double? = nil // kg
    var height: Double? = nil // cm
    var activityLevel: ActivityLevel = .moderate

    // App preferences
    var energyDisplayMode: Bool = true
    var enabledFeatures: Set<AppFeature> = []
    var onboardingCompleted: Bool = false

    // Learning and feedback
    var energyReportCount: Int = 0
    var feedbackSubmissionCount: Int = 0
    var lastFeedbackDate: Date = .distantPast

    enum ActivityLevel: String, CaseIterable {
        case sedentary, light, moderate, active, veryActive

        var multiplier: Double {
            switch self {
            case .sedentary: return 1.2
            case .light: return 1.375
            case .moderate: return 1.55
            case .active: return 1.725
            case .veryActive: return 1.9
            }
        }
    }

    enum AppFeature: String, CaseIterable {
        case aiInsights, smartSuggestions, advancedAnalytics, exportData
    }
}

// MARK: - Supporting Types
// Note: Some types are imported from existing services to avoid redeclaration:
// - EnergyProblem: from EnergyProblemDetector.swift
// - EnergyPatternAnalysis: from RealTimeAnalyticsEngine.swift
// - InAppNotification: from InAppNotificationManager.swift

struct CelebrationData {
    let id = UUID()
    let type: CelebrationType
    let message: String
    let timestamp: Date

    enum CelebrationType {
        case streak, milestone, perfectDay, energyGoal
    }
}

struct AppError: Error {
    let message: String
    let code: ErrorCode
    let timestamp: Date

    enum ErrorCode {
        case healthKitError, networkError, dataCorruption, unknownError
    }
}