import Foundation
import CloudKit

// MARK: - Family Member CloudKit Extensions

extension FamilyMemberActivity {
    /// Convert to CloudKit record
    func toCKRecord() throws -> CKRecord {
        let record = CKRecord(recordType: "FamilyMember", recordID: CKRecord.ID(recordName: id))
        
        record["name"] = name
        record["avatar"] = avatar
        record["email"] = email
        record["relationship"] = relationship
        record["isCurrentUser"] = isCurrentUser
        record["colorName"] = colorName
        record["timeZoneIdentifier"] = timeZoneIdentifier
        
        // Encode energy curve and activities as JSON
        if let energyData = try? JSONEncoder().encode(energyCurve) {
            record["energyCurve"] = energyData
        }
        if let activitiesData = try? JSONEncoder().encode(activities) {
            record["activities"] = activitiesData
        }
        
        record["totalActivities"] = totalActivities
        record["waterCount"] = waterCount
        record["mealCount"] = mealCount
        record["workoutCount"] = workoutCount
        record["exerciseMinutes"] = exerciseMinutes
        record["sleepHours"] = sleepHours
        record["lightMinutes"] = lightMinutes
        record["movementMinutes"] = movementMinutes
        record["focusMinutes"] = focusMinutes
        record["recoveryMinutes"] = recoveryMinutes
        record["coffeeCount"] = coffeeCount
        if let lastUpdated = lastUpdated {
            record["lastUpdated"] = lastUpdated
        }
        
        // Store wake/sleep times if present
        if let wakeTime = wakeTime {
            record["wakeTime"] = wakeTime
        }
        if let sleepTime = sleepTime {
            record["sleepTime"] = sleepTime
        }
        
        // Store nudge if present
        if let nudge = needsNudge, let nudgeData = try? JSONEncoder().encode(nudge) {
            record["needsNudge"] = nudgeData
        }

        // Store owned challenges
        if let challengesData = try? JSONEncoder().encode(ownedChallenges) {
            record["ownedChallenges"] = challengesData
        }

        // Store participating challenge IDs (only if not empty to avoid CloudKit errors)
        if !participatingChallengeIds.isEmpty {
            record["participatingChallengeIds"] = participatingChallengeIds
        }

        return record
    }
}

extension CKRecord {
    /// Convert CloudKit record to FamilyMemberActivity
    func toFamilyMember() throws -> FamilyMemberActivity {
        guard let name = self["name"] as? String,
              let avatar = self["avatar"] as? String,
              let relationship = self["relationship"] as? String else {
            throw CloudKitError.invalidRecord
        }
        
        let email = self["email"] as? String
        let isCurrentUser = self["isCurrentUser"] as? Bool ?? false
        let colorName = self["colorName"] as? String ?? "blue"
        
        // Decode energy curve and activities
        var energyCurve: [EnergyPoint] = []
        if let energyData = self["energyCurve"] as? Data,
           let decoded = try? JSONDecoder().decode([EnergyPoint].self, from: energyData) {
            energyCurve = decoded
        }
        
        var activities: [HealthAction] = []
        if let activitiesData = self["activities"] as? Data,
           let decoded = try? JSONDecoder().decode([HealthAction].self, from: activitiesData) {
            activities = decoded
        }
        
        let totalActivities = self["totalActivities"] as? Int ?? 0
        let waterCount = self["waterCount"] as? Int ?? 0
        let mealCount = self["mealCount"] as? Int ?? 0
        let workoutCount = self["workoutCount"] as? Int ?? 0
        
        // New metrics with backward compatibility
        let exerciseMinutes = self["exerciseMinutes"] as? Int ?? 0
        let sleepHours = self["sleepHours"] as? Double ?? 0.0
        let lightMinutes = self["lightMinutes"] as? Int ?? 0
        let movementMinutes = self["movementMinutes"] as? Int ?? 0
        let focusMinutes = self["focusMinutes"] as? Int ?? 0
        let recoveryMinutes = self["recoveryMinutes"] as? Int ?? 0
        let coffeeCount = self["coffeeCount"] as? Int ?? 0
        let wakeTime = self["wakeTime"] as? Date
        let sleepTime = self["sleepTime"] as? Date
        let timeZoneIdentifier = self["timeZoneIdentifier"] as? String ?? TimeZone.current.identifier
        let lastUpdated = self["lastUpdated"] as? Date
        
        // Decode nudge if present
        var nudge: NudgeData? = nil
        if let nudgeData = self["needsNudge"] as? Data,
           let decoded = try? JSONDecoder().decode(NudgeData.self, from: nudgeData) {
            nudge = decoded
        }

        // Decode owned challenges
        var ownedChallenges: [FamilyChallenge] = []
        if let challengesData = self["ownedChallenges"] as? Data,
           let decoded = try? JSONDecoder().decode([FamilyChallenge].self, from: challengesData) {
            ownedChallenges = decoded
        }

        // Decode participating challenge IDs
        let participatingChallengeIds = self["participatingChallengeIds"] as? [String] ?? []

        return FamilyMemberActivity(
            id: recordID.recordName,
            name: name,
            avatar: avatar,
            email: email,
            relationship: relationship,
            isCurrentUser: isCurrentUser,
            energyCurve: energyCurve,
            activities: activities,
            totalActivities: totalActivities,
            waterCount: waterCount,
            mealCount: mealCount,
            workoutCount: workoutCount,
            exerciseMinutes: exerciseMinutes,
            sleepHours: sleepHours,
            lightMinutes: lightMinutes,
            movementMinutes: movementMinutes,
            focusMinutes: focusMinutes,
            recoveryMinutes: recoveryMinutes,
            coffeeCount: coffeeCount,
            wakeTime: wakeTime,
            sleepTime: sleepTime,
            needsNudge: nudge,
            colorName: colorName,
            timeZoneIdentifier: timeZoneIdentifier,
            lastUpdated: lastUpdated,
            ownedChallenges: ownedChallenges,
            participatingChallengeIds: participatingChallengeIds
        )
    }
}

// MARK: - Family Invite CloudKit Extensions

extension FamilyInvite {
    /// Convert to CloudKit record
    func toCKRecord() throws -> CKRecord {
        // Use invite token as record name for direct lookup without queries
        let record = CKRecord(recordType: "FamilyInvite", recordID: CKRecord.ID(recordName: inviteToken))
        
        record["id"] = id
        record["inviterId"] = inviterId
        record["inviterName"] = inviterName
        record["inviteeEmail"] = inviteeEmail
        record["inviteeName"] = inviteeName
        record["relationship"] = relationship
        record["status"] = status.rawValue
        record["createdAt"] = createdAt
        record["respondedAt"] = respondedAt
        record["inviteToken"] = inviteToken
        
        return record
    }
}

extension CKRecord {
    /// Convert CloudKit record to FamilyInvite
    func toFamilyInvite() throws -> FamilyInvite {
        guard let id = self["id"] as? String,
              let inviterId = self["inviterId"] as? String,
              let inviterName = self["inviterName"] as? String,
              let inviteeEmail = self["inviteeEmail"] as? String,
              let relationship = self["relationship"] as? String,
              let statusString = self["status"] as? String,
              let status = FamilyInvite.InviteStatus(rawValue: statusString),
              let createdAt = self["createdAt"] as? Date,
              let inviteToken = self["inviteToken"] as? String else {
            throw CloudKitError.invalidRecord
        }

        let inviteeName = self["inviteeName"] as? String
        let respondedAt = self["respondedAt"] as? Date

        return FamilyInvite(
            id: id,
            inviterId: inviterId,
            inviterName: inviterName,
            inviteeEmail: inviteeEmail,
            inviteeName: inviteeName,
            relationship: relationship,
            status: status,
            createdAt: createdAt,
            respondedAt: respondedAt,
            inviteToken: inviteToken
        )
    }
}

// MARK: - Family Challenge CloudKit Extensions

extension FamilyChallenge {
    /// Convert to CloudKit record
    func toCKRecord() throws -> CKRecord {
        let record = CKRecord(recordType: "FamilyChallenge", recordID: CKRecord.ID(recordName: id))
        
        record["title"] = title
        record["description"] = description
        record["emoji"] = emoji
        record["challengeType"] = challengeType.rawValue
        record["targetValue"] = targetValue
        record["targetType"] = targetType.rawValue
        record["progress"] = progress
        record["progressPercentage"] = progressPercentage
        record["participants"] = participants
        record["endDate"] = endDate
        record["createdAt"] = createdAt
        
        return record
    }
}

extension CKRecord {
    /// Convert CloudKit record to FamilyChallenge
    func toFamilyChallenge() throws -> FamilyChallenge {
        guard let title = self["title"] as? String,
              let description = self["description"] as? String,
              let emoji = self["emoji"] as? String,
              let progress = self["progress"] as? Double,
              let progressPercentage = self["progressPercentage"] as? Int,
              let participants = self["participants"] as? [String],
              let endDate = self["endDate"] as? Date else {
            throw CloudKitError.invalidRecord
        }
        
        // Handle new fields with backward compatibility
        let challengeTypeString = self["challengeType"] as? String ?? "hydration"
        let challengeType = ChallengeType(rawValue: challengeTypeString) ?? .hydration
        let targetValue = self["targetValue"] as? Int ?? challengeType.defaultTarget
        let targetTypeString = self["targetType"] as? String
        let targetType = targetTypeString.flatMap { ChallengeTargetType(rawValue: $0) } ?? (challengeType.isStreakType ? .streak : .count)
        let createdAt = self["createdAt"] as? Date ?? Date()
        
        return FamilyChallenge(
            id: recordID.recordName,
            title: title,
            description: description,
            emoji: emoji,
            challengeType: challengeType,
            targetValue: targetValue,
            targetType: targetType,
            progress: progress,
            progressPercentage: progressPercentage,
            participants: participants,
            endDate: endDate,
            createdAt: createdAt
        )
    }
}

// MARK: - Nudge Data CloudKit Extensions

extension NudgeData {
    /// Convert to CloudKit record
    func toCKRecord(recipientId: String) throws -> CKRecord {
        let record = CKRecord(recordType: "Nudge", recordID: CKRecord.ID(recordName: UUID().uuidString))
        
        record["recipientId"] = recipientId
        record["type"] = type.rawValue
        record["message"] = message
        record["timestamp"] = timestamp
        
        return record
    }
}

extension CKRecord {
    /// Convert CloudKit record to NudgeData
    func toNudgeData() throws -> NudgeData {
        guard let typeString = self["type"] as? String,
              let type = HealthActionType(rawValue: typeString),
              let message = self["message"] as? String,
              let timestamp = self["timestamp"] as? Date else {
            throw CloudKitError.invalidRecord
        }
        
        return NudgeData(type: type, message: message, timestamp: timestamp)
    }
}

// MARK: - Family Member Public Sync CloudKit Extensions

extension FamilyMemberActivity {
    /// Convert to public sync CloudKit record for cross-user data sharing via public DB.
    /// Excludes private fields (email, ownedChallenges, participatingChallengeIds, needsNudge).
    func toPublicSyncRecord() throws -> CKRecord {
        let record = CKRecord(recordType: "FamilyMemberSync", recordID: CKRecord.ID(recordName: id))
        
        record["name"] = name
        record["avatar"] = avatar
        record["colorName"] = colorName
        record["timeZoneIdentifier"] = timeZoneIdentifier
        
        if let energyData = try? JSONEncoder().encode(energyCurve) {
            record["energyCurve"] = energyData
        }
        if let activitiesData = try? JSONEncoder().encode(activities) {
            record["activities"] = activitiesData
        }
        
        record["totalActivities"] = totalActivities
        record["waterCount"] = waterCount
        record["mealCount"] = mealCount
        record["workoutCount"] = workoutCount
        record["exerciseMinutes"] = exerciseMinutes
        record["sleepHours"] = sleepHours
        record["lightMinutes"] = lightMinutes
        record["movementMinutes"] = movementMinutes
        record["focusMinutes"] = focusMinutes
        record["recoveryMinutes"] = recoveryMinutes
        record["coffeeCount"] = coffeeCount
        record["lastUpdated"] = Date()
        
        if let wakeTime = wakeTime {
            record["wakeTime"] = wakeTime
        }
        if let sleepTime = sleepTime {
            record["sleepTime"] = sleepTime
        }
        
        return record
    }
}

extension CKRecord {
    /// Convert public sync CloudKit record to FamilyMemberActivity
    func toFamilyMemberFromSync() throws -> FamilyMemberActivity {
        guard let name = self["name"] as? String else {
            throw CloudKitError.invalidRecord
        }
        
        let avatar = self["avatar"] as? String ?? "👤"
        let colorName = self["colorName"] as? String ?? "blue"
        let timeZoneIdentifier = self["timeZoneIdentifier"] as? String ?? TimeZone.current.identifier
        
        var energyCurve: [EnergyPoint] = []
        if let energyData = self["energyCurve"] as? Data,
           let decoded = try? JSONDecoder().decode([EnergyPoint].self, from: energyData) {
            energyCurve = decoded
        }
        
        var activities: [HealthAction] = []
        if let activitiesData = self["activities"] as? Data,
           let decoded = try? JSONDecoder().decode([HealthAction].self, from: activitiesData) {
            activities = decoded
        }
        
        return FamilyMemberActivity(
            id: recordID.recordName,
            name: name,
            avatar: avatar,
            relationship: "Family",
            isCurrentUser: false,
            energyCurve: energyCurve,
            activities: activities,
            totalActivities: self["totalActivities"] as? Int ?? 0,
            waterCount: self["waterCount"] as? Int ?? 0,
            mealCount: self["mealCount"] as? Int ?? 0,
            workoutCount: self["workoutCount"] as? Int ?? 0,
            exerciseMinutes: self["exerciseMinutes"] as? Int ?? 0,
            sleepHours: self["sleepHours"] as? Double ?? 0.0,
            lightMinutes: self["lightMinutes"] as? Int ?? 0,
            movementMinutes: self["movementMinutes"] as? Int ?? 0,
            focusMinutes: self["focusMinutes"] as? Int ?? 0,
            recoveryMinutes: self["recoveryMinutes"] as? Int ?? 0,
            coffeeCount: self["coffeeCount"] as? Int ?? 0,
            wakeTime: self["wakeTime"] as? Date,
            sleepTime: self["sleepTime"] as? Date,
            colorName: colorName,
            timeZoneIdentifier: timeZoneIdentifier,
            lastUpdated: self["lastUpdated"] as? Date
        )
    }
}

// MARK: - Public Nudge CloudKit Extensions

extension NudgeData {
    /// Convert to public CloudKit record for cross-user nudge delivery
    func toPublicCKRecord(recipientId: String, senderId: String, senderName: String) throws -> CKRecord {
        let record = CKRecord(recordType: "PublicNudge", recordID: CKRecord.ID(recordName: UUID().uuidString))
        
        record["recipientId"] = recipientId
        record["senderId"] = senderId
        record["senderName"] = senderName
        record["type"] = type.rawValue
        record["message"] = message
        record["timestamp"] = timestamp
        
        return record
    }
}

// MARK: - Historical Energy Score CloudKit Extensions

extension HistoricalEnergyScore {
    /// Convert to CloudKit record
    /// Uses dateKey-hour as record name for efficient lookup
    func toCKRecord() throws -> CKRecord {
        let recordID = CKRecord.ID(recordName: "\(dateKey)-\(hour)")
        let record = CKRecord(recordType: "HistoricalEnergyScore", recordID: recordID)
        
        record["date"] = date
        record["hour"] = hour
        record["energyScore"] = energyScore
        record["timestamp"] = timestamp
        record["dateKey"] = dateKey
        if let method = calculationMethod {
            record["calculationMethod"] = method
        }
        
        return record
    }
}

extension CKRecord {
    /// Convert CloudKit record to HistoricalEnergyScore
    func toHistoricalEnergyScore() throws -> HistoricalEnergyScore {
        guard let date = self["date"] as? Date,
              let hour = self["hour"] as? Int,
              let energyScore = self["energyScore"] as? Double,
              let timestamp = self["timestamp"] as? Date else {
            throw CloudKitError.invalidRecord
        }
        
        let calculationMethod = self["calculationMethod"] as? String
        
        return HistoricalEnergyScore(
            date: date,
            hour: hour,
            energyScore: energyScore,
            timestamp: timestamp,
            calculationMethod: calculationMethod
        )
    }
}

// MARK: - Historical Health Action CloudKit Extensions

extension HistoricalHealthAction {
    /// Convert to CloudKit record
    /// Uses dateKey-hour-minute-timestamp as record name to allow multiple actions per hour
    /// This creates a unique ID based on the action's properties
    func toCKRecord() throws -> CKRecord {
        // Create deterministic record ID from action properties
        let timestampString = String(format: "%.0f", timestamp.timeIntervalSince1970)
        let recordID = CKRecord.ID(recordName: "\(dateKey)-\(hour)-\(minute)-\(timestampString)")
        let record = CKRecord(recordType: "HistoricalHealthAction", recordID: recordID)
        
        record["date"] = date
        record["hour"] = hour
        record["minute"] = minute
        record["type"] = type.rawValue
        record["icon"] = icon
        record["timestamp"] = timestamp
        record["dateKey"] = dateKey
        if let metadata = metadata, let metadataData = try? JSONEncoder().encode(metadata) {
            record["metadata"] = metadataData
        }
        
        return record
    }
}

extension CKRecord {
    /// Convert CloudKit record to HistoricalHealthAction
    func toHistoricalHealthAction() throws -> HistoricalHealthAction {
        guard let date = self["date"] as? Date,
              let hour = self["hour"] as? Int,
              let minute = self["minute"] as? Int,
              let typeString = self["type"] as? String,
              let type = HealthActionType(rawValue: typeString),
              let icon = self["icon"] as? String,
              let timestamp = self["timestamp"] as? Date else {
            throw CloudKitError.invalidRecord
        }
        
        var metadata: [String: String]? = nil
        if let metadataData = self["metadata"] as? Data,
           let decoded = try? JSONDecoder().decode([String: String].self, from: metadataData) {
            metadata = decoded
        }
        
        return HistoricalHealthAction(
            date: date,
            hour: hour,
            minute: minute,
            type: type,
            icon: icon,
            timestamp: timestamp,
            metadata: metadata
        )
    }
}

// MARK: - User Preferences CloudKit Extensions

/// Data structure for syncing user preferences to CloudKit
struct UserPreferencesData {
    let userName: String
    let userEmail: String?
    let wakeTime: Date
    let sleepTime: Date
    let workStartTime: Date
    let workEndTime: Date
    let preferredMealStartTime: Date?
    let userAge: Int?
    let personalEnergyPeaks: [Int]
    let personalEnergySlugs: [Int]
    let highEnergyActivities: [String]
    let primaryEnergyProblem: OnboardingEnergyProblem?
    let hasCompletedOnboarding: Bool
    let currentStep: Int
    let hydrationRemindersEnabled: Bool
    let progressNudgesEnabled: Bool
    let familyDataSharingConsent: Bool
    let familyPrivacyConsentDate: Date?
    let hasGeneratedMagicMoment: Bool
    let hasCreatedFirstFocusBlock: Bool
    let onboardingCompletionDate: Date?
    let performanceProfile: UserPerformanceProfile?
    let magicMomentResult: EnergyPrediction?
    let typicalDay: UserTypicalDay?  // ✅ NEW: User's typical weekday schedule
    let lastUpdated: Date?
}

extension UserPreferencesData {
    /// Create from CloudKit record
    init(from record: CKRecord) throws {
        guard let userName = record["userName"] as? String,
              let wakeTime = record["wakeTime"] as? Date,
              let sleepTime = record["sleepTime"] as? Date,
              let workStartTime = record["workStartTime"] as? Date,
              let workEndTime = record["workEndTime"] as? Date else {
            throw CloudKitError.invalidRecord
        }
        
        self.userName = userName
        self.userEmail = record["userEmail"] as? String
        self.wakeTime = wakeTime
        self.sleepTime = sleepTime
        self.workStartTime = workStartTime
        self.workEndTime = workEndTime
        self.preferredMealStartTime = record["preferredMealStartTime"] as? Date
        self.userAge = record["userAge"] as? Int
        self.personalEnergyPeaks = record["personalEnergyPeaks"] as? [Int] ?? []
        self.personalEnergySlugs = record["personalEnergySlugs"] as? [Int] ?? []
        self.highEnergyActivities = record["highEnergyActivities"] as? [String] ?? []
        self.hasCompletedOnboarding = record["hasCompletedOnboarding"] as? Bool ?? false
        self.currentStep = record["currentStep"] as? Int ?? 0
        self.hydrationRemindersEnabled = record["hydrationRemindersEnabled"] as? Bool ?? true
        self.progressNudgesEnabled = record["progressNudgesEnabled"] as? Bool ?? true
        self.familyDataSharingConsent = record["familyDataSharingConsent"] as? Bool ?? false
        self.familyPrivacyConsentDate = record["familyPrivacyConsentDate"] as? Date
        self.hasGeneratedMagicMoment = record["hasGeneratedMagicMoment"] as? Bool ?? false
        self.hasCreatedFirstFocusBlock = record["hasCreatedFirstFocusBlock"] as? Bool ?? false
        self.onboardingCompletionDate = record["onboardingCompletionDate"] as? Date
        self.lastUpdated = record["lastUpdated"] as? Date
        
        // Decode complex objects
        if let primaryEnergyProblemData = record["primaryEnergyProblem"] as? Data,
           let problem = try? JSONDecoder().decode(OnboardingEnergyProblem.self, from: primaryEnergyProblemData) {
            self.primaryEnergyProblem = problem
        } else {
            self.primaryEnergyProblem = nil
        }
        
        if let performanceProfileData = record["performanceProfile"] as? Data,
           let profile = try? JSONDecoder().decode(UserPerformanceProfile.self, from: performanceProfileData) {
            self.performanceProfile = profile
        } else {
            self.performanceProfile = nil
        }
        
        if let magicMomentData = record["magicMomentResult"] as? Data,
           let result = try? JSONDecoder().decode(EnergyPrediction.self, from: magicMomentData) {
            self.magicMomentResult = result
        } else {
            self.magicMomentResult = nil
        }
        
        // ✅ NEW: Decode typical day schedule
        if let typicalDayData = record["typicalDay"] as? Data,
           let day = try? JSONDecoder().decode(UserTypicalDay.self, from: typicalDayData) {
            self.typicalDay = day
        } else {
            self.typicalDay = nil
        }
    }
}


