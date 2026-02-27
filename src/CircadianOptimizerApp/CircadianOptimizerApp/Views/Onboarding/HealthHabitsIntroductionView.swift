import SwiftUI
import UIKit

// MARK: - Health Habits Introduction View
/// Horizontal scrollable cards introducing the 3 Pillars and 8 Key Factors
struct HealthHabitsIntroductionView: View {
    let onNext: () -> Void
    let onBack: (() -> Void)?
    
    @State private var expandedPillar: PillarType? = nil
    @State private var tappedPillars: Set<PillarType> = []
    @State private var rotation: Double = 0
    
    private var allPillarsTapped: Bool {
        tappedPillars.count == 3
    }
    
    // Pillar data with existing content (fixed colors for consistent color coding on all iOS versions and dark mode)
    private let pillars: [Pillar] = [
        Pillar(
            type: .circadian,
            name: "The Clock (Timing)",
            emoji: "🕐",
            color: .skyBlue,
            description: "Your brain has a master clock that controls when you feel alert. We map your personal 24-hour rhythm to identify your **Peak Performance Windows**. \n\nDon't swim upstream—schedule your hardest work when your biology says \"Go!\""
        ),
        Pillar(
            type: .metabolic,
            name: "The Battery (Capacity)",
            emoji: "🔋",
            color: .emeraldGreen,
            description: "Think of this as your fuel tank. It drains while you're awake and recharges with sleep. But it's not just about rest—**Food and Hydration** determine your efficiency. \n\nWe track your metabolic fuel to ensure you never run on fumes."
        ),
        Pillar(
            type: .neural,
            name: "The Spark (Motivation)",
            emoji: "⚡",
            color: .energyMedium,
            description: "Energy isn't just physical; it's mental. The Spark measures your **Dopamine Drive**—your motivation to act. \n\nActions like exercise and focus work ignite this system, giving you a \"second wind\" even when your battery is low."
        )
    ]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                // Title Section
                VStack(spacing: 12) {
                    Text("Unlock Your\nHidden Rhythm")
                        .font(.system(size: 36, weight: .bold))
                        .multilineTextAlignment(.center)
                        .padding(.top, 40)
                    
                    Text("Your energy isn't random. It's a biological system you can master.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                
                // Energy Sphere
                EnergySphere(rotation: rotation)
                    .frame(width: 192, height: 192)
                    .padding(.vertical)
                
                // Pillars section
                VStack(spacing: 16) {
                    Text("Tap each pillar to learn more")
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    VStack(spacing: 12) {
                        ForEach(pillars, id: \.type) { pillar in
                            PillarCard(
                                pillar: pillar,
                                isExpanded: expandedPillar == pillar.type,
                                isTapped: tappedPillars.contains(pillar.type)
                            ) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    if expandedPillar == pillar.type {
                                        expandedPillar = nil
                                    } else {
                                        expandedPillar = pillar.type
                                        tappedPillars.insert(pillar.type)
                                    }
                                }
                                
                                let generator = UIImpactFeedbackGenerator(style: .light)
                                generator.impactOccurred()
                            }
                        }
                    }
                }
                .padding(.horizontal)
                
                // Trust & Science Section
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundColor(.emeraldGreen)
                            .font(.title2)
                        Text("Backed by Science")
                            .font(.headline)
                    }
                    
                    Text("Built on the Nobel Prize-winning **Two-Process Model of Sleep Regulation**. We combine your circadian rhythm with metabolic tracking to predict your energy with precision.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(4)
                }
                .padding(24)
                .background(
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color(.secondarySystemBackground))
                        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
                )
                .padding(.horizontal)
                
                // Sticky Bottom Button
                if allPillarsTapped {
                    Button(action: {
                        let generator = UINotificationFeedbackGenerator()
                        generator.notificationOccurred(.success)
                        onNext()
                    }) {
                        Text("Start my journey")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(
                                LinearGradient(
                                    colors: [Color.blue, Color.purple],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                            .shadow(color: Color.blue.opacity(0.3), radius: 8, y: 4)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                
                Spacer(minLength: 20)
            }
        }
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .onAppear {
            startRotation()
        }
    }
    
    private func startRotation() {
        withAnimation(.linear(duration: 8.0).repeatForever(autoreverses: false)) {
            rotation = 360
        }
    }
}

// MARK: - Energy Sphere
struct EnergySphere: View {
    let rotation: Double
    
    var body: some View {
        ZStack {
            // Outer rotating gradient ring
            Circle()
                .fill(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            Color.orange,
                            Color.purple,
                            Color.blue,
                            Color.orange
                        ]),
                        center: .center,
                        startAngle: .degrees(rotation),
                        endAngle: .degrees(rotation + 360)
                    )
                )
                .frame(width: 192, height: 192)
            
            // Inner circle background
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color.blue.opacity(0.1), Color.purple.opacity(0.1)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 176, height: 176)
            
            // Energy icon
            Text("⚡")
                .font(.system(size: 72))
                .scaleEffect(1.0)
                .animation(
                    .easeInOut(duration: 2.0)
                    .repeatForever(autoreverses: true),
                    value: rotation
                )
        }
        .shadow(color: Color.purple.opacity(0.3), radius: 16, y: 8)
    }
}

// MARK: - Pillar Model
enum PillarType: String, CaseIterable, Hashable {
    case metabolic
    case circadian
    case neural
}

struct Pillar: Identifiable {
    let id = UUID()
    let type: PillarType
    let name: String
    let emoji: String
    let color: Color
    let description: String
}

// MARK: - Pillar Card (Updated to match WelcomeScreen design)
struct PillarCard: View {
    let pillar: Pillar
    let isExpanded: Bool
    let isTapped: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    // Icon circle
                    Circle()
                        .fill(pillar.color.opacity(0.2))
                        .frame(width: 64, height: 64)
                        .overlay(
                            Text(pillar.emoji)
                                .font(.system(size: 32))
                        )
                    
                    // Name and status
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pillar.name)
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        if isTapped {
                            Text("✓ Explored")
                                .font(.caption)
                                .foregroundColor(.green)
                        }
                    }
                    
                    Spacer()
                    
                    // Chevron
                    Image(systemName: "chevron.down")
                        .foregroundColor(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isExpanded)
                }
                .padding()
                
                // Expanded description
                if isExpanded {
                    VStack(alignment: .leading, spacing: 8) {
                        Divider()
                            .padding(.horizontal)
                        
                        Text(pillar.description)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.leading)
                            .padding(.horizontal)
                            .padding(.bottom)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .background(isExpanded ? pillar.color.opacity(0.1) : Color(.secondarySystemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        isExpanded ? pillar.color : Color.gray.opacity(0.2),
                        lineWidth: 2
                    )
            )
            .cornerRadius(12)
            .shadow(radius: isExpanded ? 8 : 2)
            .scaleEffect(isExpanded ? 1.0 : 0.98)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isExpanded)
        }
        .buttonStyle(PlainButtonStyle())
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
                            baselineUsesHealthKitData: false,
                            metricsScores: nil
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
