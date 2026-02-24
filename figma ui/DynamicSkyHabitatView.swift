import SwiftUI

// MARK: - Dynamic Sky Habitat View
struct DynamicSkyHabitatView<Content: View>: View {
    let currentTime: Date
    let content: Content
    
    @State private var stars: [Star] = []
    
    init(currentTime: Date, @ViewBuilder content: () -> Content) {
        self.currentTime = currentTime
        self.content = content()
    }
    
    var body: some View {
        ZStack {
            // Sky gradient background
            skyGradient
                .animation(.easeInOut(duration: 1.0), value: timeOfDay)
            
            // Stars (only at night)
            if isNight {
                ForEach(stars) { star in
                    Circle()
                        .fill(Color.white)
                        .frame(width: star.size, height: star.size)
                        .position(x: star.x, y: star.y)
                        .opacity(star.opacity)
                        .animation(
                            .easeInOut(duration: 2.0)
                            .repeatForever(autoreverses: true)
                            .delay(star.delay),
                            value: star.opacity
                        )
                }
            }
            
            // Sun or Moon
            celestialBody
            
            // Clouds (during day)
            if !isNight {
                cloudsView
            }
            
            // Ground/Floor gradient
            VStack {
                Spacer()
                LinearGradient(
                    colors: [Color.black.opacity(0), Color.black.opacity(0.1)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 100)
            }
            
            // Content overlay
            content
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .onAppear {
            generateStars()
        }
    }
    
    // MARK: - Sky Gradient
    private var skyGradient: LinearGradient {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        let colors: [Color]
        
        switch hour {
        case 5..<7: // Sunrise
            colors = [
                Color(red: 0.29, green: 0.15, blue: 0.56), // Indigo
                Color(red: 1.0, green: 0.6, blue: 0.2),    // Orange
                Color(red: 1.0, green: 0.9, blue: 0.4)     // Yellow
            ]
        case 7..<11: // Morning
            colors = [
                Color(red: 0.53, green: 0.81, blue: 0.92), // Sky blue
                Color(red: 0.68, green: 0.85, blue: 0.9),
                Color(red: 1.0, green: 0.98, blue: 0.8)
            ]
        case 11..<15: // Noon
            colors = [
                Color(red: 0.39, green: 0.58, blue: 0.93), // Bright blue
                Color(red: 0.4, green: 0.71, blue: 0.98),
                Color(red: 0.53, green: 0.81, blue: 0.98)
            ]
        case 15..<18: // Afternoon/Golden hour
            colors = [
                Color(red: 0.39, green: 0.58, blue: 0.93), // Blue
                Color(red: 1.0, green: 0.7, blue: 0.4),    // Orange
                Color(red: 1.0, green: 0.9, blue: 0.5)     // Yellow
            ]
        case 18..<20: // Sunset
            colors = [
                Color(red: 0.29, green: 0.15, blue: 0.56), // Purple
                Color(red: 0.91, green: 0.35, blue: 0.6),  // Pink
                Color(red: 1.0, green: 0.55, blue: 0.25)   // Orange
            ]
        default: // Night
            colors = [
                Color(red: 0.06, green: 0.03, blue: 0.18), // Deep indigo
                Color(red: 0.18, green: 0.08, blue: 0.31), // Purple
                Color(red: 0.12, green: 0.05, blue: 0.26)  // Indigo
            ]
        }
        
        return LinearGradient(
            colors: colors,
            startPoint: .top,
            endPoint: .bottom
        )
    }
    
    // MARK: - Celestial Body (Sun/Moon)
    @ViewBuilder
    private var celestialBody: some View {
        VStack {
            HStack {
                Spacer()
                if isNight {
                    moonView
                        .padding(.trailing, 30)
                        .padding(.top, 20)
                } else {
                    sunView
                        .padding(.trailing, 30)
                        .padding(.top, 20)
                }
            }
            Spacer()
        }
    }
    
    private var sunView: some View {
        ZStack {
            // Sun rays
            ForEach(0..<8) { index in
                Capsule()
                    .fill(Color.yellow.opacity(0.6))
                    .frame(width: 3, height: 15)
                    .offset(y: -35)
                    .rotationEffect(.degrees(Double(index) * 45))
            }
            
            // Sun core
            Circle()
                .fill(Color.yellow)
                .frame(width: 50, height: 50)
                .shadow(color: .yellow.opacity(0.5), radius: 10)
        }
        .opacity(0.9)
    }
    
    private var moonView: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.9))
                .frame(width: 50, height: 50)
                .shadow(color: .white.opacity(0.3), radius: 10)
            
            // Moon craters
            Circle()
                .fill(Color.gray.opacity(0.3))
                .frame(width: 8, height: 8)
                .offset(x: -10, y: -8)
            
            Circle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: 12, height: 12)
                .offset(x: 8, y: 5)
        }
    }
    
    // MARK: - Clouds
    private var cloudsView: some View {
        ZStack {
            CloudShape()
                .fill(Color.white.opacity(0.7))
                .frame(width: 80, height: 35)
                .offset(x: -120, y: 40)
                .modifier(FloatingModifier(duration: 4.0, delay: 0))
            
            CloudShape()
                .fill(Color.white.opacity(0.6))
                .frame(width: 70, height: 30)
                .offset(x: 100, y: 80)
                .modifier(FloatingModifier(duration: 5.0, delay: 1.0))
        }
    }
    
    // MARK: - Helper Properties
    private var timeOfDay: TimeOfDay {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        switch hour {
        case 5..<7: return .sunrise
        case 7..<11: return .morning
        case 11..<15: return .noon
        case 15..<18: return .afternoon
        case 18..<20: return .sunset
        default: return .night
        }
    }
    
    private var isNight: Bool {
        timeOfDay == .night
    }
    
    private func generateStars() {
        stars = (0..<30).map { _ in
            Star(
                x: CGFloat.random(in: 0...400),
                y: CGFloat.random(in: 0...300),
                size: CGFloat.random(in: 1...3),
                opacity: Double.random(in: 0.3...1.0),
                delay: Double.random(in: 0...3)
            )
        }
    }
}

// MARK: - Supporting Types
enum TimeOfDay {
    case sunrise, morning, noon, afternoon, sunset, night
}

struct Star: Identifiable {
    let id = UUID()
    let x: CGFloat
    let y: CGFloat
    let size: CGFloat
    let opacity: Double
    let delay: Double
}

// MARK: - Cloud Shape
struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        // Left circle
        path.addEllipse(in: CGRect(x: 0, y: rect.height * 0.4, width: rect.width * 0.3, height: rect.height * 0.6))
        
        // Middle circle (larger)
        path.addEllipse(in: CGRect(x: rect.width * 0.2, y: 0, width: rect.width * 0.5, height: rect.height))
        
        // Right circle
        path.addEllipse(in: CGRect(x: rect.width * 0.6, y: rect.height * 0.3, width: rect.width * 0.4, height: rect.height * 0.7))
        
        return path
    }
}

// MARK: - Floating Animation Modifier
struct FloatingModifier: ViewModifier {
    let duration: Double
    let delay: Double
    
    @State private var isAnimating = false
    
    func body(content: Content) -> some View {
        content
            .offset(y: isAnimating ? -8 : 0)
            .animation(
                .easeInOut(duration: duration)
                .repeatForever(autoreverses: true)
                .delay(delay),
                value: isAnimating
            )
            .onAppear {
                isAnimating = true
            }
    }
}

// MARK: - Preview
#Preview {
    DynamicSkyHabitatView(currentTime: Date()) {
        VStack {
            Spacer()
            Text("Your Content Here")
                .foregroundColor(.white)
            Spacer()
        }
    }
    .frame(height: 400)
    .padding()
}
