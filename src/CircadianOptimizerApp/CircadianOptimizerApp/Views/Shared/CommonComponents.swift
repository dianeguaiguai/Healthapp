import SwiftUI

// MARK: - Card Component
struct CardView<Content: View>: View {
    let content: Content
    @Environment(\.colorScheme) var colorScheme

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding()
            .background(
                .regularMaterial.opacity(1.0),
                in: RoundedRectangle(cornerRadius: 16)
            )
            .background(
                LinearGradient(
                    colors: [
                        Color.aquaTurquoise.opacity(0.08),
                        Color.crystalBlue.opacity(0.05),
                        Color.oceanDeep.opacity(0.03)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 16)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.aquaTurquoise.opacity(0.4),
                                Color.crystalBlue.opacity(0.2),
                                Color.clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .compositingGroup()
            .shadow(
                color: Color.black.opacity(0.08),
                radius: 20,
                x: 0,
                y: 8
            )
    }
}

// MARK: - Enhanced Glass Container (iOS 26)
struct GlassContainer<Content: View>: View {
    let content: Content
    let depth: GlassDepth
    let cornerRadius: CGFloat
    let isInteractive: Bool
    let waterTheme: Bool

    @Environment(\.colorScheme) var colorScheme
    @State private var isPressed = false
    @State private var isHovered = false

    init(depth: GlassDepth = .medium, cornerRadius: CGFloat = 20, isInteractive: Bool = false, waterTheme: Bool = false, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.depth = depth
        self.cornerRadius = cornerRadius
        self.isInteractive = isInteractive
        self.waterTheme = waterTheme
    }

    var body: some View {
        content
            .padding(depth.padding)
            .background(
                depth.backgroundMaterial.opacity(isPressed ? 0.8 : 1.0),
                in: RoundedRectangle(cornerRadius: cornerRadius)
            )
            .background(
                waterTheme ?
                LinearGradient(
                    colors: [
                        Color.aquaTurquoise.opacity(isHovered ? 0.15 : 0.08),
                        Color.crystalBlue.opacity(0.05),
                        Color.oceanDeep.opacity(isPressed ? 0.08 : 0.03)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ) :
                LinearGradient(
                    colors: [
                        Color.glassHighlight.opacity(isHovered ? 0.2 : 0.1),
                        Color.clear,
                        Color.black.opacity(isPressed ? 0.05 : 0.02)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: cornerRadius)
            )
            .overlay(
                // Enhanced border with inner glow
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(
                        LinearGradient(
                            colors: waterTheme ? [
                                Color.aquaTurquoise.opacity(isHovered ? 0.6 : 0.4),
                                Color.crystalBlue.opacity(isPressed ? 0.3 : 0.2),
                                Color.clear
                            ] : [
                                Color.white.opacity(isHovered ? 0.4 : 0.3),
                                Color.white.opacity(isPressed ? 0.2 : 0.1),
                                Color.clear
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isPressed ? 1.5 : 1
                    )
            )
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: isPressed)
            .animation(.easeInOut(duration: 0.2), value: isHovered)
            .compositingGroup()
            .shadow(
                color: Color.black.opacity(isPressed ? depth.shadowOpacity * 0.6 : depth.shadowOpacity),
                radius: isPressed ? depth.shadowRadius * 0.7 : depth.shadowRadius,
                x: 0,
                y: isPressed ? depth.shadowY * 0.5 : depth.shadowY
            )
            .onTapGesture {
                if isInteractive {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                            isPressed = false
                        }
                    }
                }
            }
            .onHover { hovering in
                if isInteractive {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isHovered = hovering
                    }
                }
            }
    }
}

enum GlassDepth {
    case subtle
    case medium
    case deep
    case prominent

    var backgroundMaterial: Material {
        switch self {
        case .subtle: return .ultraThinMaterial
        case .medium: return .thinMaterial
        case .deep: return .regularMaterial
        case .prominent: return .thickMaterial
        }
    }

    var padding: CGFloat {
        switch self {
        case .subtle: return 12
        case .medium: return 16
        case .deep: return 20
        case .prominent: return 24
        }
    }

    var shadowOpacity: Double {
        switch self {
        case .subtle: return 0.02
        case .medium: return 0.05
        case .deep: return 0.08
        case .prominent: return 0.12
        }
    }

    var shadowRadius: CGFloat {
        switch self {
        case .subtle: return 6
        case .medium: return 12
        case .deep: return 20
        case .prominent: return 30
        }
    }

    var shadowY: CGFloat {
        switch self {
        case .subtle: return 2
        case .medium: return 4
        case .deep: return 8
        case .prominent: return 12
        }
    }
}

// MARK: - Glass Union Container (iOS 26)
/// Creates layered glass effects with hierarchical depth
struct GlassUnion<Content: View>: View {
    let content: Content
    let layers: [GlassLayer]
    let spacing: CGFloat

    init(layers: [GlassLayer], spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.layers = layers
        self.spacing = spacing
    }

    var body: some View {
        ZStack {
            // Background layers (back to front)
            ForEach(Array(layers.enumerated()), id: \.offset) { index, layer in
                RoundedRectangle(cornerRadius: layer.cornerRadius)
                    .fill(layer.depth.backgroundMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: layer.cornerRadius)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.2),
                                        Color.white.opacity(0.05),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.5
                            )
                    )
                    .shadow(
                        color: Color.black.opacity(layer.depth.shadowOpacity),
                        radius: layer.depth.shadowRadius,
                        x: 0,
                        y: layer.depth.shadowY
                    )
                    .offset(x: layer.offset.x, y: layer.offset.y)
                    .scaleEffect(layer.scale)
                    .opacity(layer.opacity)
            }

            // Content on top
            content
                .padding(layers.first?.depth.padding ?? 16)
        }
        .compositingGroup()
    }
}

struct GlassLayer {
    let depth: GlassDepth
    let cornerRadius: CGFloat
    let offset: CGPoint
    let scale: CGFloat
    let opacity: Double

    init(depth: GlassDepth, cornerRadius: CGFloat = 20, offset: CGPoint = .zero, scale: CGFloat = 1.0, opacity: Double = 1.0) {
        self.depth = depth
        self.cornerRadius = cornerRadius
        self.offset = offset
        self.scale = scale
        self.opacity = opacity
    }
}

// MARK: - Preset Glass Union Configurations
extension GlassUnion {
    /// Floating card with subtle depth layers
    static func floatingCard<T: View>(@ViewBuilder content: () -> T) -> GlassUnion<T> {
        GlassUnion<T>(layers: [
            GlassLayer(depth: .subtle, offset: CGPoint(x: 0, y: 4), scale: 0.98, opacity: 0.6),
            GlassLayer(depth: .medium, offset: CGPoint(x: 0, y: 2), scale: 0.99, opacity: 0.8),
            GlassLayer(depth: .deep)
        ], content: content)
    }

    /// Elevated panel with prominent layering
    static func elevatedPanel<T: View>(@ViewBuilder content: () -> T) -> GlassUnion<T> {
        GlassUnion<T>(layers: [
            GlassLayer(depth: .medium, offset: CGPoint(x: 0, y: 8), scale: 0.95, opacity: 0.4),
            GlassLayer(depth: .deep, offset: CGPoint(x: 0, y: 4), scale: 0.97, opacity: 0.6),
            GlassLayer(depth: .prominent)
        ], content: content)
    }

    /// Stacked cards with progressive depth
    static func stackedCards<T: View>(@ViewBuilder content: () -> T) -> GlassUnion<T> {
        GlassUnion<T>(layers: [
            GlassLayer(depth: .subtle, offset: CGPoint(x: 2, y: 6), scale: 0.96, opacity: 0.5),
            GlassLayer(depth: .medium, offset: CGPoint(x: 1, y: 3), scale: 0.98, opacity: 0.7),
            GlassLayer(depth: .deep)
        ], content: content)
    }
}

// MARK: - Fluid Glass Animation Modifiers (iOS 26)
struct FluidGlassAppearance: ViewModifier {
    @State private var opacity: Double = 0
    @State private var scale: CGFloat = 0.95
    @State private var blur: CGFloat = 10

    let delay: Double

    init(delay: Double = 0) {
        self.delay = delay
    }

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .scaleEffect(scale)
            .blur(radius: blur)
            .onAppear {
                withAnimation(.easeOut(duration: 0.6).delay(delay)) {
                    opacity = 1.0
                }
                withAnimation(.spring(response: 0.8, dampingFraction: 0.8).delay(delay)) {
                    scale = 1.0
                }
                withAnimation(.easeOut(duration: 0.4).delay(delay + 0.1)) {
                    blur = 0
                }
            }
    }
}

struct GlassShimmer: ViewModifier {
    @State private var shimmerOffset: CGFloat = -200
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .overlay(
                LinearGradient(
                    colors: [
                        Color.clear,
                        Color.white.opacity(0.3),
                        Color.clear
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 100)
                .offset(x: shimmerOffset)
                .opacity(isActive ? 1 : 0)
            )
            .clipped()
            .onAppear {
                if isActive {
                    withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                        shimmerOffset = 300
                    }
                }
            }
    }
}

extension View {
    /// Adds fluid glass appearance animation
    func fluidGlassAppearance(delay: Double = 0) -> some View {
        self.modifier(FluidGlassAppearance(delay: delay))
    }

    /// Adds glass shimmer effect
    func glassShimmer(isActive: Bool = false) -> some View {
        self.modifier(GlassShimmer(isActive: isActive))
    }
}

// MARK: - Water-Inspired Components (Ocean Theme)

/// Water droplet shaped container with fluid animations
struct WaterDropletContainer<Content: View>: View {
    let content: Content
    let size: CGFloat
    let intensity: WaterIntensity

    @State private var isAnimating = false

    init(size: CGFloat = 200, intensity: WaterIntensity = .gentle, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.size = size
        self.intensity = intensity
    }

    var body: some View {
        content
            .padding(20)
            .frame(width: size, height: size * 1.2)
            .background(
                WaterDropletShape()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.aquaTurquoise.opacity(0.3),
                                Color.crystalBlue.opacity(0.2),
                                Color.oceanDeep.opacity(0.1)
                            ],
                            center: .top,
                            startRadius: 0,
                            endRadius: size * 0.8
                        )
                    )
                    .overlay(
                        WaterDropletShape()
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.aquaTurquoise.opacity(0.6),
                                        Color.crystalBlue.opacity(0.4)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 2
                            )
                    )
            )
            .scaleEffect(isAnimating ? 1.05 : 1.0)
            .animation(.easeInOut(duration: intensity.animationDuration).repeatForever(autoreverses: true), value: isAnimating)
            .onAppear {
                isAnimating = true
            }
    }
}

/// Custom water droplet shape
struct WaterDropletShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()

        let width = rect.width
        let height = rect.height

        // Start at the bottom tip
        path.move(to: CGPoint(x: width * 0.5, y: height))

        // Left curve
        path.addCurve(
            to: CGPoint(x: width * 0.1, y: height * 0.4),
            control1: CGPoint(x: width * 0.1, y: height * 0.8),
            control2: CGPoint(x: width * 0.1, y: height * 0.6)
        )

        // Top left curve
        path.addCurve(
            to: CGPoint(x: width * 0.5, y: height * 0.1),
            control1: CGPoint(x: width * 0.1, y: height * 0.2),
            control2: CGPoint(x: width * 0.3, y: height * 0.1)
        )

        // Top right curve
        path.addCurve(
            to: CGPoint(x: width * 0.9, y: height * 0.4),
            control1: CGPoint(x: width * 0.7, y: height * 0.1),
            control2: CGPoint(x: width * 0.9, y: height * 0.2)
        )

        // Right curve back to bottom
        path.addCurve(
            to: CGPoint(x: width * 0.5, y: height),
            control1: CGPoint(x: width * 0.9, y: height * 0.6),
            control2: CGPoint(x: width * 0.9, y: height * 0.8)
        )

        return path
    }
}

/// Wave animation component
struct WaveAnimationView: View {
    @State private var waveOffset: CGFloat = 0
    let amplitude: CGFloat
    let frequency: CGFloat
    let color: Color
    let speed: Double

    init(amplitude: CGFloat = 20, frequency: CGFloat = 1.5, color: Color = .aquaTurquoise, speed: Double = 2.0) {
        self.amplitude = amplitude
        self.frequency = frequency
        self.color = color
        self.speed = speed
    }

    var body: some View {
        GeometryReader { geometry in
            WaveShape(offset: waveOffset, amplitude: amplitude, frequency: frequency)
                .fill(
                    LinearGradient(
                        colors: [
                            color.opacity(0.7),
                            color.opacity(0.3),
                            color.opacity(0.1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .animation(.linear(duration: speed).repeatForever(autoreverses: false), value: waveOffset)
                .onAppear {
                    waveOffset = geometry.size.width
                }
        }
        .clipped()
    }
}

/// Wave shape for animations
struct WaveShape: Shape {
    var offset: CGFloat
    let amplitude: CGFloat
    let frequency: CGFloat

    var animatableData: CGFloat {
        get { offset }
        set { offset = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = rect.width
        let height = rect.height
        let midHeight = height * 0.5

        path.move(to: CGPoint(x: 0, y: midHeight))

        for x in stride(from: 0, through: width, by: 1) {
            let relativeX = x / width
            let sine = sin((relativeX * frequency * 2 * .pi) + (offset * 0.02))
            let y = midHeight + sine * amplitude
            path.addLine(to: CGPoint(x: x, y: y))
        }

        path.addLine(to: CGPoint(x: width, y: height))
        path.addLine(to: CGPoint(x: 0, y: height))
        path.closeSubpath()

        return path
    }
}

/// Ripple touch effect
struct RippleEffect: ViewModifier {
    @State private var ripples: [RippleData] = []

    func body(content: Content) -> some View {
        content
            .overlay(
                ZStack {
                    ForEach(ripples, id: \.id) { ripple in
                        Circle()
                            .stroke(Color.aquaTurquoise.opacity(0.6), lineWidth: 2)
                            .scaleEffect(ripple.scale)
                            .opacity(ripple.opacity)
                            .position(ripple.position)
                    }
                }
            )
            .onTapGesture { location in
                addRipple(at: location)
            }
    }

    private func addRipple(at position: CGPoint) {
        let ripple = RippleData(position: position)
        ripples.append(ripple)

        withAnimation(.easeOut(duration: 0.8)) {
            if let index = ripples.firstIndex(where: { $0.id == ripple.id }) {
                ripples[index].scale = 3.0
                ripples[index].opacity = 0.0
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            ripples.removeAll { $0.id == ripple.id }
        }
    }
}

struct RippleData {
    let id = UUID()
    let position: CGPoint
    var scale: CGFloat = 0.1
    var opacity: Double = 1.0
}

enum WaterIntensity {
    case calm
    case gentle
    case flowing
    case turbulent

    var animationDuration: Double {
        switch self {
        case .calm: return 4.0
        case .gentle: return 3.0
        case .flowing: return 2.0
        case .turbulent: return 1.0
        }
    }
}

extension View {
    /// Adds ripple touch effect
    func rippleEffect() -> some View {
        self.modifier(RippleEffect())
    }
}

// MARK: - Progress Bar Component
struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 8)

                RoundedRectangle(cornerRadius: 4)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [Color.primaryRed, Color.orange]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: geometry.size.width * value, height: 8)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: value)
            }
        }
        .frame(height: 8)
    }
}

// MARK: - Feature Card Component
struct FeatureCard: View {
    var icon: String? = nil
    var systemIcon: String? = nil
    let iconColor: Color
    let title: String
    let subtitle: String

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(iconColor.opacity(0.15))
                        .frame(width: 44, height: 44)

                    if let icon = icon {
                        Text(icon)
                            .font(.title2)
                            .foregroundColor(iconColor)
                    } else if let systemIcon = systemIcon {
                        Image(systemName: systemIcon)
                            .font(.title3)
                            .foregroundColor(iconColor)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }
        }
    }
}

// MARK: - Sync Option Row
struct SyncOptionRow: View {
    let option: CalendarSyncOption
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Image(systemName: option.icon)
                    .font(.title3)
                    .foregroundColor(isSelected ? .primaryRed : .secondary)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(.subheadline)
                        .fontWeight(isSelected ? .medium : .regular)
                        .foregroundColor(.primary)
                    Text(option.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.primaryRed)
                        .font(.title3)
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(isSelected ? Color.primaryRed.opacity(0.1) : Color.clear)
            .cornerRadius(8)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Active Focus Block Card
// NOTE: ActiveFocusBlockCard has been moved to Views/Schedule/Components/ActiveFocusBlockCard.swift
// The old implementation below has been removed to avoid redeclaration conflicts
/*
struct ActiveFocusBlockCard_OLD: View {
    let block: FocusBlock
    let currentTime: Date
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var distractionManager: DistractionManager
    @State private var timeRemaining: TimeInterval = 0
    @State private var showDistractionList = false
    @State private var showDistractionToast = false
    @State private var lastDistractionId: UUID?
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    @State private var isCountdownActive = false
    
    private var distractionCount: Int {
        distractionManager.getDistractionCount(for: block.id)
    }

    var body: some View {
        CardView {
            VStack(spacing: 16) {
                HStack {
                    Image(systemName: block.type.icon)
                        .foregroundColor(.primaryRed)
                        .font(.title2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(block.title)
                            .font(.headline)
                            .foregroundColor(.primary)

                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 4) {
                        // Distraction badge (only if > 0)
                        if distractionCount > 0 {
                            Button(action: {
                                showDistractionList = true
                            }) {
                                Text("\(distractionCount)")
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.orange)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                        
                        Text(formatTimeRemaining(timeRemaining))
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.primaryRed)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        Text("remaining")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // Progress bar
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Progress")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Spacer()

                        Text("\(Int(progressPercentage))%")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.primaryRed)
                    }

                    ProgressView(value: progressPercentage, total: 100)
                        .progressViewStyle(LinearProgressViewStyle(tint: .primaryRed))
                }

                // Action buttons
                HStack(spacing: 12) {
                    Button(action: {
                        // Mark as completed
                        focusBlockManager.markFocusBlockCompleted(block)
                    }) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Complete")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.green)
                        .cornerRadius(8)
                    }

                    Spacer()
                    
                    // NEW: Visible distraction logging button
                    Button(action: logDistraction) {
                        HStack {
                            Image(systemName: "exclamationmark.circle.fill")
                            Text("Log Distraction")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.red)
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(action: {
                        // Skip this block
                        focusBlockManager.deleteFocusBlock(block)
                    }) {
                        HStack {
                            Image(systemName: "xmark.circle.fill")
                            Text("Skip")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.orange)
                        .cornerRadius(8)
                    }
                }
            }
        }
        .sheet(isPresented: $showDistractionList) {
            DistractionListSheet(blockId: block.id)
        }
        .overlay(
            // Toast notification for distraction logged
            Group {
                if showDistractionToast {
                    DistractionToast(
                        distractionId: lastDistractionId,
                        onDismiss: {
                            showDistractionToast = false
                        }
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            },
            alignment: .top
        )
        .onAppear {
            startTimerIfNeeded()
        }
        .onDisappear {
            stopCountdownTimer()
        }
        .onChange(of: block.id) { oldValue, newValue in
            startTimerIfNeeded()
        }
        // TEMPORARILY DISABLED: Second-precision updates to test CPU usage
        // .onReceive(timeUpdateService.secondPublisher) { _ in
        //     // Update countdown when time changes
        //     updateCountdown()
        // }
    }

    // MARK: - Timer Management

    private func startTimerIfNeeded() {
        updateTimeRemaining() // Update immediately

        // Only start timer if block is still active
        let now = Date()
        if block.actualEndTime > now {
            startCountdownTimer()
        } else {
            stopCountdownTimer()
        }
    }

    private func startCountdownTimer() {
        guard !isCountdownActive else { return } // Prevent multiple calls
        isCountdownActive = true
        // TEMPORARILY DISABLED: timeUpdateService.subscribeToSeconds()
        AppLogger.debug("⚡ [PERFORMANCE] Countdown timer subscription DISABLED to test CPU usage", category: .general)
    }

    private func stopCountdownTimer() {
        guard isCountdownActive else { return } // Prevent multiple calls
        isCountdownActive = false
        // TEMPORARILY DISABLED: timeUpdateService.unsubscribeFromSeconds()
        AppLogger.debug("⚡ [PERFORMANCE] Countdown timer unsubscription DISABLED to test CPU usage", category: .general)
    }

    private func updateCountdown() {
        guard isCountdownActive else { return }

        let now = Date()
        let newTimeRemaining = max(0, block.actualEndTime.timeIntervalSince(now))

        // Only update if time actually changed (reduce unnecessary SwiftUI updates)
        if abs(newTimeRemaining - timeRemaining) >= 1.0 {
            timeRemaining = newTimeRemaining
        }

        // Stop timer immediately when block completes
        if newTimeRemaining <= 0 {
            stopCountdownTimer()
            timeRemaining = 0
        }
    }

    private func logDistraction() {
        // Log the distraction
        distractionManager.logDistraction(blockId: block.id, source: .user)
        
        // Get the last distraction ID for undo functionality
        if let lastDistraction = distractionManager.getDistractions(for: block.id).last {
            lastDistractionId = lastDistraction.id
        }
        
        // Show toast
        withAnimation {
            showDistractionToast = true
        }
        
        // Auto-dismiss toast after 2 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation {
                showDistractionToast = false
            }
        }
        
        // Play haptic
        HapticManager.shared.playDistractionLogged()
        
        AppLogger.info("Distraction logged for block \(block.id)", category: .focusBlock)
    }

    private var progressPercentage: Double {
        let totalDuration = block.duration
        let elapsed = currentTime.timeIntervalSince(block.startTime)
        let progress = min(max(elapsed / totalDuration * 100, 0), 100)
        return progress
    }

    private func updateTimeRemaining() {
        let endTime = block.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(currentTime))
    }

    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / Int(AppConstants.Duration.oneHour)
        let minutes = Int(timeInterval) % Int(AppConstants.Duration.oneHour) / 60
        let seconds = Int(timeInterval) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
}
*/

// MARK: - Custom Tab Bar
struct CustomTabBar: View {
    @Binding var selectedTab: Tab
    @Binding var isScrolling: Bool

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Tab.visibleTabs, id: \.self) { tab in
                Button(action: {
                    HapticManager.shared.impact(style: .light)
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        selectedTab = tab
                    }
                }) {
                    VStack(spacing: isScrolling ? 2 : 3) {
                        Image(systemName: tab.icon)
                            .font(isScrolling ? .system(size: 10) : .system(size: 12))
                            .foregroundStyle(selectedTab == tab ? .white : .secondary)

                        if !isScrolling {
                            Text(tab.title)
                                .font(.system(size: 9, weight: .medium))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .foregroundStyle(selectedTab == tab ? .white : .secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: isScrolling ? 36 : 40)
                    .padding(.horizontal, 6)
                    .padding(.vertical, isScrolling ? 3 : 5)
                    .background(
                        Group {
                            if selectedTab == tab {
                                if #available(iOS 26.0, *) {
                                    // iOS 26 Interactive Glass Effect with blue background
                                    Capsule()
                                        .fill(Color.crystalBlue)
                                        .glassEffect(.regular.tint(.crystalBlue).interactive(), in: .capsule)
                                        .overlay(
                                            Capsule()
                                                .stroke(Color.aquaTurquoise.opacity(0.6), lineWidth: 1)
                                        )
                                } else {
                                    // Fallback for iOS < 26 - solid blue background
                                    Capsule()
                                        .fill(Color.crystalBlue)
                                        .overlay(
                                            Capsule()
                                                .stroke(Color.aquaTurquoise.opacity(0.6), lineWidth: 1)
                                        )
                                }
                            } else {
                                if #available(iOS 26.0, *) {
                                    // iOS 26 Subtle glass for unselected
                                    Capsule()
                                        .fill(.clear)
                                        .glassEffect(.clear, in: .capsule)
                                        .opacity(0.3)
                                } else {
                                    // Fallback for iOS < 26
                                    Capsule()
                                        .fill(.ultraThinMaterial)
                                        .opacity(0.3)
                                }
                            }
                        }
                    )
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: selectedTab == tab)
                    .animation(.easeInOut(duration: 0.3), value: isScrolling)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground).opacity(0.3))
                .shadow(color: Color.black.opacity(0.1), radius: 8, x: 0, y: 2)
        )
        .modifier(TabBarGlassModifier())
        .compositingGroup()
        // Match the width of EnergyNowCard by using the same horizontal padding
        .padding(.horizontal, Spacing.screenPadding)
    }
}

// MARK: - Tab Bar Glass Modifier
struct TabBarGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
        } else {
            content
        }
    }
}

// MARK: - App Selection Card
struct AppSelectionCard: View {
    let app: DistractionApp
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 12) {
                // Custom icon for RedNote, SF Symbol for others
                if app.name == "RedNote" {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isSelected ? .white : .red)
                        .frame(width: 36, height: 36)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(isSelected ? .clear : .red, lineWidth: 2)
                        )
                } else {
                    Image(systemName: app.icon)
                        .font(.system(size: 36))
                        .foregroundColor(isSelected ? .white : .primaryRed)
                }
                
                Text(app.name)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(isSelected ? .white : .primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 100)
            .background(isSelected ? Color.primaryRed : Color(.systemGray6))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.primaryRed : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Layout Components

struct AppChipFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(
            in: proposal.replacingUnspecifiedDimensions().width,
            subviews: subviews,
            spacing: spacing
        )
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = FlowResult(
            in: bounds.width,
            subviews: subviews,
            spacing: spacing
        )
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + result.positions[index].x, y: bounds.minY + result.positions[index].y), proposal: .unspecified)
        }
    }

    struct FlowResult {
        var size: CGSize = .zero
        var positions: [CGPoint] = []

        init(in maxWidth: CGFloat, subviews: Subviews, spacing: CGFloat) {
            var currentX: CGFloat = 0
            var currentY: CGFloat = 0
            var lineHeight: CGFloat = 0

            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)

                if currentX + size.width > maxWidth && currentX > 0 {
                    // New line
                    currentX = 0
                    currentY += lineHeight + spacing
                    lineHeight = 0
                }

                positions.append(CGPoint(x: currentX, y: currentY))
                currentX += size.width + spacing
                lineHeight = max(lineHeight, size.height)
            }

            self.size = CGSize(width: maxWidth, height: currentY + lineHeight)
        }
    }
}

// MARK: - Setup Step Row

struct SetupStepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Text("\(number)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 16, height: 16)
                .background(Color.primaryRed)
                .clipShape(Circle())

            Text(text)
                .font(.caption)
                .foregroundColor(.primary)
        }
    }
}

// MARK: - Tab Visibility Environment Key

private struct IsTabVisibleKey: EnvironmentKey {
    static let defaultValue: Bool = true
}

extension EnvironmentValues {
    var isTabVisible: Bool {
        get { self[IsTabVisibleKey.self] }
        set { self[IsTabVisibleKey.self] = newValue }
    }
}
