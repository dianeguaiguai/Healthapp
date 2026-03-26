//
//  OnboardingHomePreviewView.swift
//  CircadianOptimizerApp
//
//  Interactive home dashboard preview with avatar, energy ring,
//  speech bubbles, pillar indicators, and 5 health action cards with
//  24-hour timelines and glowing optimal zones
//

import SwiftUI

// MARK: - Onboarding Home Preview View
struct OnboardingHomePreviewView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @State private var energyScore: Double = 3.9  // Using 0-6 scale (converted from 6.5/10)
    @State private var avatarScale: CGFloat = 1.0
    @State private var selectedAction: String? = nil
    @State private var showMessage: Bool = false
    @State private var waterProgress: Double = 0.4
    @State private var hasInteracted: Bool = false
    
    // Mock pillar percentages for preview (will be replaced with real data after onboarding)
    private var mockPillarPercentages: PillarPercentages {
        // Calculate based on energy score for realistic preview
        let pct = Double(EnergyScoringEngine.convertEnergyScoreToPercentage(energyScore))
        let timingPercentage = pct
        let batteryDepletion = max(0, min(100, (4.0 - energyScore) / 4.0 * 100))
        let sparkPercentage = max(5, min(100, pct * 0.8))
        
        return PillarPercentages(
            timingPercentage: timingPercentage,
            batteryDepletion: batteryDepletion,
            sparkPercentage: sparkPercentage
        )
    }
    
    private var currentTimeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: Date())
    }
    
    // Pillar scores view matching HabitatHeroCard style
    private var pillarScoresView: some View {
        let pillars = mockPillarPercentages
        
        return VStack(spacing: 6) {
            // Timing Pillar
            compactPillarRow(
                icon: "🕐",
                title: "Timing",
                subtitle: "Circadian Rhythm",
                message: pillars.getTimingMessage(),
                percentage: pillars.timingPercentage,
                color: .blue,
                isOnSkyBackground: true
            )
            
            // Battery Pillar
            compactPillarRow(
                icon: "🔋",
                title: "Battery",
                subtitle: "Metabolic State",
                message: pillars.getBatteryMessage(),
                percentage: 100 - pillars.batteryDepletion, // Show remaining capacity
                color: .orange,
                isOnSkyBackground: true
            )
            
            // Spark Pillar
            compactPillarRow(
                icon: "⚡",
                title: "Spark",
                subtitle: "Motivation",
                message: pillars.getSparkMessage(),
                percentage: max(pillars.sparkPercentage, 5), // Ensure visible bar
                color: .purple,
                isOnSkyBackground: true
            )
        }
    }
    
    private func compactPillarRow(
        icon: String,
        title: String,
        subtitle: String,
        message: String,
        percentage: Double,
        color: Color,
        isOnSkyBackground: Bool = true
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(icon)
                    .font(.system(size: 14))
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(isOnSkyBackground ? .white.opacity(0.95) : .primary)
                    
                    Text(subtitle)
                        .font(.system(size: 9))
                        .foregroundColor(isOnSkyBackground ? .white.opacity(0.75) : .secondary)
                }
                
                Spacer()
                
                Text(message)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(isOnSkyBackground ? .white.opacity(0.9) : .primary)
            }
            
            // Compact progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(isOnSkyBackground ? Color.white.opacity(0.2) : Color.gray.opacity(0.2))
                        .frame(height: 4)
                    
                    RoundedRectangle(cornerRadius: 2)
                        .fill(color)
                        .frame(width: geometry.size.width * (percentage / 100), height: 4)
                        .animation(.easeOut(duration: 0.5), value: percentage)
                }
            }
            .frame(height: 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(isOnSkyBackground ? Color.white.opacity(0.15) : Color.gray.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                HStack {
                    Button(action: onBack) {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 40, height: 40)
                            .shadow(radius: 4)
                            .overlay(
                                Image(systemName: "chevron.left")
                                    .foregroundColor(.primary)
                            )
                    }
                    Spacer()
                }
                .padding(.horizontal)
                
                // Title
                VStack(spacing: 8) {
                    Text("This is your daily dashboard")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                        .multilineTextAlignment(.center)
                    
                    Text("Try tapping an action below to see your energy increase")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal)
                
                // Combined Sky Habitat Card with Energy Ring and Pillars
                SkyHabitatCard(
                    energyScore: energyScore,
                    avatarScale: $avatarScale,
                    showMessage: showMessage,
                    selectedAction: selectedAction,
                    pillarScoresView: AnyView(pillarScoresView)
                )
                .padding(.horizontal)
                
                // Section Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Daily Health Actions")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("Current time: \(currentTimeString)")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                
                // Health Action Cards
                VStack(spacing: 12) {
                    HealthActionCard(
                        icon: "💧",
                        label: "Water",
                        optimalBadge: "Optimal time",
                        value: "\(Int(waterProgress * 2000))ml",
                        progress: waterProgress,
                        color: Color.cyan,
                        isOptimal: true,
                        isSelected: selectedAction == "water"
                    ) {
                        handleAction(id: "water", boost: 0.3)
                    }
                    
                    HealthActionCard(
                        icon: "🍽️",
                        label: "Meals",
                        optimalBadge: nil,
                        value: "0",
                        progress: 0.3,
                        color: Color.orange,
                        isOptimal: false,
                        isSelected: selectedAction == "meal"
                    ) {
                        handleAction(id: "meal", boost: 0.4)
                    }
                    
                    HealthActionCard(
                        icon: "☕",
                        label: "Coffee",
                        optimalBadge: "Optimal time",
                        value: "1",
                        progress: 0.5,
                        color: Color.brown,
                        isOptimal: true,
                        isSelected: selectedAction == "coffee"
                    ) {
                        handleAction(id: "coffee", boost: 0.5)
                    }
                    
                    HealthActionCard(
                        icon: "💪",
                        label: "Exercise",
                        optimalBadge: "Optimal time",
                        value: "0m",
                        progress: 0.0,
                        color: Color.green,
                        isOptimal: true,
                        isSelected: selectedAction == "walk"
                    ) {
                        handleAction(id: "walk", boost: 0.6)
                    }
                    
                    HealthActionCard(
                        icon: "😴",
                        label: "Sleep",
                        optimalBadge: nil,
                        value: "6h 57m",
                        progress: 0.85,
                        color: Color.blue,
                        isOptimal: false,
                        isSelected: false
                    ) {
                        // Sleep is display only
                    }
                }
                .padding(.horizontal)
                
                // Feedback
                if hasInteracted {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(Color.green.opacity(0.2))
                            .frame(width: 48, height: 48)
                            .overlay(Text("✨").font(.title2))
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text("You've got it!")
                                .fontWeight(.semibold)
                            Text("Track actions throughout the day to optimize your energy")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(Color.white)
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.green, lineWidth: 2)
                    )
                    .shadow(radius: 8)
                    .padding(.horizontal)
                    .transition(.scale.combined(with: .opacity))
                }
                
                // Info Box
                VStack(spacing: 16) {
                    Text("**Optimal time zones** glow to show the best times for each activity based on your circadian rhythm")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    HStack(spacing: 32) {
                        InfoPill(icon: "chart.line.uptrend.xyaxis", label: "Track 8 factors", color: .purple)
                        InfoPill(icon: "sparkles", label: "AI insights", color: .blue)
                        InfoPill(icon: "checkmark.circle", label: "Optimal zones", color: .blue)
                    }
                }
                .padding()
                .background(Color.purple.opacity(0.1))
                .cornerRadius(16)
                .padding(.horizontal)
                
                // Continue Button
                if hasInteracted {
                    Button(action: onNext) {
                        Text("Got it! Let's continue")
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(
                                    colors: [Color.primaryRed, Color.blue],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                            .shadow(color: Color.primaryRed.opacity(0.3), radius: 8, y: 4)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 40)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.vertical)
        }
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.05), Color.purple.opacity(0.05), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .onAppear {
            startBreathingAnimation()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation {
                    showMessage = true
                }
            }
        }
    }
    
    private func startBreathingAnimation() {
        withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
            avatarScale = 1.1
        }
    }
    
    private func handleAction(id: String, boost: Double) {
        HapticManager.shared.impact(style: .medium)
        
        withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
            energyScore = min(6.0, energyScore + boost)  // Using 0-6 scale
            selectedAction = id
            hasInteracted = true
            showMessage = true
            
            if id == "water" {
                waterProgress = min(1.0, waterProgress + 0.2)
            }
        }
        
        // Celebration bounce
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            avatarScale = 1.3
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation {
                avatarScale = 1.0
            }
        }
        
        // Clear selection
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation {
                selectedAction = nil
            }
        }
    }
}

// MARK: - Sky Habitat Card
struct SkyHabitatCard: View {
    let energyScore: Double
    @Binding var avatarScale: CGFloat
    let showMessage: Bool
    let selectedAction: String?
    let pillarScoresView: AnyView
    
    private var energyPercentage: Int {
        EnergyScoringEngine.convertEnergyScoreToPercentage(energyScore)
    }
    
    var body: some View {
        VStack {
            ZStack(alignment: .top) {
                // Sky gradient
                LinearGradient(
                    colors: [
                        Color(red: 0.53, green: 0.81, blue: 0.92),
                        Color(red: 0.53, green: 0.81, blue: 0.92).opacity(0.8),
                        Color(red: 0.96, green: 0.87, blue: 0.70)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .cornerRadius(24)
                
                VStack(spacing: 0) {
                    // Weather header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Your Location")
                                .foregroundColor(.white.opacity(0.9))
                                .fontWeight(.semibold)
                            HStack(spacing: 6) {
                                Text("☁")
                                Text("Current Time")
                                    .font(.subheadline)
                            }
                            .foregroundColor(.white.opacity(0.7))
                        }
                        Spacer()
                        Button(action: {}) {
                            Image(systemName: "arrow.clockwise")
                                .foregroundColor(.white.opacity(0.8))
                        }
                    }
                    .padding()
                    
                    // Clouds
                    HStack(spacing: -20) {
                        Cloud(size: 80)
                        Cloud(size: 60)
                        Cloud(size: 70)
                    }
                    .offset(x: -40, y: 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Spacer().frame(height: 10)
                    
                    // Energy ring (moved up, centered)
                    EnergyScoreRing(
                        energyScore: energyScore,
                        size: 100,
                        onTap: nil
                    )
                    .padding(.vertical, 8)
                    
                    // Three Pillar Scores
                    pillarScoresView
                        .padding(.horizontal, 16)
                        .padding(.bottom, 20)
                    
                    Spacer()
                }
            }
        }
        .frame(height: 460)
        .shadow(color: .black.opacity(0.2), radius: 16, y: 8)
    }
}


// MARK: - Health Action Card
struct HealthActionCard: View {
    let icon: String
    let label: String
    let optimalBadge: String?
    let value: String
    let progress: Double
    let color: Color
    let isOptimal: Bool
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Icon circle - reduced size
                Circle()
                    .stroke(color, lineWidth: 2.5)
                    .frame(width: 52, height: 52)
                    .overlay(
                        Text(icon)
                            .font(.system(size: 26))
                    )
                
                // Content
                VStack(spacing: 6) {
                    // Header - reduced font sizes
                    HStack {
                        HStack(spacing: 6) {
                            Text(label)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.primary)
                            
                            if let badge = optimalBadge {
                                Text(badge)
                                    .font(.system(size: 10))
                                    .fontWeight(.medium)
                                    .foregroundColor(.green)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.green.opacity(0.2))
                                    .cornerRadius(6)
                            }
                        }
                        
                        Spacer()
                        
                        Text(value)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(color)
                    }
                    
                    // Timeline
                    TimelineView(progress: progress, color: color, isOptimal: isOptimal)
                }
            }
            .padding(12)
            .background(isSelected ? color.opacity(0.1) : Color.white)
            .cornerRadius(14)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? color : Color.clear, lineWidth: isSelected ? 3 : 0)
            )
            .shadow(radius: isSelected ? 12 : 4)
            .scaleEffect(isSelected ? 0.98 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isSelected)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Timeline View
struct TimelineView: View {
    let progress: Double
    let color: Color
    let isOptimal: Bool
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                // Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 40)
                
                // Optimal zone glow
                if isOptimal {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(
                            LinearGradient(
                                colors: [
                                    color.opacity(0.3),
                                    color.opacity(0.5),
                                    color.opacity(0.3)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(height: 40)
                        .offset(x: 0.3 * geometry.size.width)
                        .frame(width: 0.4 * geometry.size.width)
                }
                
                // Progress
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(0.3))
                    .frame(width: progress * geometry.size.width, height: 40)
                
                // Time labels
                HStack {
                    Text("12a").font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Text("6a").font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Text("12p").font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Text("6p").font(.caption).foregroundColor(.secondary)
                }
                .padding(.horizontal, 8)
                
                // Current time indicator
                VStack(spacing: 0) {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 16, height: 16)
                        .overlay(
                            Circle()
                                .stroke(color, lineWidth: 3)
                        )
                        .shadow(radius: 2)
                    
                    Rectangle()
                        .fill(color)
                        .frame(width: 2, height: 24)
                }
                .offset(x: 0.45 * geometry.size.width)
            }
        }
        .frame(height: 40)
    }
}

// MARK: - Supporting Views
struct Cloud: View {
    let size: CGFloat
    
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.8))
                .frame(width: size * 0.6, height: size * 0.6)
                .offset(x: -size * 0.2)
            
            Circle()
                .fill(Color.white.opacity(0.8))
                .frame(width: size * 0.7, height: size * 0.7)
            
            Circle()
                .fill(Color.white.opacity(0.8))
                .frame(width: size * 0.5, height: size * 0.5)
                .offset(x: size * 0.25, y: size * 0.1)
        }
        .frame(width: size, height: size)
    }
}

fileprivate struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct InfoPill: View {
    let icon: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
                .frame(width: 48, height: 48)
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}
