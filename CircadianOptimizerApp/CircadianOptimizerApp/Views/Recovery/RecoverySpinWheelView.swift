import SwiftUI

// MARK: - Evidence-Based Recovery Activity Catalog
/// Activities ranked by scientific evidence for energy restoration
/// References: Huberman Lab NSDR, Bevel breathwork study 2025,
/// UCL exercise recovery, micro-break meta-analysis 2022
struct RecoveryActivityCatalog {
    
    struct CatalogActivity: Identifiable {
        let id = UUID()
        let name: String
        let icon: String
        let emoji: String
        let color: Color
        let category: Category
        let duration: String          // e.g. "10-20 min"
        let scienceNote: String       // Brief research backing
        let energyRestoration: Double // 1-5 scale
        let description: String
        
        enum Category: String, CaseIterable {
            case physiological = "Body"
            case psychological = "Mind"
            case movement = "Movement"
            case sensory = "Sensory"
        }
    }
    
    static let all: [CatalogActivity] = [
        // --- TOP TIER: Strongest research evidence ---
        CatalogActivity(
            name: "NSDR",
            icon: "brain.head.profile",
            emoji: "🧠",
            color: .indigo,
            category: .physiological,
            duration: "10-20 min",
            scienceNote: "Restores dopamine +65%, accelerates learning by 50%",
            energyRestoration: 5.0,
            description: "Non-Sleep Deep Rest (Yoga Nidra) — lie down, follow guided body scan with extended exhales"
        ),
        CatalogActivity(
            name: "Power Nap",
            icon: "bed.double.fill",
            emoji: "😴",
            color: .blue,
            category: .physiological,
            duration: "10-20 min",
            scienceNote: "NASA: 26-min nap = +34% alertness, +54% performance",
            energyRestoration: 5.0,
            description: "Short nap before 3PM — set alarm for 20 min max to avoid sleep inertia"
        ),
        CatalogActivity(
            name: "Nature Walk",
            icon: "leaf.fill",
            emoji: "🌿",
            color: .green,
            category: .movement,
            duration: "10-20 min",
            scienceNote: "Park walks reduce fatigue & tension (effect size 0.22-0.58)",
            energyRestoration: 4.5,
            description: "Walk outside in a green space — nature exposure amplifies recovery"
        ),
        
        // --- HIGH TIER: Strong evidence ---
        CatalogActivity(
            name: "Box Breathing",
            icon: "wind",
            emoji: "🌬️",
            color: .cyan,
            category: .physiological,
            duration: "5-10 min",
            scienceNote: "Cyclic sighing reduces cortisol more than meditation",
            energyRestoration: 4.0,
            description: "Inhale 4s → Hold 4s → Exhale 4s → Hold 4s. Repeat 6-10 cycles"
        ),
        CatalogActivity(
            name: "Meditation",
            icon: "sparkles",
            emoji: "🧘",
            color: .purple,
            category: .psychological,
            duration: "10-15 min",
            scienceNote: "Reduces stress biomarkers in large RCT (Nature 2024)",
            energyRestoration: 4.0,
            description: "Guided mindfulness meditation — focus on breath and body sensations"
        ),
        CatalogActivity(
            name: "Stretching",
            icon: "figure.flexibility",
            emoji: "🤸",
            color: .orange,
            category: .movement,
            duration: "5-10 min",
            scienceNote: "Active micro-breaks boost vigor and reduce fatigue",
            energyRestoration: 3.5,
            description: "Dynamic stretches for neck, shoulders, back, and hips"
        ),
        CatalogActivity(
            name: "Cold Splash",
            icon: "snowflake",
            emoji: "🧊",
            color: .teal,
            category: .sensory,
            duration: "1-3 min",
            scienceNote: "Cold exposure increases norepinephrine +200-300%",
            energyRestoration: 4.0,
            description: "Splash cold water on face, or cold shower for 30-90 seconds"
        ),
        
        // --- GOOD TIER: Solid supporting evidence ---
        CatalogActivity(
            name: "Music Break",
            icon: "music.note",
            emoji: "🎵",
            color: .pink,
            category: .sensory,
            duration: "5-15 min",
            scienceNote: "Music reduces cortisol and restores dopamine baseline",
            energyRestoration: 3.5,
            description: "Listen to your favorite uplifting or calming music"
        ),
        CatalogActivity(
            name: "Hydrate",
            icon: "drop.fill",
            emoji: "💧",
            color: .blue,
            category: .physiological,
            duration: "2-5 min",
            scienceNote: "Even 1-2% dehydration impairs cognitive performance",
            energyRestoration: 2.5,
            description: "Drink a full glass of water — add electrolytes if exercising"
        ),
        CatalogActivity(
            name: "Sunlight",
            icon: "sun.max.fill",
            emoji: "☀️",
            color: .yellow,
            category: .sensory,
            duration: "5-10 min",
            scienceNote: "Morning/afternoon light boosts cortisol & serotonin",
            energyRestoration: 3.5,
            description: "Step outside and look toward the sky (not directly at sun)"
        ),
        CatalogActivity(
            name: "Journaling",
            icon: "pencil.and.outline",
            emoji: "📝",
            color: .brown,
            category: .psychological,
            duration: "5-10 min",
            scienceNote: "Expressive writing reduces intrusive thoughts & stress",
            energyRestoration: 3.0,
            description: "Write down thoughts, gratitude, or brain-dump your worries"
        ),
        CatalogActivity(
            name: "Snack",
            icon: "fork.knife",
            emoji: "🥜",
            color: Color(red: 0.6, green: 0.4, blue: 0.2),
            category: .physiological,
            duration: "5-10 min",
            scienceNote: "Blood sugar regulation prevents cognitive fatigue",
            energyRestoration: 2.5,
            description: "Small protein-rich snack — nuts, yogurt, or fruit with cheese"
        ),
    ]
    
    /// Activities suitable for the spin wheel (top-tier + high-tier, fun variety)
    static var spinWheelActivities: [CatalogActivity] {
        // Select a fun mix that covers all categories
        return [
            all[0],  // NSDR
            all[1],  // Power Nap
            all[2],  // Nature Walk
            all[3],  // Box Breathing
            all[4],  // Meditation
            all[5],  // Stretching
            all[6],  // Cold Splash
            all[7],  // Music Break
            all[9],  // Sunlight
            all[8],  // Hydrate
        ]
    }
}

// MARK: - Recovery Spin Wheel View
struct RecoverySpinWheelView: View {
    let onActivitySelected: (RecoveryActivityCatalog.CatalogActivity) -> Void
    
    private let activities = RecoveryActivityCatalog.spinWheelActivities
    
    @State private var rotation: Double = 0
    @State private var isSpinning = false
    @State private var selectedIndex: Int? = nil
    @State private var showResult = false
    @State private var resultScale: CGFloat = 0.5
    @State private var arrowBounce: CGFloat = 0
    
    private let wheelSize: CGFloat = 280
    
    var body: some View {
        VStack(spacing: 20) {
            // Title
            HStack(spacing: 8) {
                Text("🎰")
                    .font(.title2)
                Text("Recovery Roulette")
                    .font(.title3.bold())
                    .foregroundColor(.primary)
            }
            
            Text("Spin to discover your recovery activity!")
                .font(.caption)
                .foregroundColor(.secondary)
            
            // Wheel + Arrow
            ZStack {
                // The wheel
                SpinWheel(
                    activities: activities,
                    size: wheelSize,
                    rotation: rotation
                )
                .frame(width: wheelSize, height: wheelSize)
                
                // Center circle
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [.white, Color(.systemGray6)],
                            center: .center,
                            startRadius: 0,
                            endRadius: 30
                        )
                    )
                    .frame(width: 50, height: 50)
                    .shadow(color: .black.opacity(0.2), radius: 4)
                    .overlay(
                        Text(isSpinning ? "🌀" : "🎯")
                            .font(.title3)
                    )
                
                // Arrow indicator (top)
                VStack {
                    Image(systemName: "arrowtriangle.down.fill")
                        .font(.title2)
                        .foregroundColor(.red)
                        .shadow(color: .red.opacity(0.5), radius: 4)
                        .offset(y: arrowBounce)
                    Spacer()
                }
                .frame(height: wheelSize + 30)
            }
            .padding(.vertical, 8)
            
            // Spin button
            if !showResult {
                Button(action: spin) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.trianglehead.2.clockwise.rotate.90")
                            .font(.headline)
                            .rotationEffect(.degrees(isSpinning ? 360 : 0))
                            .animation(
                                isSpinning ? .linear(duration: 1).repeatForever(autoreverses: false) : .default,
                                value: isSpinning
                            )
                        Text(isSpinning ? "Spinning..." : "SPIN!")
                            .font(.headline.bold())
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(
                                LinearGradient(
                                    colors: isSpinning ? [.gray, .gray.opacity(0.8)] : [.red, .orange],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .shadow(color: isSpinning ? .clear : .red.opacity(0.3), radius: 8, y: 4)
                }
                .disabled(isSpinning)
                .padding(.horizontal, 20)
            }
            
            // Result card
            if showResult, let idx = selectedIndex {
                let activity = activities[idx]
                
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        Text(activity.emoji)
                            .font(.largeTitle)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(activity.name)
                                .font(.headline.bold())
                                .foregroundColor(.primary)
                            
                            Text(activity.duration)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        // Energy stars
                        HStack(spacing: 2) {
                            ForEach(0..<5) { i in
                                Image(systemName: Double(i) < activity.energyRestoration ? "star.fill" : "star")
                                    .font(.system(size: 10))
                                    .foregroundColor(.yellow)
                            }
                        }
                    }
                    
                    Text(activity.scienceNote)
                        .font(.caption)
                        .foregroundColor(.green)
                        .italic()
                    
                    Text(activity.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                    
                    HStack(spacing: 12) {
                        Button(action: {
                            withAnimation(.spring()) {
                                showResult = false
                                selectedIndex = nil
                            }
                        }) {
                            Text("Spin Again")
                                .font(.subheadline.bold())
                                .foregroundColor(.orange)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color.orange, lineWidth: 1.5)
                                )
                        }
                        
                        Button(action: {
                            onActivitySelected(activity)
                            HapticManager.shared.notification(type: .success)
                        }) {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("Let's Go!")
                            }
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(activity.color)
                            )
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color(.systemBackground))
                        .shadow(color: activity.color.opacity(0.3), radius: 12, y: 4)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(activity.color.opacity(0.3), lineWidth: 1)
                )
                .scaleEffect(resultScale)
                .padding(.horizontal, 4)
                .onAppear {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                        resultScale = 1.0
                    }
                }
            }
        }
    }
    
    private func spin() {
        guard !isSpinning else { return }
        
        isSpinning = true
        showResult = false
        selectedIndex = nil
        resultScale = 0.5
        
        HapticManager.shared.impact(style: .heavy)
        
        // Bounce arrow
        withAnimation(.easeInOut(duration: 0.2).repeatCount(3, autoreverses: true)) {
            arrowBounce = -8
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            arrowBounce = 0
        }
        
        // Random target
        let targetIndex = Int.random(in: 0..<activities.count)
        let sliceAngle = 360.0 / Double(activities.count)
        
        // Calculate target rotation:
        // The arrow is at the top (0 degrees). We want the targetIndex slice
        // to end up under the arrow. Each slice starts at sliceAngle * index.
        // The center of the target slice is at sliceAngle * index + sliceAngle/2.
        // Since rotation is applied to the wheel, we need to rotate so that
        // the slice center aligns with the top (which is -90 degrees in our coordinate).
        let targetSliceCenter = sliceAngle * Double(targetIndex) + sliceAngle / 2.0
        
        // Add multiple full rotations for drama (5-8 full spins)
        let fullSpins = Double(Int.random(in: 5...8)) * 360.0
        let targetRotation = fullSpins + (360.0 - targetSliceCenter)
        
        // Animate with deceleration
        withAnimation(.easeOut(duration: 3.5)) {
            rotation += targetRotation
        }
        
        // Haptic ticks during spin
        for i in 0..<15 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.2) {
                if isSpinning {
                    HapticManager.shared.impact(style: .light)
                }
            }
        }
        
        // Show result after spin completes
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.7) {
            isSpinning = false
            selectedIndex = targetIndex
            
            HapticManager.shared.notification(type: .success)
            
            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                showResult = true
            }
        }
    }
}

// MARK: - Spin Wheel Drawing
struct SpinWheel: View {
    let activities: [RecoveryActivityCatalog.CatalogActivity]
    let size: CGFloat
    let rotation: Double
    
    var body: some View {
        ZStack {
            ForEach(Array(activities.enumerated()), id: \.element.id) { index, activity in
                WheelSlice(
                    startAngle: sliceAngle * Double(index),
                    endAngle: sliceAngle * Double(index + 1),
                    color: activity.color,
                    emoji: activity.emoji,
                    name: activity.name,
                    size: size
                )
            }
        }
        .rotationEffect(.degrees(rotation))
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(Color(.systemGray3), lineWidth: 3)
        )
        .shadow(color: .black.opacity(0.15), radius: 8)
    }
    
    private var sliceAngle: Double {
        360.0 / Double(activities.count)
    }
}

// MARK: - Individual Wheel Slice
struct WheelSlice: View {
    let startAngle: Double
    let endAngle: Double
    let color: Color
    let emoji: String
    let name: String
    let size: CGFloat
    
    var body: some View {
        ZStack {
            // Slice shape
            Path { path in
                let center = CGPoint(x: size / 2, y: size / 2)
                let radius = size / 2
                path.move(to: center)
                path.addArc(
                    center: center,
                    radius: radius,
                    startAngle: .degrees(startAngle - 90),
                    endAngle: .degrees(endAngle - 90),
                    clockwise: false
                )
                path.closeSubpath()
            }
            .fill(
                LinearGradient(
                    colors: [color.opacity(0.85), color.opacity(0.6)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            
            // Slice border
            Path { path in
                let center = CGPoint(x: size / 2, y: size / 2)
                let radius = size / 2
                path.move(to: center)
                path.addArc(
                    center: center,
                    radius: radius,
                    startAngle: .degrees(startAngle - 90),
                    endAngle: .degrees(endAngle - 90),
                    clockwise: false
                )
                path.closeSubpath()
            }
            .stroke(Color.white.opacity(0.6), lineWidth: 1)
            
            // Emoji + label positioned in the slice
            // midAngle is the visual angle from center of slice (0 = right, 90 = down)
            let midAngle = (startAngle + endAngle) / 2.0 - 90.0
            let labelRadius = size * 0.33
            let center = CGPoint(x: size / 2, y: size / 2)
            let labelX = center.x + labelRadius * cos(midAngle * .pi / 180)
            let labelY = center.y + labelRadius * sin(midAngle * .pi / 180)
            
            // Rotate text to point outward from center, and flip if in bottom half
            // so text is always readable (not upside down)
            let textRotation: Double = {
                let baseRotation = midAngle + 90 // point text outward
                // Normalize to 0-360 range
                let normalized = baseRotation.truncatingRemainder(dividingBy: 360)
                let angle = normalized < 0 ? normalized + 360 : normalized
                // If the text would be upside down (pointing roughly downward), flip 180°
                if angle > 90 && angle < 270 {
                    return baseRotation + 180
                }
                return baseRotation
            }()
            
            VStack(spacing: 1) {
                Text(emoji)
                    .font(.system(size: 18))
                Text(name)
                    .font(.system(size: 7, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            .position(x: labelX, y: labelY)
            .rotationEffect(.degrees(textRotation))
        }
    }
}

// MARK: - Recovery Activity List View (Browse All)
struct RecoveryActivityListView: View {
    let onActivitySelected: (RecoveryActivityCatalog.CatalogActivity) -> Void
    var selectedActivityName: String? = nil
    @State private var selectedCategory: RecoveryActivityCatalog.CatalogActivity.Category? = nil
    
    private var filteredActivities: [RecoveryActivityCatalog.CatalogActivity] {
        guard let category = selectedCategory else {
            return RecoveryActivityCatalog.all
        }
        return RecoveryActivityCatalog.all.filter { $0.category == category }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Section header
            HStack(spacing: 8) {
                Text("📋")
                    .font(.title2)
                Text("All Recovery Activities")
                    .font(.title3.bold())
                    .foregroundColor(.primary)
            }
            
            // Category filter chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    RecoveryFilterChip(
                        label: "All",
                        isSelected: selectedCategory == nil,
                        color: .gray,
                        action: { selectedCategory = nil }
                    )
                    
                    ForEach(RecoveryActivityCatalog.CatalogActivity.Category.allCases, id: \.rawValue) { category in
                        RecoveryFilterChip(
                            label: categoryLabel(category),
                            isSelected: selectedCategory == category,
                            color: categoryColor(category),
                            action: { selectedCategory = category }
                        )
                    }
                }
            }
            
            // Activity cards
            LazyVStack(spacing: 10) {
                ForEach(filteredActivities) { activity in
                    RecoveryCatalogCard(
                        activity: activity,
                        isSelected: selectedActivityName == activity.name
                    ) {
                        onActivitySelected(activity)
                    }
                }
            }
        }
    }
    
    private func categoryLabel(_ category: RecoveryActivityCatalog.CatalogActivity.Category) -> String {
        switch category {
        case .physiological: return "🧬 Body"
        case .psychological: return "🧠 Mind"
        case .movement: return "🏃 Movement"
        case .sensory: return "👁 Sensory"
        }
    }
    
    private func categoryColor(_ category: RecoveryActivityCatalog.CatalogActivity.Category) -> Color {
        switch category {
        case .physiological: return .blue
        case .psychological: return .purple
        case .movement: return .green
        case .sensory: return .orange
        }
    }
}

// MARK: - Recovery Filter Chip
struct RecoveryFilterChip: View {
    let label: String
    let isSelected: Bool
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            action()
            HapticManager.shared.impact(style: .light)
        }) {
            Text(label)
                .font(.caption.bold())
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(isSelected ? color : Color(.systemGray6))
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Recovery Catalog Card
struct RecoveryCatalogCard: View {
    let activity: RecoveryActivityCatalog.CatalogActivity
    var isSelected: Bool = false
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: {
            onSelect()
            HapticManager.shared.impact(style: .medium)
        }) {
            HStack(spacing: 14) {
                // Emoji circle
                ZStack {
                    Circle()
                        .fill(isSelected ? activity.color.opacity(0.25) : activity.color.opacity(0.15))
                        .frame(width: 48, height: 48)
                    Text(activity.emoji)
                        .font(.title3)
                }
                
                // Info
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(activity.name)
                            .font(.subheadline.bold())
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.subheadline)
                                .foregroundColor(activity.color)
                        }
                        
                        Text(activity.duration)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(
                                Capsule().fill(Color(.systemGray6))
                            )
                    }
                    
                    Text(activity.scienceNote)
                        .font(.caption2)
                        .foregroundColor(.green)
                        .lineLimit(1)
                    
                    // Energy stars
                    HStack(spacing: 2) {
                        ForEach(0..<5) { i in
                            Image(systemName: Double(i) < activity.energyRestoration ? "star.fill" : "star")
                                .font(.system(size: 8))
                                .foregroundColor(.yellow)
                        }
                        Text("restoration")
                            .font(.system(size: 8))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? activity.color.opacity(0.08) : Color(.systemBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? activity.color : Color(.systemGray5), lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
}

// MARK: - Preview
#Preview {
    ScrollView {
        VStack(spacing: 32) {
            RecoverySpinWheelView { activity in
                print("Selected: \(activity.name)")
            }
            
            Divider()
            
            RecoveryActivityListView { activity in
                print("Selected from list: \(activity.name)")
            }
        }
        .padding()
    }
}
