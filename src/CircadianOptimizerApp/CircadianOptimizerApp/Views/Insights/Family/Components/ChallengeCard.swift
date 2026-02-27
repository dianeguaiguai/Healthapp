import SwiftUI

// MARK: - Challenge Card
/// Card displaying a family challenge with leaderboard
struct ChallengeCard: View {
    let challenge: FamilyChallenge
    let members: [FamilyMemberActivity]
    let onDelete: (() -> Void)?
    
    private var participatingMembers: [FamilyMemberActivity] {
        members.filter { challenge.participants.contains($0.id) }
    }
    
    private var memberContributions: [(member: FamilyMemberActivity, score: Int, scoreString: String)] {
        let calculator = ChallengeProgressCalculator.shared
        let contributions = calculator.getMemberContributions(
            for: challenge,
            members: participatingMembers
        )
        
        return contributions.compactMap { contrib in
            guard let member = participatingMembers.first(where: { $0.id == contrib.memberId }) else {
                return nil
            }
            return (member: member, score: contrib.contribution, scoreString: contrib.contributionString)
        }.sorted { $0.score > $1.score } // Sort by score descending
    }
    
    private var challengeColor: Color {
        challenge.challengeType.color
    }
    
    private var daysRemaining: Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let endDay = calendar.startOfDay(for: challenge.endDate)
        let days = calendar.dateComponents([.day], from: today, to: endDay).day ?? 0
        return max(0, days)
    }
    
    private var currentUserContribution: (member: FamilyMemberActivity, score: Int, scoreString: String)? {
        memberContributions.first(where: { $0.member.isCurrentUser })
    }
    
    private var topMember: (member: FamilyMemberActivity, score: Int, scoreString: String)? {
        memberContributions.first
    }
    
    private var motivationalMessage: String? {
        guard let currentUser = currentUserContribution,
              let top = topMember,
              currentUser.member.id != top.member.id else {
            return nil
        }
        
        let difference = top.score - currentUser.score
        
        if challenge.targetType == .streak {
            return "Keep it up! Only \(difference) more days to catch \(top.member.name)! 💪"
        } else {
            switch challenge.challengeType {
            case .hydration:
                return "So close! Just \(difference)ml more to take the lead! 💧"
            case .exercise:
                return "One more workout and you'll tie with \(top.member.name)! 💪"
            case .meals:
                return "Just \(difference) more meals to catch \(top.member.name)! 🍽️"
            default:
                return "Only \(difference) more to catch \(top.member.name)! 🎯"
            }
        }
    }
    
    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 16) {
                // Header with emoji and time badge
                HStack {
                    Text(challenge.emoji)
                        .font(.system(size: 48))
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 6) {
                        if let onDelete = onDelete {
                            Button(action: { onDelete() }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 14))
                                    .foregroundColor(.red)
                                    .padding(8)
                                    .background(Color.red.opacity(0.1))
                                    .clipShape(Circle())
                            }
                        }
                        
                        HStack(spacing: 4) {
                            Image(systemName: "clock.fill")
                                .font(.system(size: 10))
                            Text("\(daysRemaining) Days Left!")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(challengeColor)
                        .cornerRadius(12)
                        
                        if !challenge.isCompetitive {
                            Text("\(challenge.progressPercentage)%")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(challengeColor)
                        }
                    }
                }
                
                Text(challenge.title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.primary)
                
                Text(challenge.description)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                
                // Leaderboard
                if !memberContributions.isEmpty {
                    VStack(spacing: 10) {
                        let displayMembers = getDisplayMembers()
                        
                        ForEach(Array(displayMembers.enumerated()), id: \.element.member.id) { index, item in
                            LeaderboardEntry(
                                rank: index + 1,
                                member: item.member,
                                score: item.score,
                                scoreString: item.scoreString,
                                isCurrentUser: item.member.isCurrentUser,
                                isFirst: index == 0,
                                color: challengeColor
                            )
                        }
                    }
                } else {
                    Text("No participants yet")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                }
                
                // Progress bar — only for target/streak challenges
                if !challenge.isCompetitive {
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.gray.opacity(0.2))
                                .frame(height: 8)
                            
                            RoundedRectangle(cornerRadius: 4)
                                .fill(
                                    LinearGradient(
                                        colors: [challengeColor, challengeColor.opacity(0.7)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(0, min(1, challenge.progress)) * geometry.size.width, height: 8)
                        }
                    }
                    .frame(height: 8)
                }
                
                if let message = motivationalMessage {
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundColor(challengeColor)
                        .padding(.top, 4)
                }
            }
            .padding(20)
        }
        .frame(width: 320)
        .frame(maxHeight: 500)
        .background(
            ZStack {
                // White base for solid background
                Color.white
                
                // Colored gradient overlay
                LinearGradient(
                    colors: [challengeColor.opacity(0.25), challengeColor.opacity(0.15)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(challengeColor.opacity(0.7), lineWidth: 2)
        )
        .shadow(color: challengeColor.opacity(0.25), radius: 12, y: 4)
    }
    
    private func getDisplayMembers() -> [(member: FamilyMemberActivity, score: Int, scoreString: String)] {
        guard !memberContributions.isEmpty else { return [] }
        
        // Always show top 2, or current user if not in top 2
        let topTwo = Array(memberContributions.prefix(2))
        let currentUser = currentUserContribution
        
        if let currentUser = currentUser,
           !topTwo.contains(where: { $0.member.id == currentUser.member.id }),
           let firstMember = topTwo.first {
            // Current user not in top 2, show top 1 + current user
            return [firstMember, currentUser]
        } else {
            // Show top 2
            return topTwo
        }
    }
}

// MARK: - Leaderboard Entry
struct LeaderboardEntry: View {
    let rank: Int
    let member: FamilyMemberActivity
    let score: Int
    let scoreString: String
    let isCurrentUser: Bool
    let isFirst: Bool
    let color: Color
    
    var body: some View {
        HStack(spacing: 12) {
            // Rank/Trophy
            if isFirst {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.orange)
            } else {
                Text("\(rank)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 24)
            }
            
            // Member avatar
            Text(member.avatar)
                .font(.system(size: 24))
            
            // Member name
            Text(member.name)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.primary)
            
            Spacer()
            
            // Score
            Text(scoreString)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(color)
            
            // Trophy for first place
            if isFirst {
                Text("🥇")
                    .font(.system(size: 20))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isCurrentUser ? Color.purple.opacity(0.1) : Color.gray.opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isCurrentUser ? Color.purple.opacity(0.5) : Color.clear, lineWidth: 1.5)
        )
    }
}

// MARK: - Preview
struct ChallengeCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView(.horizontal) {
            HStack {
                ChallengeCard(
                    challenge: FamilyChallenge(
                        title: "Hydration Challenge",
                        description: "Reach 2000ml of water intake daily",
                        emoji: "💧",
                        challengeType: .hydration,
                        targetValue: 2000,
                        targetType: .count,
                        progress: 0.6,
                        progressPercentage: 60,
                        participants: ["user1", "user2"],
                        endDate: Date().addingTimeInterval(86400 * 7)
                    ),
                    members: [
                        FamilyMemberActivity(
                            id: "user1",
                            name: "Sister",
                            avatar: "👧",
                            relationship: "Sister",
                            isCurrentUser: false,
                            energyCurve: [],
                            activities: [],
                            totalActivities: 0,
                            waterCount: 45,
                            mealCount: 3,
                            workoutCount: 0,
                            exerciseMinutes: 30,
                            sleepHours: 7.5,
                            lightMinutes: 60,
                            movementMinutes: 20,
                            focusMinutes: 90,
                            recoveryMinutes: 30,
                            coffeeCount: 2,
                            wakeTime: Date(),
                            sleepTime: Date()
                        ),
                        FamilyMemberActivity(
                            id: "user2",
                            name: "You",
                            avatar: "👤",
                            relationship: "You",
                            isCurrentUser: true,
                            energyCurve: [],
                            activities: [],
                            totalActivities: 0,
                            waterCount: 42,
                            mealCount: 3,
                            workoutCount: 0,
                            exerciseMinutes: 25,
                            sleepHours: 7.0,
                            lightMinutes: 45,
                            movementMinutes: 15,
                            focusMinutes: 75,
                            recoveryMinutes: 25,
                            coffeeCount: 1,
                            wakeTime: Date(),
                            sleepTime: Date()
                        )
                    ],
                    onDelete: nil
                )
            }
            .padding()
        }
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}
