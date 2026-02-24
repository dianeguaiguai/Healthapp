import SwiftUI

// MARK: - Animated Avatar View
struct AnimatedAvatarView: View {
    let config: AvatarConfig
    let currentAction: AvatarAction
    let mood: AvatarMood
    
    @State private var animationAmount: CGFloat = 1.0
    @State private var drinkTilt: Double = 0
    @State private var exerciseLift: CGFloat = 0
    
    var body: some View {
        ZStack {
            switch config.type {
            case .blob:
                BlobAvatarView(action: currentAction, mood: mood, config: config)
            case .cat:
                CatAvatarView(action: currentAction, mood: mood, config: config)
            case .robot:
                RobotAvatarView(action: currentAction, mood: mood, config: config)
            case .human:
                HumanAvatarView(action: currentAction, mood: mood, config: config)
            }
        }
        .scaleEffect(animationAmount)
        .onAppear {
            startIdleAnimation()
        }
    }
    
    private func startIdleAnimation() {
        withAnimation(
            .easeInOut(duration: 2.0)
            .repeatForever(autoreverses: true)
        ) {
            animationAmount = 1.05
        }
    }
}

// MARK: - Blob Avatar
struct BlobAvatarView: View {
    let action: AvatarAction
    let mood: AvatarMood
    let config: AvatarConfig
    
    @State private var blinkEyes = false
    
    var skinTone: Color {
        Color(hex: config.skinTone) ?? Color(red: 1.0, green: 0.83, blue: 0.64)
    }
    
    var body: some View {
        ZStack {
            // Body - Blob shape
            Circle()
                .fill(skinTone)
                .frame(width: 60, height: 60)
            
            // Face based on mood
            VStack(spacing: 8) {
                // Eyes
                HStack(spacing: 12) {
                    Circle()
                        .fill(Color.black)
                        .frame(width: blinkEyes ? 10 : 6, height: blinkEyes ? 2 : 6)
                    Circle()
                        .fill(Color.black)
                        .frame(width: blinkEyes ? 10 : 6, height: blinkEyes ? 2 : 6)
                }
                .offset(y: -8)
                
                // Mouth based on mood
                mouthShape
                    .stroke(Color.black, lineWidth: 2)
                    .frame(width: 20, height: 10)
                    .offset(y: -4)
            }
            
            // Action-specific elements
            actionOverlay
            
            // Hair if not bald
            if config.hairStyle != .bald {
                hairView
                    .offset(y: -35)
            }
        }
        .onAppear {
            startBlinking()
        }
    }
    
    @ViewBuilder
    private var mouthShape: some Shape {
        switch mood {
        case .happy:
            Arc(startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        case .sad:
            Arc(startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        default:
            Path { path in
                path.move(to: CGPoint(x: 0, y: 5))
                path.addLine(to: CGPoint(x: 20, y: 5))
            }
        }
    }
    
    @ViewBuilder
    private var actionOverlay: some View {
        switch action {
        case .drinking:
            WaterBottleView()
                .offset(x: 25, y: -10)
        case .coffee:
            CoffeeCupView()
                .offset(x: 25, y: -10)
        case .eating:
            Text("🍎")
                .font(.title2)
                .offset(x: 25, y: -10)
        case .exercising:
            DumbbellView()
                .offset(x: 25, y: -5)
        case .sleeping:
            Text("💤")
                .font(.caption)
                .offset(x: 20, y: -25)
        case .light:
            Text("☀️")
                .font(.caption)
                .offset(x: 20, y: -25)
        case .recovery:
            Text("🧘")
                .font(.caption)
                .offset(x: 20, y: -25)
        default:
            EmptyView()
        }
    }
    
    @ViewBuilder
    private var hairView: some View {
        Group {
            switch config.hairStyle {
            case .short:
                Ellipse()
                    .fill(Color(hex: config.hairColor) ?? .brown)
                    .frame(width: 50, height: 20)
            case .long:
                VStack(spacing: 0) {
                    Ellipse()
                        .fill(Color(hex: config.hairColor) ?? .brown)
                        .frame(width: 50, height: 20)
                    Rectangle()
                        .fill(Color(hex: config.hairColor) ?? .brown)
                        .frame(width: 45, height: 15)
                }
            case .curly:
                HStack(spacing: 2) {
                    ForEach(0..<5) { _ in
                        Circle()
                            .fill(Color(hex: config.hairColor) ?? .brown)
                            .frame(width: 10, height: 10)
                    }
                }
            case .bald:
                EmptyView()
            }
        }
    }
    
    private func startBlinking() {
        Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.1)) {
                blinkEyes = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.easeInOut(duration: 0.1)) {
                    blinkEyes = false
                }
            }
        }
    }
}

// MARK: - Cat Avatar
struct CatAvatarView: View {
    let action: AvatarAction
    let mood: AvatarMood
    let config: AvatarConfig
    
    var skinTone: Color {
        Color(hex: config.skinTone) ?? Color(red: 1.0, green: 0.83, blue: 0.64)
    }
    
    var body: some View {
        ZStack {
            // Cat body
            Circle()
                .fill(skinTone)
                .frame(width: 60, height: 60)
            
            // Cat ears
            HStack(spacing: 40) {
                Triangle()
                    .fill(skinTone)
                    .frame(width: 20, height: 25)
                Triangle()
                    .fill(skinTone)
                    .frame(width: 20, height: 25)
            }
            .offset(y: -35)
            
            // Cat face
            VStack(spacing: 6) {
                // Eyes
                HStack(spacing: 12) {
                    Capsule()
                        .fill(Color.black)
                        .frame(width: 3, height: 10)
                    Capsule()
                        .fill(Color.black)
                        .frame(width: 3, height: 10)
                }
                
                // Nose and whiskers
                Text("ω")
                    .font(.title3)
            }
            .offset(y: -5)
        }
    }
}

// MARK: - Robot Avatar
struct RobotAvatarView: View {
    let action: AvatarAction
    let mood: AvatarMood
    let config: AvatarConfig
    
    var body: some View {
        ZStack {
            // Robot body
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.gray)
                .frame(width: 60, height: 60)
            
            // Antenna
            VStack(spacing: 0) {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)
                Rectangle()
                    .fill(Color.gray)
                    .frame(width: 2, height: 15)
            }
            .offset(y: -40)
            
            // Robot face
            VStack(spacing: 10) {
                // Eyes - LED style
                HStack(spacing: 15) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.cyan)
                        .frame(width: 12, height: 8)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.cyan)
                        .frame(width: 12, height: 8)
                }
                
                // Mouth - LED grid
                HStack(spacing: 2) {
                    ForEach(0..<5) { _ in
                        Rectangle()
                            .fill(Color.green)
                            .frame(width: 3, height: 3)
                    }
                }
            }
            .offset(y: -2)
        }
    }
}

// MARK: - Human Avatar
struct HumanAvatarView: View {
    let action: AvatarAction
    let mood: AvatarMood
    let config: AvatarConfig
    
    var skinTone: Color {
        Color(hex: config.skinTone) ?? Color(red: 1.0, green: 0.83, blue: 0.64)
    }
    
    var body: some View {
        ZStack {
            // Head
            Circle()
                .fill(skinTone)
                .frame(width: 60, height: 60)
            
            // Arms - positioned at shoulder level (bottom of head circle)
            armsForAction
            
            // Hair
            if config.hairStyle != .bald {
                Group {
                    switch config.hairStyle {
                    case .short:
                        Ellipse()
                            .fill(Color(hex: config.hairColor) ?? .brown)
                            .frame(width: 60, height: 30)
                            .offset(y: -25)
                    case .long:
                        VStack(spacing: 0) {
                            Ellipse()
                                .fill(Color(hex: config.hairColor) ?? .brown)
                                .frame(width: 60, height: 30)
                            Rectangle()
                                .fill(Color(hex: config.hairColor) ?? .brown)
                                .frame(width: 55, height: 20)
                        }
                        .offset(y: -20)
                    case .curly:
                        HStack(spacing: 1) {
                            ForEach(0..<6) { _ in
                                Circle()
                                    .fill(Color(hex: config.hairColor) ?? .brown)
                                    .frame(width: 10, height: 10)
                            }
                        }
                        .offset(y: -28)
                    case .bald:
                        EmptyView()
                    }
                }
            }
            
            // Face features
            VStack(spacing: 8) {
                // Eyes
                HStack(spacing: 15) {
                    Circle()
                        .fill(Color.black)
                        .frame(width: 6, height: 6)
                    Circle()
                        .fill(Color.black)
                        .frame(width: 6, height: 6)
                }
                
                // Nose
                Capsule()
                    .fill(skinTone.opacity(0.3))
                    .frame(width: 4, height: 8)
                
                // Mouth
                mouthForMood
            }
            .offset(y: -2)
            
            // Action overlays (water bottle, coffee, etc.)
            actionOverlay
            
            // Sleep Z's
            if action == .sleeping {
                VStack(spacing: 2) {
                    Text("💤")
                        .font(.title2)
                    Text("💤")
                        .font(.caption)
                        .opacity(0.6)
                }
                .offset(x: 25, y: -20)
            }
        }
    }
    
    @ViewBuilder
    private var armsForAction: some View {
        // All arms positioned at shoulder level (y: 28 = bottom of 60pt head circle with slight offset)
        let shoulderY: CGFloat = 28
        
        switch action {
        case .idle:
            // Idle arms at sides
            HStack(spacing: 60) {
                // Left arm
                ArmView(skinTone: skinTone, style: .atSide, mirrored: true)
                // Right arm
                ArmView(skinTone: skinTone, style: .atSide, mirrored: false)
            }
            .offset(y: shoulderY)
            
        case .drinking, .coffee:
            // Right arm raised to mouth, left at side
            HStack(spacing: 60) {
                ArmView(skinTone: skinTone, style: .atSide, mirrored: true)
                ArmView(skinTone: skinTone, style: .raisedToMouth, mirrored: false)
            }
            .offset(y: shoulderY)
            
        case .eating:
            // Right arm raised to mouth with food
            HStack(spacing: 60) {
                ArmView(skinTone: skinTone, style: .atSide, mirrored: true)
                ArmView(skinTone: skinTone, style: .raisedToMouth, mirrored: false)
            }
            .offset(y: shoulderY)
            
        case .exercising:
            // Both arms flexing
            HStack(spacing: 60) {
                ArmView(skinTone: skinTone, style: .flexing, mirrored: true)
                ArmView(skinTone: skinTone, style: .flexing, mirrored: false)
            }
            .offset(y: shoulderY)
            
        case .sleeping:
            // Arms resting down
            HStack(spacing: 60) {
                ArmView(skinTone: skinTone, style: .resting, mirrored: true)
                ArmView(skinTone: skinTone, style: .resting, mirrored: false)
            }
            .offset(y: shoulderY)
            
        case .happy:
            // Arms raised in joy
            HStack(spacing: 60) {
                ArmView(skinTone: skinTone, style: .raisedHappy, mirrored: true)
                ArmView(skinTone: skinTone, style: .raisedHappy, mirrored: false)
            }
            .offset(y: shoulderY)
            
        case .sad:
            // Arms hanging low
            HStack(spacing: 60) {
                ArmView(skinTone: skinTone, style: .hangingLow, mirrored: true)
                ArmView(skinTone: skinTone, style: .hangingLow, mirrored: false)
            }
            .offset(y: shoulderY)
            
        default:
            // Light, recovery - arms at sides
            HStack(spacing: 60) {
                ArmView(skinTone: skinTone, style: .atSide, mirrored: true)
                ArmView(skinTone: skinTone, style: .atSide, mirrored: false)
            }
            .offset(y: shoulderY)
        }
    }
    
    @ViewBuilder
    private var actionOverlay: some View {
        switch action {
        case .drinking:
            WaterBottleView()
                .offset(x: 25, y: -10)
        case .coffee:
            CoffeeCupView()
                .offset(x: 25, y: -10)
        case .eating:
            Text("🍎")
                .font(.title2)
                .offset(x: 25, y: -10)
        case .exercising:
            DumbbellView()
                .offset(x: 28, y: 5)
        case .light:
            Text("☀️")
                .font(.title2)
                .offset(x: 0, y: -35)
        case .recovery:
            Text("🧘")
                .font(.title2)
                .offset(x: 0, y: 35)
        default:
            EmptyView()
        }
    }
    
    @ViewBuilder
    private var mouthForMood: some View {
        switch mood {
        case .happy:
            Arc(startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
                .stroke(Color.black, lineWidth: 2)
                .frame(width: 18, height: 9)
        case .sad:
            Arc(startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                .stroke(Color.black, lineWidth: 2)
                .frame(width: 18, height: 9)
        default:
            Capsule()
                .fill(Color.black)
                .frame(width: 16, height: 2)
        }
    }
}

// MARK: - Helper Views
struct WaterBottleView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.cyan.opacity(0.3))
                .frame(width: 12, height: 24)
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.cyan.opacity(0.5))
                .frame(width: 14, height: 4)
                .offset(y: -14)
        }
    }
}

struct CoffeeCupView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.brown.opacity(0.7))
                .frame(width: 14, height: 18)
            Path { path in
                path.move(to: CGPoint(x: 14, y: 4))
                path.addCurve(
                    to: CGPoint(x: 14, y: 14),
                    control1: CGPoint(x: 20, y: 6),
                    control2: CGPoint(x: 20, y: 12)
                )
            }
            .stroke(Color.brown.opacity(0.7), lineWidth: 2)
            .offset(x: 0, y: -4)
        }
    }
}

struct DumbbellView: View {
    var body: some View {
        HStack(spacing: 2) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.gray)
                .frame(width: 6, height: 12)
            Rectangle()
                .fill(Color.gray)
                .frame(width: 12, height: 3)
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.gray)
                .frame(width: 6, height: 12)
        }
    }
}

// MARK: - Shapes
struct Arc: Shape {
    var startAngle: Angle
    var endAngle: Angle
    var clockwise: Bool
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: rect.width / 2,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: clockwise
        )
        return path
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Color Extension
extension Color {
    init?(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            return nil
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Arm View
struct ArmView: View {
    let skinTone: Color
    let style: ArmStyle
    let mirrored: Bool
    
    var body: some View {
        Group {
            switch style {
            case .atSide:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 20))
                }
                .stroke(skinTone, lineWidth: 4)
                .offset(y: -20)
                
            case .raisedToMouth:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 20))
                    path.addLine(to: CGPoint(x: 10, y: 10))
                }
                .stroke(skinTone, lineWidth: 4)
                .offset(y: -20)
                
            case .flexing:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 20))
                    path.addLine(to: CGPoint(x: 10, y: 10))
                    path.addLine(to: CGPoint(x: 0, y: 30))
                }
                .stroke(skinTone, lineWidth: 4)
                .offset(y: -20)
                
            case .resting:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 20))
                    path.addLine(to: CGPoint(x: 10, y: 30))
                }
                .stroke(skinTone, lineWidth: 4)
                .offset(y: -20)
                
            case .raisedHappy:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 20))
                    path.addLine(to: CGPoint(x: 10, y: 10))
                    path.addLine(to: CGPoint(x: 0, y: 30))
                }
                .stroke(skinTone, lineWidth: 4)
                .offset(y: -20)
                
            case .hangingLow:
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 20))
                    path.addLine(to: CGPoint(x: 10, y: 30))
                }
                .stroke(skinTone, lineWidth: 4)
                .offset(y: -20)
            }
        }
        .scaleEffect(mirrored ? -1 : 1, anchor: .leading)
    }
}

// MARK: - Arm Style Enum
enum ArmStyle {
    case atSide
    case raisedToMouth
    case flexing
    case resting
    case raisedHappy
    case hangingLow
}