import SwiftUI

// MARK: - XP Level Display
/// Duolingo-inspired XP and level display component
/// Shows current level, progress, and recent XP gains

struct XPLevelDisplay: View {
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    @State private var showingLevelDetails = false
    @State private var showingXPHistory = false
    
    var body: some View {
        CardView {
            VStack(spacing: 12) {
                // Level Badge and Progress
                HStack(spacing: 16) {
                    // Level Badge (Duolingo-style)
                    LevelBadge(level: xpSystem.getCurrentLevel())
                    
                    // Progress Info
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Level \(xpSystem.userProgress.currentLevel)")
                                .font(.headline)
                                .fontWeight(.bold)
                                .foregroundColor(xpSystem.getCurrentLevel().colorValue)
                            
                            Spacer()
                            
                            Text("\(xpSystem.userProgress.xpToNextLevel) XP to go")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        // Progress Bar (Duolingo-style)
                        ProgressView(value: xpSystem.userProgress.progressToNextLevel, total: 1.0)
                            .progressViewStyle(XPProgressViewStyle(color: xpSystem.getCurrentLevel().colorValue))
                            .frame(height: 8)
                        
                        HStack {
                            Text(xpSystem.getCurrentLevel().name)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Text("\(Int(xpSystem.userProgress.progressToNextLevel * 100))%")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(xpSystem.getCurrentLevel().colorValue)
                        }
                    }
                }
                
                // Recent XP Events (Duolingo-style)
                if !xpSystem.recentXPEvents.isEmpty {
                    RecentXPEvents()
                }
            }
            .padding()
        }
        .frame(height: 120) // Consistent card height
        .onTapGesture {
            showingLevelDetails = true
        }
        .sheet(isPresented: $showingLevelDetails) {
            LevelDetailsView()
        }
    }
}

// MARK: - Level Badge
struct LevelBadge: View {
    let level: XPLevel
    @State private var isAnimating = false
    
    var body: some View {
        ZStack {
            // Background circle with gradient
            Circle()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            level.colorValue,
                            level.colorValue.opacity(0.7)
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 60, height: 60)
                .shadow(color: level.colorValue.opacity(0.3), radius: 8, x: 0, y: 4)
            
            // Level number
            Text("\(level.id)")
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.white)
            
            // Sparkle effect for higher levels
            if level.id >= 5 {
                ForEach(0..<3, id: \.self) { index in
                    Image(systemName: "sparkle")
                        .font(.caption)
                        .foregroundColor(.white)
                        .offset(
                            x: cos(Double(index) * 2 * .pi / 3) * 25,
                            y: sin(Double(index) * 2 * .pi / 3) * 25
                        )
                        .opacity(isAnimating ? 1 : 0)
                        .animation(
                            Animation.easeInOut(duration: 1.5)
                                .repeatForever(autoreverses: true)
                                .delay(Double(index) * 0.2),
                            value: isAnimating
                        )
                }
            }
        }
        .onAppear {
            if level.id >= 5 {
                isAnimating = true
            }
        }
    }
}

// MARK: - XP Progress View Style
struct XPProgressViewStyle: ProgressViewStyle {
    let color: Color
    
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
                        gradient: Gradient(colors: [color, color.opacity(0.8)]),
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(width: CGFloat(configuration.fractionCompleted ?? 0) * 200, height: 8)
                .animation(.easeInOut(duration: 0.5), value: configuration.fractionCompleted)
        }
    }
}

// MARK: - Recent XP Events
struct RecentXPEvents: View {
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Recent Activity")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Button("View All") {
                    // Show XP history
                }
                .font(.caption2)
                .foregroundColor(.blue)
            }
            
            // Show last 3 XP events
            ForEach(Array(xpSystem.recentXPEvents.prefix(3)), id: \.id) { event in
                XPEventRow(event: event)
            }
        }
    }
}

// MARK: - XP Event Row
struct XPEventRow: View {
    let event: XPEvent
    
    var body: some View {
        HStack(spacing: 12) {
            // XP Source Icon
            ZStack {
                Circle()
                    .fill(event.source.color.opacity(0.2))
                    .frame(width: 24, height: 24)
                
                Image(systemName: event.source.icon)
                    .font(.caption)
                    .foregroundColor(event.source.color)
            }
            
            // Event Description
            VStack(alignment: .leading, spacing: 2) {
                Text(event.description)
                    .font(.caption)
                    .foregroundColor(.primary)
                
                Text(timeAgoString(from: event.timestamp))
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // XP Gained
            HStack(spacing: 4) {
                if event.bonusXP > 0 {
                    Text("+\(event.baseXP)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Text("+\(event.bonusXP)")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.orange.opacity(0.2))
                        .cornerRadius(4)
                } else {
                    Text("+\(event.xpGained)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                }
                
                if event.levelUp {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
        }
        .padding(.vertical, 2)
    }
    
    private func timeAgoString(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

// MARK: - Level Details View
struct LevelDetailsView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Current Level Card
                    CurrentLevelCard()
                    
                    // Level Progression
                    LevelProgressionView()
                    
                    // Rewards
                    RewardsView()
                    
                    // XP History
                    XPHistoryView()
                }
                .padding()
            }
            .navigationTitle("Level Progress")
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

// MARK: - Current Level Card
struct CurrentLevelCard: View {
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        VStack(spacing: 16) {
            // Level Badge
            LevelBadge(level: xpSystem.getCurrentLevel())
                .scaleEffect(1.5)
            
            // Level Info
            VStack(spacing: 8) {
                Text("Level \(xpSystem.userProgress.currentLevel)")
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundColor(xpSystem.getCurrentLevel().colorValue)
                
                Text(xpSystem.getCurrentLevel().name)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text(xpSystem.getCurrentLevel().description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            // Progress
            VStack(spacing: 8) {
                HStack {
                    Text("Progress to Next Level")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Spacer()
                    
                    Text("\(xpSystem.userProgress.xpToNextLevel) XP to go")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                ProgressView(value: xpSystem.userProgress.progressToNextLevel, total: 1.0)
                    .progressViewStyle(XPProgressViewStyle(color: xpSystem.getCurrentLevel().colorValue))
                    .frame(height: 12)
                
                HStack {
                    Text("\(Int(xpSystem.userProgress.progressToNextLevel * 100))%")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(xpSystem.getCurrentLevel().colorValue)
                    
                    Spacer()
                    
                    Text("\(xpSystem.userProgress.currentXP) / \(xpSystem.userProgress.currentXP + xpSystem.userProgress.xpToNextLevel) XP")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
    }
}

// MARK: - Level Progression View
struct LevelProgressionView: View {
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Level Progression")
                .font(.headline)
                .fontWeight(.bold)
            
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                ForEach(1...8, id: \.self) { levelNumber in
                    LevelProgressionBadge(
                        level: xpSystem.getLevel(levelNumber),
                        isCurrent: levelNumber == xpSystem.userProgress.currentLevel,
                        isUnlocked: levelNumber <= xpSystem.userProgress.currentLevel
                    )
                }
            }
        }
    }
}

// MARK: - Level Progression Badge
struct LevelProgressionBadge: View {
    let level: XPLevel
    let isCurrent: Bool
    let isUnlocked: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(isUnlocked ? level.colorValue : Color.gray.opacity(0.3))
                    .frame(width: 40, height: 40)
                
                if isUnlocked {
                    Text("\(level.id)")
                        .font(.caption)
                        .fontWeight(.bold)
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
            
            Text(level.name)
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(isUnlocked ? .primary : .secondary)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Rewards View
struct RewardsView: View {
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Level Rewards")
                .font(.headline)
                .fontWeight(.bold)
            
            VStack(spacing: 12) {
                ForEach(xpSystem.getCurrentLevel().rewards, id: \.id) { reward in
                    RewardRow(reward: reward)
                }
            }
        }
    }
}

// MARK: - Reward Row
struct RewardRow: View {
    let reward: LevelReward
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: reward.icon)
                .font(.title3)
                .foregroundColor(.orange)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(reward.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Text(reward.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Text(reward.value)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.2))
                .cornerRadius(8)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - XP History View
struct XPHistoryView: View {
    @ObservedObject private var xpSystem = XPLevelSystem.shared
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("XP History")
                .font(.headline)
                .fontWeight(.bold)
            
            VStack(spacing: 8) {
                ForEach(xpSystem.recentXPEvents.prefix(10), id: \.id) { event in
                    XPEventRow(event: event)
                }
            }
        }
    }
}
