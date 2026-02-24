import SwiftUI

// MARK: - Health Habits Introduction View
/// Horizontal scrollable cards introducing the 3 Pillars and 8 Key Factors
struct HealthHabitsIntroductionView: View {
    let onNext: () -> Void
    let onBack: (() -> Void)?
    
    @State private var currentPage = 0
    @State private var buttonPulseScale: CGFloat = 1.0
    
    var body: some View {
        VStack(spacing: 0) {
            // Progress Indicator
            VStack(spacing: 8) {
                HStack {
                    Text("Step 1 of \(OnboardingStep.allCases.count)")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                
                ProgressView(value: 1.0 / Double(OnboardingStep.allCases.count))
                    .progressViewStyle(LinearProgressViewStyle(tint: Color.primaryRed))
                    .scaleEffect(x: 1, y: 0.5, anchor: .center)
            }
            .padding(.horizontal, 32)
            .padding(.top, 20)
            
            // Horizontal Scrollable Cards
            TabView(selection: $currentPage) {
                // Card 1: Interactive Welcome Card
                InteractiveWelcomeCard()
                    .tag(0)
                
                // Card 2: The Clock (Pillar 1)
                PillarCard(
                    number: 1,
                    title: "The Clock (Timing)",
                    icon: "clock.fill",
                    iconColor: .blue,
                    description: "Your body has a master clock deep in your brain that controls when you feel alert and when you feel tired. We track this natural 24-hour energy cycle so you can surf the waves of high energy and rest during the dips. Don't fight the current—schedule your hardest work when your internal clock says \"Go!\""
                )
                .tag(1)
                
                // Card 3: The Battery (Pillar 2)
                PillarCard(
                    number: 2,
                    title: "The Battery (Capacity)",
                    icon: "battery.100",
                    iconColor: .green,
                    description: "Just like a phone, your capacity drains the longer you are awake and recharges when you sleep. But there's a catch: Food and Hydration. We calculate how your meals fuel you and how sleep debt might be weighing you down, giving you a true picture of your physical reserves."
                )
                .tag(2)
                
                // Card 4: The Spark (Pillar 3)
                PillarCard(
                    number: 3,
                    title: "The Spark (Motivation)",
                    icon: "bolt.fill",
                    iconColor: .yellow,
                    description: "Have you ever felt tired but suddenly got a burst of energy from a great workout or finishing a big task? That's dopamine—the \"spark\" that ignites your battery. We measure how your actions, like exercise and focus, amplify your energy, helping you find that extra gear when you need it most."
                )
                .tag(3)
                
                // Card 5: Trust & Goal
                TrustAndGoalCard()
                    .tag(4)
                
                // Card 6: Section Intro - Health Factors
                HealthFactorsIntroCard()
                    .tag(5)
                
                // Card 7: Sleep
                FactorCard(
                    title: "Your Biological Battery",
                    subtitle: "Sleep (The Foundation)",
                    icon: "bed.double.fill",
                    iconColor: .blue,
                    message: "Sleep isn't just rest; it's a biological reset. We track your \"Sleep Debt\"—the gap between the sleep you need and the sleep you get. High debt acts like a heavy backpack, making every hour awake feel harder. Prioritize sleep to lighten the load and boost your baseline capacity.",
                    trackingType: .automatic
                )
                .tag(6)
                
                // Card 8: Light Exposure
                FactorCard(
                    title: "Solar Power",
                    subtitle: "Light Exposure (The Signal)",
                    icon: "sun.max.fill",
                    iconColor: .yellow,
                    message: "Morning light is the strongest signal to your brain to \"Wake Up!\" It suppresses melatonin and amplifies your circadian peak. Getting 10 minutes of sunlight within an hour of waking can sharpen your focus for the entire day.",
                    trackingType: .automatic
                )
                .tag(7)
                
                // Card 9: Hydration
                FactorCard(
                    title: "Cellular Efficiency",
                    subtitle: "Hydration (The Flow)",
                    icon: "drop.fill",
                    iconColor: .cyan,
                    message: "Even mild dehydration (1-2%) creates a bottleneck for energy production, making you feel sluggish regardless of how much you sleep. Think of water as the oil in your engine—it keeps the energy flowing smoothly and efficiently.",
                    trackingType: .manual
                )
                .tag(8)
                
                // Card 10: Meals & Post Meal Movement
                FactorCard(
                    title: "Fuel vs. Tax",
                    subtitle: "Meals & Post Meal Movement (The Fuel)",
                    icon: "fork.knife",
                    iconColor: .orange,
                    message: "Food is energy, but digestion costs energy too. Large, heavy meals create a \"Digestion Tax\" (the post-lunch dip), while skipping meals leaves your tank empty. A gentle 10-15 minute walk after eating cuts this tax in half by redirecting blood flow and energy. Aim for balanced fuel and post-meal movement to keep your engine running smoothly without the crash.",
                    trackingType: .manual
                )
                .tag(9)
                
                // Card 11: Caffeine
                FactorCard(
                    title: "Strategic Defense",
                    subtitle: "Caffeine (The Shield)",
                    icon: "cup.and.saucer.fill",
                    iconColor: .brown,
                    message: "Caffeine doesn't \"give\" you energy; it temporarily blocks the chemical that makes you tired (adenosine). Use it strategically to shield yourself from fatigue, but beware: when the shield wears off, the pressure returns!",
                    trackingType: .manual
                )
                .tag(10)
                
                // Card 12: Exercise
                FactorCard(
                    title: "Energy Investment",
                    subtitle: "Exercise (The Boost)",
                    icon: "figure.run",
                    iconColor: .green,
                    message: "Spending energy to make energy sounds backward, but it works. A quick workout spikes dopamine and endorphins, giving you a \"Runner's High\" that cuts through mental fog and recharges your motivation.",
                    trackingType: .automatic
                )
                .tag(11)
                
                // Card 13: Focus Blocks
                FactorCard(
                    title: "The Winner Effect",
                    subtitle: "Focus Blocks (The Momentum)",
                    icon: "target",
                    iconColor: .red,
                    message: "Success breeds energy. Completing a focused task triggers a release of dopamine—the molecule of motivation. This \"Winner Effect\" creates a positive loop, giving you a surge of drive to tackle the next challenge.",
                    trackingType: .manual
                )
                .tag(12)
                
                // Card 14: Dashboard Preview
                DashboardPreviewCard()
                    .tag(13)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            
            // Navigation Buttons
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                
                HStack(spacing: 16) {
                    if let onBack = onBack {
                        Button(action: {
                            HapticManager.shared.impact(style: .light)
                            onBack()
                        }) {
                            HStack {
                                Image(systemName: "chevron.left")
                                Text("Back")
                            }
                            .font(.headline)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                            )
                        }
                    }
                    
                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        HStack(spacing: 8) {
                            Text(currentPage == 0 || currentPage == 13 ? "Let's Begin" : "Next")
                            Image(systemName: currentPage == 0 || currentPage == 13 ? "arrow.right.circle.fill" : "arrow.right")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.primaryRed)
                        )
                        .scaleEffect(buttonPulseScale)
                    }
                    .onChange(of: currentPage) { oldValue, newValue in
                        if newValue == 0 {
                            // Start pulse animation on welcome screen
                            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                                buttonPulseScale = 1.05
                            }
                        } else {
                            // Stop pulse animation
                            withAnimation {
                                buttonPulseScale = 1.0
                            }
                        }
                    }
                    .onAppear {
                        if currentPage == 0 {
                            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                                buttonPulseScale = 1.05
                            }
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .background(Color(UIColor.systemBackground))
            }
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}

// MARK: - Interactive Welcome Card
struct InteractiveWelcomeCard: View {
    @State private var energyScoreAppeared = false
    @State private var selectedPillar: Int? = nil
    @State private var pulseScale: CGFloat = 1.0
    @State private var energyCurveOffset: CGFloat = 0
    
    // Pillar data
    private let pillars = [
        (number: 1, icon: "clock.fill", color: Color.blue, title: "The Clock", description: "Your body's natural 24-hour rhythm"),
        (number: 2, icon: "battery.100", color: Color.green, title: "The Battery", description: "Your physical energy capacity"),
        (number: 3, icon: "bolt.fill", color: Color.yellow, title: "The Spark", description: "Your motivation and drive")
    ]
    
    var body: some View {
        ZStack {
            // Animated energy curve in background
            AnimatedEnergyCurveBackground(offset: energyCurveOffset)
                .opacity(0.15)
                .ignoresSafeArea()
            
            VStack(spacing: 32) {
                Spacer()
                
                // Hero animation: Energy score visualization
                VStack(spacing: 20) {
                    if energyScoreAppeared {
                        EnergyScoreVisualization()
                            .transition(.scale.combined(with: .opacity))
                    }
                    
                    // Headline
                    Text("Your body has a hidden rhythm.")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    
                    Text("Let's discover it together.")
                        .font(.title2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
                
                // Interactive 3 Pillars
                VStack(spacing: 20) {
                    Text("Tap to explore the 3 Pillars")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    HStack(spacing: 20) {
                        ForEach(0..<pillars.count, id: \.self) { index in
                            TappablePillarView(
                                number: pillars[index].number,
                                icon: pillars[index].icon,
                                color: pillars[index].color,
                                title: pillars[index].title,
                                description: pillars[index].description,
                                isSelected: selectedPillar == index,
                                onTap: {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                        if selectedPillar == index {
                                            selectedPillar = nil
                                        } else {
                                            selectedPillar = index
                                            HapticManager.shared.impact(style: .light)
                                        }
                                    }
                                }
                            )
                        }
                    }
                    
                    // Show explanation when pillar is tapped
                    if let selectedIndex = selectedPillar {
                        VStack(spacing: 8) {
                            Text(pillars[selectedIndex].title)
                                .font(.headline)
                                .foregroundColor(pillars[selectedIndex].color)
                            
                            Text(pillars[selectedIndex].description)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding()
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(pillars[selectedIndex].color.opacity(0.1))
                        )
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 24)
                
                Spacer()
            }
            .padding(.vertical, 40)
        }
        .onAppear {
            // Animate energy score appearance
            withAnimation(.easeOut(duration: 0.8).delay(0.3)) {
                energyScoreAppeared = true
            }
            
            // Animate energy curve background
            withAnimation(.linear(duration: 20).repeatForever(autoreverses: false)) {
                energyCurveOffset = 100
            }
        }
    }
}

// MARK: - Energy Score Visualization
struct EnergyScoreVisualization: View {
    @State private var animatedPercentage: Double = 0
    @State private var rotationAngle: Double = 0
    
    private let targetPercentage: Double = 100.0
    
    var body: some View {
        ZStack {
            // Outer glow
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.primaryRed.opacity(0.3), Color.clear],
                        center: .center,
                        startRadius: 30,
                        endRadius: 60
                    )
                )
                .frame(width: 120, height: 120)
                .blur(radius: 10)
            
            // Background circle
            Circle()
                .stroke(Color.primaryRed.opacity(0.2), lineWidth: 8)
                .frame(width: 100, height: 100)
            
            // Progress circle (0% to 100%)
            Circle()
                .trim(from: 0, to: animatedPercentage / 100.0)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color.primaryRed,
                            Color.orange,
                            Color.yellow
                        ]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .frame(width: 100, height: 100)
                .rotationEffect(.degrees(-90 + rotationAngle))
                .shadow(color: Color.primaryRed.opacity(0.5), radius: 8, x: 0, y: 0)
            
            // Score text
            VStack(spacing: 4) {
                Text("\(Int(animatedPercentage))%")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.primaryRed)
                
                Text("Energy")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .onAppear {
            // Animate percentage from 0% to 100%
            withAnimation(.easeOut(duration: 1.5)) {
                animatedPercentage = targetPercentage
            }
            
            // Subtle rotation animation
            withAnimation(.linear(duration: 3).repeatForever(autoreverses: false)) {
                rotationAngle = 360
            }
        }
    }
}

// MARK: - Tappable Pillar View
struct TappablePillarView: View {
    let number: Int
    let icon: String
    let color: Color
    let title: String
    let description: String
    let isSelected: Bool
    let onTap: () -> Void
    
    @State private var pulseScale: CGFloat = 1.0
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 12) {
                ZStack {
                    // Pulsing background circle
                    Circle()
                        .fill(color.opacity(isSelected ? 0.3 : 0.15))
                        .frame(width: 70, height: 70)
                        .scaleEffect(pulseScale)
                    
                    // Icon
                    Image(systemName: icon)
                        .font(.system(size: 28))
                        .foregroundColor(color)
                        .scaleEffect(isSelected ? 1.2 : 1.0)
                }
                
                Text("\(number)")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(isSelected ? color : .secondary)
            }
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isSelected)
        .onAppear {
            // Continuous pulse animation
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                pulseScale = 1.1
            }
        }
    }
}

// MARK: - Animated Energy Curve Background
struct AnimatedEnergyCurveBackground: View {
    let offset: CGFloat
    
    var body: some View {
        GeometryReader { geometry in
            Path { path in
                let width = geometry.size.width
                let height = geometry.size.height
                let centerY = height / 2
                
                path.move(to: CGPoint(x: 0, y: centerY))
                
                // Create a smooth wave pattern
                for x in stride(from: 0, through: width, by: 2) {
                    let normalizedX = x / width
                    let wave = sin((normalizedX * 4 * .pi) + (offset / 50))
                    let y = centerY + (wave * 40)
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
            .stroke(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.primaryRed.opacity(0.3),
                        Color.orange.opacity(0.2),
                        Color.yellow.opacity(0.1)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                lineWidth: 3
            )
        }
    }
}

// MARK: - Pillar Card
struct PillarCard: View {
    let number: Int
    let title: String
    let icon: String
    let iconColor: Color
    let description: String
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer()
                    .frame(height: 20)
                
                VStack(spacing: 20) {
                    // Pillar Number Badge
                    ZStack {
                        Circle()
                            .fill(iconColor.opacity(0.2))
                            .frame(width: 80, height: 80)
                        
                        Text("\(number)")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundColor(iconColor)
                    }
                    
                    // Icon
                    Image(systemName: icon)
                        .font(.system(size: 48))
                        .foregroundColor(iconColor)
                    
                    // Title
                    Text(title)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                    
                    // Description
                    Text(description)
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                }
                
                Spacer()
                    .frame(height: 20)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
        }
    }
}

// MARK: - Trust and Goal Card
struct TrustAndGoalCard: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer()
                    .frame(height: 20)
                
                VStack(spacing: 20) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 48))
                        .foregroundColor(.green)
                    
                    Text("Why Trust This Score?")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                    
                    Text("This isn't guesswork. It's built on the Two-Process Model of Sleep Regulation, a Nobel Prize-winning scientific framework used by sleep researchers worldwide. By combining this with advanced metabolic tracking, we provide you with the most accurate, personalized energy forecast available.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                    
                    Divider()
                        .padding(.vertical, 8)
                    
                    Text("Your Goal:")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Don't just \"manage\" your energy—master it. Use your score to plan your day, optimize your habits, and feel your best, every single day.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                }
                
                Spacer()
                    .frame(height: 20)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
        }
    }
}

// MARK: - Health Factors Intro Card
struct HealthFactorsIntroCard: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer()
                    .frame(height: 20)
                
                VStack(spacing: 20) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 48))
                        .foregroundColor(.purple)
                    
                    Text("8 Key Factors")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                    
                    Text("Your energy score is calculated from 8 key factors. Some are automatically tracked by your device, while others you'll log manually. Together, they create a complete picture of your daily energy patterns.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                    
                    // Tracking type legend
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: "waveform.path")
                                .foregroundColor(.blue)
                            Text("Auto-tracked by HealthKit")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        
                        HStack(spacing: 12) {
                            Image(systemName: "hand.tap.fill")
                                .foregroundColor(.orange)
                            Text("Manually logged by you")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.top, 8)
                }
                
                Spacer()
                    .frame(height: 20)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
        }
    }
}

// MARK: - Factor Card
struct FactorCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let iconColor: Color
    let message: String
    let trackingType: TrackingType
    
    enum TrackingType {
        case automatic  // Tracked by HealthKit automatically
        case manual     // Manually logged by user
        
        var label: String {
            switch self {
            case .automatic: return "Auto"
            case .manual: return "Manual"
            }
        }
        
        var icon: String {
            switch self {
            case .automatic: return "waveform.path"
            case .manual: return "hand.tap.fill"
            }
        }
        
        var color: Color {
            switch self {
            case .automatic: return .blue
            case .manual: return .orange
            }
        }
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer()
                    .frame(height: 20)
                
                VStack(spacing: 20) {
                    // Icon
                    ZStack {
                        Circle()
                            .fill(iconColor.opacity(0.2))
                            .frame(width: 80, height: 80)
                        
                        Image(systemName: icon)
                            .font(.system(size: 36))
                            .foregroundColor(iconColor)
                    }
                    
                    // Title
                    Text(title)
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                    
                    // Subtitle with tracking tag
                    HStack(spacing: 8) {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        // Tracking type tag
                        HStack(spacing: 4) {
                            Image(systemName: trackingType.icon)
                                .font(.caption2)
                            Text(trackingType.label)
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                        .foregroundColor(trackingType.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(trackingType.color.opacity(0.15))
                        )
                    }
                    .multilineTextAlignment(.center)
                    
                    // Message
                    Text(message)
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                }
                
                Spacer()
                    .frame(height: 20)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
        }
    }
}

// MARK: - Dashboard Preview Card
struct DashboardPreviewCard: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer()
                    .frame(height: 20)
                
                VStack(spacing: 20) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 48))
                        .foregroundColor(.purple)
                    
                    Text("Your Personalized Dashboard")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                    
                    Text("After setup, you'll see your energy profile, track your habits, and get personalized recommendations—all in one place.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                    
                    // Preview of energy chart (using mock data)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Energy Profile Preview")
                            .font(.headline)
                            .foregroundColor(.primary)
                            .padding(.horizontal, 24)
                        
                        // Reuse existing chart component with mock data
                        OnboardingEnergyComparisonChart(
                            baselineScores: mockBaselineScores,
                            optimalScores: mockOptimalScores,
                            wakeHour: 7,
                            onboardingData: nil,
                            report: nil,
                            baselineUsesHealthKitData: false
                        )
                        .frame(height: 200)
                        .padding(.horizontal, 24)
                    }
                    .padding(.top, 8)
                    
                    // Feature highlights
                    VStack(alignment: .leading, spacing: 12) {
                        FeatureHighlightRow(
                            icon: "gauge.high",
                            title: "Real-time Energy Score",
                            description: "See your energy level throughout the day"
                        )
                        
                        FeatureHighlightRow(
                            icon: "calendar.badge.clock",
                            title: "Optimal Timing Windows",
                            description: "Know the best times for focus, exercise, and rest"
                        )
                        
                        FeatureHighlightRow(
                            icon: "lightbulb.fill",
                            title: "Personalized Insights",
                            description: "Get recommendations based on your unique patterns"
                        )
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                }
                
                Spacer()
                    .frame(height: 20)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 40)
        }
    }
    
    // Mock data for preview
    private var mockBaselineScores: [Double] {
        // Simulate a typical energy curve (lower in morning/evening, peak midday)
        (0..<24).map { hour in
            let normalizedHour = Double(hour) / 24.0
            let base = 3.0 + sin(normalizedHour * 2 * .pi - .pi/2) * 1.5
            return max(2.0, min(6.0, base))
        }
    }
    
    private var mockOptimalScores: [Double] {
        // Optimal scores are higher, especially during peak hours
        mockBaselineScores.map { min(6.0, $0 + 0.8) }
    }
}

// MARK: - Feature Highlight Row
struct FeatureHighlightRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.primaryRed)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}
