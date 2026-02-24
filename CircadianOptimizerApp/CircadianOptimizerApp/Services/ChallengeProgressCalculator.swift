import Foundation

// MARK: - Challenge Progress Calculator
/// Automatically calculates challenge progress from family member activities
class ChallengeProgressCalculator {
    static let shared = ChallengeProgressCalculator()
    private let streakService = ChallengeStreakService.shared
    
    private init() {}
    
    /// Calculate progress for a challenge based on participant activities
    /// - Parameters:
    ///   - challenge: The challenge to calculate progress for
    ///   - members: All family members (to get participant data)
    /// - Returns: Updated challenge with calculated progress
    func calculateProgress(
        for challenge: FamilyChallenge,
        members: [FamilyMemberActivity]
    ) -> FamilyChallenge {
        // If challenge was just created (within last hour) and has 0% progress, keep it at 0%
        // This prevents newly created challenges from showing complete immediately
        let calendar = Calendar.current
        let now = Date()
        let challengeCreatedAt = challenge.createdAt
        let hoursSinceCreation = calendar.dateComponents([.hour], from: challengeCreatedAt, to: now).hour ?? 0
        
        if hoursSinceCreation < 1 && challenge.progress == 0.0 && challenge.progressPercentage == 0 {
            AppLogger.info("[ChallengeProgress] Challenge '\(challenge.title)' was just created (within last hour), keeping at 0% progress", category: .general)
            return challenge
        }
        
        // Get only participating members
        let participatingMembers = members.filter { member in
            challenge.participants.contains(member.id)
        }
        
        AppLogger.info("[ChallengeProgress] calculateProgress for '\(challenge.title)' - participants: \(challenge.participants.count), found members: \(participatingMembers.count)", category: .general)
        
        guard !participatingMembers.isEmpty else {
            AppLogger.warning("[ChallengeProgress] No participating members found for challenge '\(challenge.title)'", category: .general)
            return challenge
        }
        
        let progress: Double
        let progressPercentage: Int
        
        if challenge.targetType == .competitive {
            // Competitive: no target-based progress — progress stays 0 until time expires
            let totalValue = calculateTotalValue(
                type: challenge.challengeType,
                members: participatingMembers
            )
            // Store raw total in progress field for reference, but percentage stays 0
            // The challenge only "completes" when endDate passes
            progress = Double(totalValue)
            progressPercentage = 0
            AppLogger.info("[ChallengeProgress] Competitive challenge '\(challenge.title)': total=\(totalValue)", category: .general)
        } else if challenge.targetType == .streak {
            AppLogger.info("[ChallengeProgress] Calculating streak progress for '\(challenge.title)'", category: .general)
            let streakResult = calculateStreakProgress(
                challenge: challenge,
                members: participatingMembers
            )
            progress = streakResult.progress
            progressPercentage = streakResult.progressPercentage
            AppLogger.info("[ChallengeProgress] Streak result: \(progressPercentage)% (progress: \(progress))", category: .general)
        } else {
            AppLogger.info("[ChallengeProgress] Calculating count-based progress for '\(challenge.title)' (type: \(challenge.challengeType.rawValue), target: \(challenge.targetValue))", category: .general)
            let totalValue = calculateTotalValue(
                type: challenge.challengeType,
                members: participatingMembers
            )
            AppLogger.info("[ChallengeProgress] Total value calculated: \(totalValue) (target: \(challenge.targetValue))", category: .general)
            progress = min(1.0, Double(totalValue) / Double(challenge.targetValue))
            progressPercentage = Int(progress * 100)
            AppLogger.info("[ChallengeProgress] Progress calculated: \(progressPercentage)% (progress: \(progress), formula: \(totalValue)/\(challenge.targetValue))", category: .general)
        }
        
        // Return updated challenge
        let updatedChallenge = FamilyChallenge(
            id: challenge.id,
            title: challenge.title,
            description: challenge.description,
            emoji: challenge.emoji,
            challengeType: challenge.challengeType,
            targetValue: challenge.targetValue,
            targetType: challenge.targetType,
            progress: progress,
            progressPercentage: progressPercentage,
            participants: challenge.participants,
            endDate: challenge.endDate,
            createdAt: challenge.createdAt
        )
        
        AppLogger.info("[ChallengeProgress] Returning updated challenge '\(updatedChallenge.title)': progress=\(updatedChallenge.progress), progressPercentage=\(updatedChallenge.progressPercentage)%, target=\(updatedChallenge.targetValue)", category: .general)
        
        return updatedChallenge
    }
    
    /// Calculate streak progress
    private func calculateStreakProgress(
        challenge: FamilyChallenge,
        members: [FamilyMemberActivity]
    ) -> (progress: Double, progressPercentage: Int) {
        var memberStreaks: [Int] = []
        
        for member in members {
            // Check if today's target was met
            let todayMet = streakService.checkTodayTargetMet(challenge: challenge, member: member)
            
            // Update streak
            streakService.updateMemberStreak(challenge: challenge, member: member, todayMet: todayMet)
            
            // Get current streak
            let currentStreak = streakService.getCurrentStreak(challengeId: challenge.id, memberId: member.id)
            memberStreaks.append(currentStreak)
        }
        
        // Overall challenge progress = average of all member streaks / target
        let averageStreak = memberStreaks.isEmpty ? 0 : memberStreaks.reduce(0, +) / memberStreaks.count
        let progress = min(1.0, Double(averageStreak) / Double(challenge.targetValue))
        let progressPercentage = Int(progress * 100)
        
        return (progress, progressPercentage)
    }
    
    /// Calculate total value across all participants for a challenge type
    private func calculateTotalValue(
        type: ChallengeType,
        members: [FamilyMemberActivity]
    ) -> Int {
        AppLogger.info("[ChallengeProgress] calculateTotalValue for type: \(type.rawValue) with \(members.count) members", category: .general)
        
        let result: Int
        
        switch type {
        case .hydration:
            // Sum all water counts (now in ml)
            let values = members.map { $0.waterCount }
            AppLogger.info("[ChallengeProgress] Hydration values: \(values) = \(values.reduce(0, +))ml", category: .general)
            result = members.reduce(0) { $0 + $1.waterCount }
            
        case .meals:
            // Sum all meal counts
            let values = members.map { $0.mealCount }
            AppLogger.info("[ChallengeProgress] Meals values: \(values) = \(values.reduce(0, +)) meals", category: .general)
            result = members.reduce(0) { $0 + $1.mealCount }
            
        case .exercise:
            // Sum all exercise minutes
            let values = members.map { $0.exerciseMinutes }
            AppLogger.info("[ChallengeProgress] Exercise values: \(values) = \(values.reduce(0, +))min", category: .general)
            result = members.reduce(0) { $0 + $1.exerciseMinutes }
            
        case .sleep:
            // Sum all sleep hours (convert to minutes for calculation)
            let values = members.map { $0.sleepHours }
            let totalHours = members.reduce(0.0) { $0 + $1.sleepHours }
            let totalMinutes = Int(totalHours * 60)
            AppLogger.info("[ChallengeProgress] Sleep values: \(values) hours = \(totalHours)h total = \(totalMinutes)min", category: .general)
            result = totalMinutes
            
        case .light:
            // Sum all light exposure minutes
            let values = members.map { $0.lightMinutes }
            AppLogger.info("[ChallengeProgress] Light values: \(values) = \(values.reduce(0, +))min", category: .general)
            result = members.reduce(0) { $0 + $1.lightMinutes }
            
        case .movement:
            // Sum all movement minutes
            let values = members.map { $0.movementMinutes }
            AppLogger.info("[ChallengeProgress] Movement values: \(values) = \(values.reduce(0, +))min", category: .general)
            result = members.reduce(0) { $0 + $1.movementMinutes }
            
        case .focus:
            // Sum all focus minutes
            let values = members.map { $0.focusMinutes }
            AppLogger.info("[ChallengeProgress] Focus values: \(values) = \(values.reduce(0, +))min", category: .general)
            result = members.reduce(0) { $0 + $1.focusMinutes }
            
        case .recovery:
            // Sum all recovery minutes
            let values = members.map { $0.recoveryMinutes }
            AppLogger.info("[ChallengeProgress] Recovery values: \(values) = \(values.reduce(0, +))min", category: .general)
            result = members.reduce(0) { $0 + $1.recoveryMinutes }
            
        case .coffee:
            // Sum all coffee counts
            let values = members.map { $0.coffeeCount }
            AppLogger.info("[ChallengeProgress] Coffee values: \(values) = \(values.reduce(0, +)) cups", category: .general)
            result = members.reduce(0) { $0 + $1.coffeeCount }
            
        case .wakeTime, .sleepTime:
            // For time challenges, count how many members met the target
            // Note: This requires the challenge's targetValue to be passed, but we don't have it here
            // This case shouldn't be called for time challenges in count mode
            // Time challenges are typically streak-based or handled differently
            AppLogger.warning("[ChallengeProgress] Time challenge type \(type.rawValue) not handled in calculateTotalValue", category: .general)
            result = 0
            
        default:
            // For streak types, this shouldn't be called (handled separately)
            AppLogger.warning("[ChallengeProgress] Unknown challenge type: \(type.rawValue)", category: .general)
            result = 0
        }
        
        AppLogger.info("[ChallengeProgress] calculateTotalValue result: \(result)", category: .general)
        return result
    }
    
    /// Check if time target was met
    /// Uses the member's timezone to correctly interpret their wake/sleep times
    private func checkTimeTargetMet(type: ChallengeType, member: FamilyMemberActivity, targetMinutes: Int) -> Bool {
        let calendar = member.memberCalendar
        
        if type == .wakeTime, let wakeTime = member.wakeTime {
            let memberMinutes = calendar.component(.hour, from: wakeTime) * 60 + calendar.component(.minute, from: wakeTime)
            return memberMinutes <= targetMinutes
        } else if type == .sleepTime, let sleepTime = member.sleepTime {
            let memberMinutes = calendar.component(.hour, from: sleepTime) * 60 + calendar.component(.minute, from: sleepTime)
            return memberMinutes <= targetMinutes
        }
        
        return false
    }
    
    /// Get individual member contributions for a challenge
    func getMemberContributions(
        for challenge: FamilyChallenge,
        members: [FamilyMemberActivity]
    ) -> [(memberId: String, memberName: String, contribution: Int, contributionString: String)] {
        let participatingMembers = members.filter { member in
            challenge.participants.contains(member.id)
        }
        
        return participatingMembers.map { member in
            let contribution: Int
            let contributionString: String
            
            if challenge.targetType == .streak {
                contribution = streakService.getCurrentStreak(challengeId: challenge.id, memberId: member.id)
                contributionString = "\(contribution) days"
            } else {
                switch challenge.challengeType {
                case .hydration:
                    contribution = member.waterCount
                    contributionString = "\(contribution)ml"
                case .meals:
                    contribution = member.mealCount
                    contributionString = "\(contribution) meals"
                case .exercise:
                    contribution = member.exerciseMinutes
                    contributionString = "\(contribution) min"
                case .sleep:
                    contribution = Int(member.sleepHours)
                    contributionString = String(format: "%.1f hours", member.sleepHours)
                case .light:
                    contribution = member.lightMinutes
                    contributionString = "\(contribution) min"
                case .movement:
                    contribution = member.movementMinutes
                    contributionString = "\(contribution) min"
                case .focus:
                    contribution = member.focusMinutes
                    contributionString = "\(contribution) min"
                case .recovery:
                    contribution = member.recoveryMinutes
                    contributionString = "\(contribution) min"
                case .coffee:
                    contribution = member.coffeeCount
                    contributionString = "\(contribution) cups"
                case .wakeTime:
                    if let wakeTime = member.wakeTime {
                        let formatter = DateFormatter()
                        formatter.dateFormat = "h:mm a"
                        formatter.timeZone = member.memberTimeZone
                        contributionString = formatter.string(from: wakeTime)
                        let cal = member.memberCalendar
                        contribution = cal.component(.hour, from: wakeTime) * 60 + cal.component(.minute, from: wakeTime)
                    } else {
                        contribution = 0
                        contributionString = "Not set"
                    }
                case .sleepTime:
                    if let sleepTime = member.sleepTime {
                        let formatter = DateFormatter()
                        formatter.dateFormat = "h:mm a"
                        formatter.timeZone = member.memberTimeZone
                        contributionString = formatter.string(from: sleepTime)
                        let cal = member.memberCalendar
                        contribution = cal.component(.hour, from: sleepTime) * 60 + cal.component(.minute, from: sleepTime)
                    } else {
                        contribution = 0
                        contributionString = "Not set"
                    }
                default:
                    contribution = 0
                    contributionString = "N/A"
                }
            }
            
            return (
                memberId: member.id,
                memberName: member.name,
                contribution: contribution,
                contributionString: contributionString
            )
        }
    }
}

