import SwiftUI

// MARK: - Particle Effect View
struct ParticleEffectView: View {
    let color: Color
    let triggerID: UUID // Change this to trigger new particles
    
    @State private var particles: [Particle] = []
    
    var body: some View {
        ZStack {
            ForEach(particles) { particle in
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                color.opacity(0.9),
                                color.opacity(0.5)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: particle.size / 2
                        )
                    )
                    .frame(width: particle.size, height: particle.size)
                    .position(particle.position)
                    .opacity(particle.opacity)
                    .shadow(color: color.opacity(0.6), radius: 6)
                    .scaleEffect(particle.scale)
                    .rotationEffect(.degrees(particle.rotation))
            }
        }
        .onChange(of: triggerID) { _, _ in
            createParticles()
        }
    }
    
    private func createParticles() {
        // Create 8-12 particles with varied properties
        let particleCount = Int.random(in: 8...12)
        let startX = UIScreen.main.bounds.width / 2
        let startY = UIScreen.main.bounds.height - 100
        let targetY = startY - 300 // Default upward movement
        
        let newParticles = (0..<particleCount).map { index -> Particle in
            let randomOffset = CGFloat.random(in: -20...20)
            let randomDelay = Double(index) * 0.1
            let randomSize = CGFloat.random(in: 8...14)
            
            return Particle(
                position: CGPoint(
                    x: startX + randomOffset,
                    y: startY
                ),
                opacity: 1.0,
                size: randomSize,
                scale: 1.0,
                rotation: 0,
                delay: randomDelay
            )
        }
        
        particles.append(contentsOf: newParticles)
        
        // Animate particles with upward trajectory
        newParticles.forEach { particle in
            animateParticle(particle, targetY: targetY)
        }
        
        // Remove particles after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            particles.removeAll { newParticles.contains($0) }
        }
    }
    
    private func animateParticle(_ particle: Particle, targetY: CGFloat) {
        guard let index = particles.firstIndex(of: particle) else { return }
        
        // Create a curved path upward with some horizontal drift
        let horizontalDrift = CGFloat.random(in: -30...30)
        let finalX = particle.position.x + horizontalDrift
        
        // Staggered animation with delay
        DispatchQueue.main.asyncAfter(deadline: .now() + particle.delay) {
            withAnimation(.easeOut(duration: 1.5)) {
                particles[index].position = CGPoint(x: finalX, y: targetY)
                particles[index].opacity = 0
                particles[index].scale = 0.3
                particles[index].rotation = Double.random(in: -180...180)
            }
        }
    }
}

// MARK: - Particle Model
struct Particle: Identifiable, Equatable {
    let id = UUID()
    var position: CGPoint
    var opacity: Double
    var size: CGFloat
    var scale: CGFloat
    var rotation: Double
    var delay: Double
    
    static func == (lhs: Particle, rhs: Particle) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.gray.opacity(0.1)
            .ignoresSafeArea()
        
        ParticleEffectView(
            color: .blue,
            triggerID: UUID()
        )
    }
}
