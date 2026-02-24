import SwiftUI
import AVKit

// MARK: - Video Player Demo View (Phase 0)
struct VideoPlayerDemoView: View {
    let onContinue: () -> Void
    let onSkip: () -> Void

    @State private var isPlaying = false
    @State private var showControls = true

    var body: some View {
        ZStack {
            // Background
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                // Header
                VStack(spacing: 12) {
                    Text("See It In Action")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.primary)

                    Text("Watch a quick 30-second overview")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 32)

                // Video Placeholder (will be replaced with actual video)
                // For now, showing animated feature preview
                ZStack {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(Color.black.opacity(0.05))
                        .frame(height: 400)

                    VStack(spacing: 24) {
                        // Feature Preview Animation
                        FeaturePreviewAnimation()

                        Text("Video player will be added here")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 24)

                Spacer()

                // Action Buttons
                VStack(spacing: 16) {
                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        onContinue()
                    }) {
                        Text("Get Started")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                LinearGradient(
                                    gradient: Gradient(colors: [Color.primaryRed, Color.orange]),
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(14)
                    }

                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onSkip()
                    }) {
                        Text("Skip Preview")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 48)
            }
        }
    }
}

// MARK: - Feature Preview Animation (Placeholder for video)
struct FeaturePreviewAnimation: View {
    @State private var currentFeature = 0
    @State private var isAnimating = false

    let features = [
        ("clock.fill", "Track Your Energy", "Visualize energy throughout the day"),
        ("calendar.badge.clock", "Smart Scheduling", "Auto-schedule at optimal times"),
        ("person.badge.plus", "AI Coach", "Get personalized productivity tips")
    ]

    var body: some View {
        VStack(spacing: 20) {
            // Animated Icon
            ZStack {
                Circle()
                    .fill(Color.primaryRed.opacity(0.1))
                    .frame(width: 100, height: 100)
                    .scaleEffect(isAnimating ? 1.1 : 1.0)

                Image(systemName: features[currentFeature].0)
                    .font(.system(size: 40))
                    .foregroundColor(.primaryRed)
            }

            // Feature Text
            VStack(spacing: 8) {
                Text(features[currentFeature].1)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)

                Text(features[currentFeature].2)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Progress Dots
            HStack(spacing: 8) {
                ForEach(0..<features.count, id: \.self) { index in
                    Circle()
                        .fill(currentFeature == index ? Color.primaryRed : Color.gray.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }
        }
        .onAppear {
            startAnimation()
        }
    }

    private func startAnimation() {
        withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
            isAnimating = true
        }

        // Cycle through features
        Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { _ in
            withAnimation {
                currentFeature = (currentFeature + 1) % features.count
            }
        }
    }
}

// MARK: - Video Player View (for actual video implementation)
struct ActualVideoPlayerView: View {
    let videoURL: URL
    let onComplete: () -> Void

    @State private var player: AVPlayer?

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                player = AVPlayer(url: videoURL)
                player?.play()

                // Observe video completion
                NotificationCenter.default.addObserver(
                    forName: .AVPlayerItemDidPlayToEndTime,
                    object: player?.currentItem,
                    queue: .main
                ) { _ in
                    onComplete()
                }
            }
            .onDisappear {
                player?.pause()
            }
    }
}
