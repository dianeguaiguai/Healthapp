import Foundation

// MARK: - Work Energy Optimizer Data Models

struct OptimizedWorkSchedule {
    let activities: [ScheduledActivity]
    let workEnergy: Double
    let strategy: String
    let workEnergyProfile: [Int: Double]?
    let improvement: Double?
    
    init(activities: [ScheduledActivity], workEnergy: Double, strategy: String, workEnergyProfile: [Int: Double]? = nil, improvement: Double? = nil) {
        self.activities = activities
        self.workEnergy = workEnergy
        self.strategy = strategy
        self.workEnergyProfile = workEnergyProfile
        self.improvement = improvement
    }
}

struct ScheduledActivity {
    let type: WorkActivityType
    let startTime: Date
    let endTime: Date
    let duration: TimeInterval
    let intensity: ExerciseIntensity?
    
    var displayName: String {
        switch type {
        case .exercise: return "Exercise"
        case .focusBlock(let focusType): return focusType.displayName
        case .recovery(let recoveryType): return recoveryType.displayName
        }
    }
}

enum WorkActivityType: Equatable, Hashable {
    case exercise
    case focusBlock(FocusBlockType)
    case recovery(RecoveryType)
    
    var displayName: String {
        switch self {
        case .exercise: return "Exercise"
        case .focusBlock(let focusType): return focusType.displayName
        case .recovery(let recoveryType): return recoveryType.displayName
        }
    }
    
    // ✅ Manual Equatable implementation since associated values need their types to be Equatable
    static func == (lhs: WorkActivityType, rhs: WorkActivityType) -> Bool {
        switch (lhs, rhs) {
        case (.exercise, .exercise):
            return true
        case (.focusBlock(let lhsType), .focusBlock(let rhsType)):
            return lhsType == rhsType
        case (.recovery(let lhsType), .recovery(let rhsType)):
            return lhsType == rhsType
        default:
            return false
        }
    }
    
    // ✅ Manual Hashable implementation for Set operations
    func hash(into hasher: inout Hasher) {
        switch self {
        case .exercise:
            hasher.combine(0)
        case .focusBlock(let focusType):
            hasher.combine(1)
            hasher.combine(focusType)
        case .recovery(let recoveryType):
            hasher.combine(2)
            hasher.combine(recoveryType)
        }
    }
}

enum RecoveryType: Equatable, Hashable {
    case meditation
    case music
    case reading
    
    var displayName: String {
        switch self {
        case .meditation: return "Meditation"
        case .music: return "Music"
        case .reading: return "Reading"
        }
    }
}

struct DopamineEffect {
    let baseBoost: Double
    let duration: TimeInterval
    let decayType: DecayType
}

enum DecayType {
    case linear
    case exponential
}

