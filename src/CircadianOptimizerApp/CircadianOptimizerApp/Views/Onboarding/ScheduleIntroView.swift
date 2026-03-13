import SwiftUI

struct ScheduleIntroView: View {
    let onNext: () -> Void
    let onBack: () -> Void

    @State private var animateIn = false

    private let bullets: [(icon: String, text: String)] = [
        ("brain.head.profile", "Deep work → your sharpest hours"),
        ("person.2.wave.2", "Meetings → your social energy peaks"),
        ("heart.fill", "Recovery → when your body needs it most")
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.blue.opacity(0.07), Color.purple.opacity(0.07), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Back button
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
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
                .padding(.horizontal, 20)
                .padding(.top, 8)

                Spacer()

                // Emoji
                Text("🗓️")
                    .font(.system(size: 72))
                    .scaleEffect(animateIn ? 1 : 0.5)
                    .opacity(animateIn ? 1 : 0)
                    .animation(.spring(response: 0.5, dampingFraction: 0.65).delay(0.05), value: animateIn)

                Spacer().frame(height: 28)

                // Headline
                Text("Now let's build your schedule")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 16)
                    .animation(.easeOut(duration: 0.4).delay(0.15), value: animateIn)

                Spacer().frame(height: 14)

                // Body copy
                Text("This is where everything comes together. Connect your calendar and turn on notifications — and we'll make sure your most important work lands at your peak energy windows.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .opacity(animateIn ? 1 : 0)
                    .offset(y: animateIn ? 0 : 12)
                    .animation(.easeOut(duration: 0.4).delay(0.22), value: animateIn)

                Spacer().frame(height: 32)

                // Benefits card
                VStack(alignment: .leading, spacing: 16) {
                    Text("What we'll optimise:")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)

                    ForEach(Array(bullets.enumerated()), id: \.offset) { index, bullet in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: bullet.icon)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.purple)
                                .frame(width: 22)
                                .padding(.top, 1)
                            Text(bullet.text)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .opacity(animateIn ? 1 : 0)
                        .offset(x: animateIn ? 0 : 16)
                        .animation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.3 + Double(index) * 0.07), value: animateIn)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.75))
                .cornerRadius(20)
                .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
                .padding(.horizontal, 24)
                .opacity(animateIn ? 1 : 0)
                .animation(.easeOut(duration: 0.35).delay(0.28), value: animateIn)

                Spacer()

                // CTA button
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    onNext()
                }) {
                    HStack(spacing: 6) {
                        Text("Let's build it")
                            .fontWeight(.semibold)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        LinearGradient(
                            colors: [Color.purple, Color.blue],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(16)
                    .shadow(color: .purple.opacity(0.3), radius: 8, y: 4)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
                .opacity(animateIn ? 1 : 0)
                .animation(.easeOut(duration: 0.35).delay(0.5), value: animateIn)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                animateIn = true
            }
        }
    }
}

struct ScheduleIntroView_Previews: PreviewProvider {
    static var previews: some View {
        ScheduleIntroView(onNext: {}, onBack: {})
    }
}
