import SwiftUI

// MARK: - Streak Visualization
/// Duolingo-inspired streak visualization with fire animations and streak freeze
struct StreakVisualization: View {
    @ObservedObject private var streakManager = StreakManager.shared
    @State private var isAnimating = false
    @State private var showStreakDetails = false
    
    var body: some View {
        CardView {
            VStack(spacing: 16) {
                // Main Streak Display
                HStack(spacing: 16) {
                    // Streak Fire Animation
                    StreakFireAnimation(
                        streak: streakManager.currentStreak,
                        isAnimating: $isAnimating
                    )
                    
                    // Streak Info
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(streakManager.currentStreak)")
                            .font(.largeTitle)
                            .fontWeight(.black)
                            .foregroundColor(.orange)
                        
                        Text("Day Streak")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.primary)
                        
                        Text(streakManager.getStreakMessage())
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    // Streak Freeze (Duolingo-style)
                    if streakManager.streakFreezeAvailable {
                        StreakFreezeButton()
                    }
                    
                    // View Details Button
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        showStreakDetails = true
                    }) {
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                // Streak Progress Bar (Duolingo-style)
                StreakProgressBar()
            }
            .padding()
        }
        .frame(height: 120) // Consistent card height
        .onAppear {
            startFireAnimation()
        }
        .sheet(isPresented: $showStreakDetails) {
            StreakDetailsView()
        }
    }
    
    private func startFireAnimation() {
        if streakManager.currentStreak > 0 {
            isAnimating = true
        }
    }
}

// MARK: - Streak Fire Animation
struct StreakFireAnimation: View {
    let streak: Int
    @Binding var isAnimating: Bool
    @State private var fireIntensity: Double = 0.0
    
    var body: some View {
        ZStack {
            // Fire base
            Circle()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            .orange,
                            .red,
                            .yellow
                        ]),
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
                .frame(width: 60, height: 60)
                .scaleEffect(isAnimating ? 1.1 : 1.0)
                .animation(
                    Animation.easeInOut(duration: 1.0)
                        .repeatForever(autoreverses: true),
                    value: isAnimating
                )
            
            // Fire particles
            ForEach(0..<getFireParticleCount(), id: \.self) { index in
                FireParticle(
                    index: index,
                    isAnimating: $isAnimating,
                    intensity: $fireIntensity
                )
            }
            
            // Streak number overlay
            Text("\(streak)")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
        }
        .onAppear {
            if streak > 0 {
                fireIntensity = Double(streak) / 10.0
            }
        }
    }
    
    private func getFireParticleCount() -> Int {
        switch streak {
        case 0: return 0
        case 1...2: return 3
        case 3...6: return 5
        case 7...14: return 7
        case 15...29: return 9
        default: return 12
        }
    }
}

// MARK: - Fire Particle
struct FireParticle: View {
    let index: Int
    @Binding var isAnimating: Bool
    @Binding var intensity: Double
    
    var body: some View {
        Circle()
            .fill(
                LinearGradient(
                    gradient: Gradient(colors: [
                        .yellow,
                        .orange,
                        .red.opacity(0.8)
                    ]),
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: getParticleSize(), height: getParticleSize())
            .offset(
                x: getParticleOffset().x,
                y: getParticleOffset().y
            )
            .opacity(isAnimating ? 0.8 : 0.3)
            .scaleEffect(isAnimating ? 1.2 : 0.8)
            .animation(
                Animation.easeInOut(duration: Double.random(in: 0.8...1.5))
                    .repeatForever(autoreverses: true)
                    .delay(Double(index) * 0.1),
                value: isAnimating
            )
    }
    
    private func getParticleSize() -> CGFloat {
        return CGFloat.random(in: 4...8) * intensity
    }
    
    private func getParticleOffset() -> CGPoint {
        let angle = Double(index) * (2 * .pi / 8) + Double.random(in: -0.5...0.5)
        let radius = Double.random(in: 15...25) * intensity
        return CGPoint(
            x: cos(angle) * radius,
            y: sin(angle) * radius - 10
        )
    }
}

// MARK: - Streak Freeze Button
struct StreakFreezeButton: View {
    @ObservedObject private var streakManager = StreakManager.shared
    @State private var showStreakFreezeAlert = false
    
    var body: some View {
        Button(action: {
            HapticManager.shared.impact(style: .medium)
            showStreakFreezeAlert = true
        }) {
            VStack(spacing: 4) {
                Image(systemName: "snowflake")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                Text("Freeze")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
            }
            .padding(8)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(12)
        }
        .alert("Streak Freeze", isPresented: $showStreakFreezeAlert) {
            Button("Use Freeze") {
                useStreakFreeze()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Use your streak freeze to protect your \(streakManager.currentStreak) day streak? This will prevent your streak from breaking if you miss a day.")
        }
    }
    
    private func useStreakFreeze() {
        // Implement streak freeze logic
        streakManager.useStreakFreeze()
        
        // Award XP for using streak freeze
        let xpSystem = XPLevelSystem.shared
        xpSystem.addXP(
            XPLevelSystem.XPSource.consistency.xpValue,
            source: .consistency,
            description: "Used streak freeze"
        )
    }
}

// MARK: - Streak Progress Bar
struct StreakProgressBar: View {
    @ObservedObject private var streakManager = StreakManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Next Milestone")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("\(getNextMilestone() - streakManager.currentStreak) days to go")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            ProgressView(value: Double(streakManager.currentStreak), total: Double(getNextMilestone()))
                .progressViewStyle(StreakProgressViewStyle())
                .frame(height: 8)
            
            HStack {
                Text("\(streakManager.currentStreak)")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.orange)
                
                Spacer()
                
                Text("\(getNextMilestone())")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private func getNextMilestone() -> Int {
        let milestones = [3, 7, 14, 30, 60, 100]
        return milestones.first { $0 > streakManager.currentStreak } ?? 100
    }
}

// MARK: - Streak Progress View Style
struct StreakProgressViewStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        ZStack(alignment: .leading) {
            // Background
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.gray.opacity(0.2))
                .frame(height: 8)
            
            // Progress
            RoundedRectangle(cornerRadius: 4)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            .orange,
                            .red,
                            .yellow
                        ]),
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: CGFloat(configuration.fractionCompleted ?? 0) * 200, height: 8)
                .animation(.easeInOut(duration: 0.5), value: configuration.fractionCompleted)
        }
    }
}

// MARK: - Streak Details View
struct StreakDetailsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var streakManager = StreakManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Current Streak Card
                    CurrentStreakCard()
                    
                    // Streak History
                    StreakHistoryView()
                    
                    // Streak Milestones
                    StreakMilestonesView()
                    
                    // Streak Tips
                    StreakTipsView()
                }
                .padding()
            }
            .navigationTitle("Streak Details")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Current Streak Card
struct CurrentStreakCard: View {
    @ObservedObject private var streakManager = StreakManager.shared
    
    var body: some View {
        VStack(spacing: 16) {
            // Streak Fire
            StreakFireAnimation(
                streak: streakManager.currentStreak,
                isAnimating: .constant(true)
            )
            .scaleEffect(1.5)
            
            // Streak Info
            VStack(spacing: 8) {
                Text("\(streakManager.currentStreak)")
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundColor(.orange)
                
                Text("Day Streak")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text("Longest: \(streakManager.longestStreak) days")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
    }
}

// MARK: - Streak History View
struct StreakHistoryView: View {
    @ObservedObject private var streakManager = StreakManager.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Streak History")
                .font(.headline)
                .fontWeight(.bold)
            
            VStack(spacing: 12) {
                StatRow(
                    icon: "flame.fill",
                    iconColor: .orange,
                    title: "Current Streak",
                    value: "\(streakManager.currentStreak) days"
                )
                
                StatRow(
                    icon: "trophy.fill",
                    iconColor: .yellow,
                    title: "Longest Streak",
                    value: "\(streakManager.longestStreak) days"
                )
                
                StatRow(
                    icon: "calendar",
                    iconColor: .blue,
                    title: "Total Active Days",
                    value: "\(streakManager.totalActiveDays) days"
                )
            }
        }
    }
}

// MARK: - Streak Milestones View
struct StreakMilestonesView: View {
    @ObservedObject private var streakManager = StreakManager.shared
    
    private let milestones = [
        (days: 3, title: "Getting Started", description: "First milestone!", icon: "star.fill", color: Color.green),
        (days: 7, title: "One Week", description: "You're on fire!", icon: "flame.fill", color: Color.orange),
        (days: 14, title: "Two Weeks", description: "Building momentum", icon: "bolt.fill", color: Color.yellow),
        (days: 30, title: "One Month", description: "Consistency master", icon: "crown.fill", color: Color.purple),
        (days: 60, title: "Two Months", description: "Unstoppable!", icon: "trophy.fill", color: Color.red),
        (days: 100, title: "Century", description: "Legendary streak", icon: "sparkles", color: Color.pink)
    ]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Streak Milestones")
                .font(.headline)
                .fontWeight(.bold)
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 12) {
                ForEach(milestones, id: \.days) { milestone in
                    MilestoneCard(
                        milestone: milestone,
                        isUnlocked: streakManager.currentStreak >= milestone.days,
                        isCurrent: streakManager.currentStreak == milestone.days
                    )
                }
            }
        }
    }
}

// MARK: - Milestone Card
struct MilestoneCard: View {
    let milestone: (days: Int, title: String, description: String, icon: String, color: Color)
    let isUnlocked: Bool
    let isCurrent: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(isUnlocked ? milestone.color : Color.gray.opacity(0.3))
                    .frame(width: 40, height: 40)
                
                if isUnlocked {
                    Image(systemName: milestone.icon)
                        .font(.title3)
                        .foregroundColor(.white)
                } else {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                
                if isCurrent {
                    Circle()
                        .stroke(Color.orange, lineWidth: 3)
                        .frame(width: 44, height: 44)
                }
            }
            
            Text("\(milestone.days)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(isUnlocked ? milestone.color : .gray)
            
            Text(milestone.title)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(isUnlocked ? .primary : .secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Streak Tips View
struct StreakTipsView: View {
    private let tips = [
        "Complete at least one focus block daily to maintain your streak",
        "Use streak freeze if you're at risk of missing a day",
        "Set daily reminders to help you stay consistent",
        "Celebrate your milestones to stay motivated",
        "Don't worry about perfection - consistency is key"
    ]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Streak Tips")
                .font(.headline)
                .fontWeight(.bold)
            
            VStack(spacing: 12) {
                ForEach(Array(tips.enumerated()), id: \.offset) { index, tip in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .frame(width: 20, height: 20)
                            .background(Color.orange)
                            .clipShape(Circle())
                        
                        Text(tip)
                            .font(.subheadline)
                            .foregroundColor(.primary)
                        
                        Spacer()
                    }
                }
            }
        }
    }
}

