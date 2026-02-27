import Foundation

// MARK: - Activity-Specific Energy Profiles

struct ActivityFatigueBaseline: Codable {
    let activityId: String

    /// User's response: "1-2", "3-4", or "5+" representing duration-based fatigue capacity
    var maxBlocksBeforeFatigue: String = "3-4"

    /// Activity-specific custom answer (varies by activity type)
    var customAnswer: String = ""

    /// Timestamp when this baseline was set
    var createdDate: Date = Date()

    /// How many times user has done this activity (for confidence scoring)
    var practiceCount: Int = 0

    enum CodingKeys: String, CodingKey {
        case activityId
        case maxBlocksBeforeFatigue
        case customAnswer
        case createdDate
        case practiceCount
    }
}

// MARK: - Dopamine Profile

/// User's personalized dopamine response patterns from onboarding
struct DopamineBaseline: Codable {
    /// Runner's High Sensitivity: how exercise affects energy
    var exerciseSensitivity: String = ""  // "exhausted", "same", "energized", "buzzing"
    
    /// Winner Effect Sensitivity: how task completion affects motivation
    var winnerEffectSensitivity: String = ""  // "relief", "satisfaction", "keep_going"
    
    /// Novelty Seeking: how new projects/skills affect energy
    var noveltySeeking: String = ""  // "anxious", "neutral", "excited"

    /// When this baseline was set
    var createdDate: Date = Date()

    enum CodingKeys: String, CodingKey {
        case exerciseSensitivity
        case winnerEffectSensitivity
        case noveltySeeking
        case createdDate
    }
}

/// User-specific sensitivity multipliers for dopamine calculations
struct DopamineSensitivityProfile {
    let exerciseSensitivity: Double  // 0.8, 1.0, 1.2, 1.5
    let winnerEffectSensitivity: Double  // 1.0, 1.2, 1.4
    let noveltyBonus: Double  // -0.1 (penalty), 0.0, +0.1 (bonus)
    
    /// Memberwise initializer
    init(exerciseSensitivity: Double, winnerEffectSensitivity: Double, noveltyBonus: Double) {
        self.exerciseSensitivity = exerciseSensitivity
        self.winnerEffectSensitivity = winnerEffectSensitivity
        self.noveltyBonus = noveltyBonus
    }
    
    init(from baseline: DopamineBaseline) {
        // Map exercise responses to multipliers
        switch baseline.exerciseSensitivity {
        case "exhausted": self.exerciseSensitivity = 0.8
        case "same": self.exerciseSensitivity = 1.0
        case "energized": self.exerciseSensitivity = 1.2
        case "buzzing": self.exerciseSensitivity = 1.5
        default: self.exerciseSensitivity = 1.0
        }
        
        // Map winner effect responses
        switch baseline.winnerEffectSensitivity {
        case "relief": self.winnerEffectSensitivity = 1.0
        case "satisfaction": self.winnerEffectSensitivity = 1.2
        case "keep_going": self.winnerEffectSensitivity = 1.4
        default: self.winnerEffectSensitivity = 1.0
        }
        
        // Map novelty seeking to bonus/penalty
        // Use current novelty setting logic: "excited" = bonus, "anxious" = penalty
        switch baseline.noveltySeeking {
        case "anxious": self.noveltyBonus = -0.1  // Routine-based penalty
        case "neutral": self.noveltyBonus = 0.0
        case "excited": self.noveltyBonus = 0.1  // Novelty seeker bonus
        default: self.noveltyBonus = 0.0
        }
    }
    
    /// Default profile for users without onboarding data
    static let `default` = DopamineSensitivityProfile(
        exerciseSensitivity: 1.0,
        winnerEffectSensitivity: 1.0,
        noveltyBonus: 0.0
    )
}

/// Activity-specific dopamine profile (generated from baseline)
struct DopamineProfile {
    let activityType: FocusBlockType

    // Mapping of dopamine sources to weights (0.0-1.0)
    var noveltyWeight: Double = 0.3
    var successWeight: Double = 0.4
    var taskSwitchingWeight: Double = 0.3

    // Activity-specific modifiers
    var noveltyHelpsFocus: Bool = true  // Creative: yes, Deep Work: no
    var successDrivesEngagement: Bool = true
    var taskSwitchingCostMultiplier: Double = 1.0  // Higher = switching hurts more
}

// MARK: - Attention Fatigue State (Real-Time)

struct AttentionFatigueState: Codable {
    var timestamp: Date

    /// Per-activity block count today
    var blocksByActivity: [String: Int] = [:]

    /// Current fatigue level (0.0-1.0, where 1.0 = completely fatigued)
    var currentFatigue: Double = 0.0

    /// Time since last break (minutes)
    var timeSinceLastBreak: Int = 0

    /// Task switches in last 2 hours
    var recentSwitches: Int = 0

    mutating func addBlock(for activityId: String, duration: Int) {
        blocksByActivity[activityId, default: 0] += 1
    }

    mutating func resetDailyCount() {
        blocksByActivity.removeAll()
        currentFatigue = 0.0
    }
}

// MARK: - Dopamine State (Real-Time)

/// Codable wrapper for task switch data
struct TaskSwitch: Codable {
    let from: String
    let to: String
    let timestamp: Date
}

struct DopamineState: Codable {
    var timestamp: Date

    /// Last time each activity type was performed
    var lastActivityTimes: [String: Date] = [:]

    /// Last time specific tasks were performed (enhanced novelty tracking)
    var lastTaskTimes: [String: Date] = [:]  // "Review quarterly report" -> last done

    /// Last time specific projects were worked on
    var lastProjectTimes: [String: Date] = [:] // "Q4 Planning" -> last done

    /// Recent energy ratings (1-5) for success tracking
    var recentRatings: [Double] = []

    /// Task switches in last 2 hours with timestamps
    var recentSwitches: [TaskSwitch] = []

    /// Current success streak (consecutive high-rated blocks)
    var currentStreak: Int = 0

    mutating func recordActivity(_ activityId: String, taskName: String? = nil, projectName: String? = nil, rating: Double? = nil) {
        let now = Date()
        lastActivityTimes[activityId] = now

        // Record enhanced novelty tracking
        if let taskName = taskName, !taskName.isEmpty {
            lastTaskTimes[taskName] = now
        }

        if let projectName = projectName, !projectName.isEmpty {
            lastProjectTimes[projectName] = now
        }

        if let rating = rating {
            recentRatings.append(rating)
            // Keep only last 10 ratings
            if recentRatings.count > 10 {
                recentRatings.removeFirst()
            }

            // Update streak (rating >= 4.0 = success)
            if rating >= 4.0 {
                currentStreak += 1
            } else {
                currentStreak = 0
            }
        }
    }

    mutating func recordTaskSwitch(from: String, to: String) {
        let now = Date()
        recentSwitches.append(TaskSwitch(from: from, to: to, timestamp: now))

        // Keep only switches from last 2 hours
        let twoHoursAgo = now.addingTimeInterval(-2 * 3600)
        recentSwitches.removeAll { $0.timestamp < twoHoursAgo }
    }

    func getNoveltyScore(for activityId: String) -> Double {
        guard let lastTime = lastActivityTimes[activityId] else {
            return 1.0  // Never done = maximum novelty
        }

        let hoursSince = Date().timeIntervalSince(lastTime) / 3600.0

        // Novelty peaks at 2+ hours, diminishes after that
        if hoursSince >= 2.0 {
            return 1.0
        } else if hoursSince >= 0.5 {
            return 0.5 + (hoursSince - 0.5) / 3.0  // 0.5 to 1.0
        } else {
            return 0.0  // Recent = no novelty
        }
    }

    /// Enhanced novelty calculation using task/project/user rating
    func getEnhancedNoveltyScore(
        for activityId: String,
        taskName: String? = nil,
        projectName: String? = nil,
        userNoveltyRating: Double? = nil
    ) -> Double {
        // Priority: User rating > Task similarity > Project similarity > Activity type

        // 1. If user provided explicit novelty rating, use it (highest priority)
        if let userRating = userNoveltyRating {
            return max(0.0, min(1.0, userRating))  // Clamp to 0-1
        }

        // 2. Check task-level novelty (high priority)
        if let taskName = taskName, !taskName.isEmpty {
            if let lastTaskTime = lastTaskTimes[taskName] {
                return calculateTimeBasedNovelty(since: lastTaskTime, multiplier: 1.0)
            } else {
                return 0.9  // New task = high novelty
            }
        }

        // 3. Check project-level novelty (medium priority)
        if let projectName = projectName, !projectName.isEmpty {
            if let lastProjectTime = lastProjectTimes[projectName] {
                return calculateTimeBasedNovelty(since: lastProjectTime, multiplier: 0.7)
            } else {
                return 0.7  // New project = medium-high novelty
            }
        }

        // 4. Fallback to activity type novelty (lowest priority)
        return getNoveltyScore(for: activityId)
    }

    private func calculateTimeBasedNovelty(since lastTime: Date, multiplier: Double) -> Double {
        let hoursSince = Date().timeIntervalSince(lastTime) / 3600.0

        let baseNovelty: Double
        if hoursSince >= 24.0 {       // 1+ days
            baseNovelty = 1.0
        } else if hoursSince >= 8.0 { // 8+ hours
            baseNovelty = 0.8
        } else if hoursSince >= 4.0 { // 4+ hours
            baseNovelty = 0.6
        } else if hoursSince >= 2.0 { // 2+ hours
            baseNovelty = 0.4
        } else if hoursSince >= 0.5 { // 30+ minutes
            baseNovelty = 0.2
        } else {                      // Very recent
            baseNovelty = 0.0
        }

        return baseNovelty * multiplier
    }

    func getSuccessBoost() -> Double {
        guard !recentRatings.isEmpty else { return 0.0 }

        let averageRating = recentRatings.reduce(0, +) / Double(recentRatings.count)
        let streakBoost = min(Double(currentStreak) * 0.1, 0.5)  // Max 0.5 boost

        return (averageRating - 3.0) / 2.0 + streakBoost  // Convert 1-5 to -1 to +1, add streak
    }

    func getSwitchingPenalty() -> Double {
        let switchCount = recentSwitches.count
        return min(Double(switchCount) * 0.1, 0.8)  // Max 80% penalty for lots of switching
    }
}

// MARK: - Prediction Result

struct FocusPredictionResult {
    /// Hour from now (0 = current, 1 = 1 hour from now, etc.)
    let hourOffset: Int

    /// Predicted focus quality (0-100)
    let focusScore: Double

    /// Contributing factors (for user transparency)
    let circadianContribution: Double
    let fatigueContribution: Double
    let dopamineContribution: Double
    let sleepContribution: Double

    /// Recommendation: is this a good time for [activity]?
    func isGoodTimeFor(_ activity: FocusBlockType) -> Bool {
        // Activity-specific thresholds
        let threshold: Double = activity.focusRequirement
        return focusScore >= threshold
    }
}

// MARK: - FocusBlockType Extensions for Focus Requirements

extension FocusBlockType {
    var focusRequirement: Double {
        switch self {
        case .deepWork:
            return 70.0  // Needs high focus
        case .learning:
            return 65.0  // Needs high focus
        case .creative:
            return 60.0  // Moderate focus needed
        case .meeting:
            return 50.0  // Lower focus requirement
        case .admin:
            return 40.0  // Low focus requirement
        case .exercise:
            return 30.0  // Very low focus requirement
        default:
            return 50.0  // Default moderate requirement
        }
    }
}