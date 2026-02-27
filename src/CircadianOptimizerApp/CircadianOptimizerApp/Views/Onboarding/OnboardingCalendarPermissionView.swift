import SwiftUI
import EventKit

/// Calendar permission screen for onboarding flow
struct OnboardingCalendarPermissionView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @State private var isRequesting = false
    @State private var permissionStep: PermissionStep = .initial

    let onNext: () -> Void
    let onBack: () -> Void

    enum PermissionStep {
        case initial        // Show permission request
        case granted        // Permission granted
        case denied         // Permission denied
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

                if permissionStep == .initial {
                    CalendarBeforeState(
                        isLoading: isRequesting,
                        onEnable: requestPermission,
                        onSkip: skip
                    )
                } else {
                    CalendarAfterState(
                        isGranted: permissionStep == .granted,
                        onNext: onNext
                    )
                }
            }
            .padding()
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
            // Check if permission was already granted
            if permissionManager.calendarState == .granted {
                permissionStep = .granted
            } else if permissionManager.calendarState == .denied {
                permissionStep = .denied
            }
        }
    }

    private func requestPermission() {
        guard !isRequesting else { return }

        isRequesting = true
        AppLogger.info("📅 User initiated calendar permission request during onboarding", category: .permissions)

        Task {
            // Try full access first, fall back to add events only if needed
            var granted = await permissionManager.requestCalendarFullAccessPermission()

            // If full access denied, try add events only
            if !granted {
                granted = await permissionManager.requestCalendarAddEventsOnlyPermission()
            }

            await MainActor.run {
                isRequesting = false

                if granted {
                    permissionManager.calendarEnabled = true
                    permissionStep = .granted
                    AppLogger.info("📅 Calendar permission granted during onboarding", category: .permissions)
                    
                    // Refresh calendar state
                    permissionManager.refreshCalendarState()
                } else {
                    permissionManager.calendarEnabled = false
                    permissionStep = .denied
                    AppLogger.info("📅 Calendar permission denied during onboarding", category: .permissions)
                }
            }
        }
    }

    private func skip() {
        permissionManager.calendarEnabled = false
        onNext()
    }
}

// MARK: - Before State
struct CalendarBeforeState: View {
    let isLoading: Bool
    let onEnable: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Title
            VStack(alignment: .leading, spacing: 8) {
                Text("Smart Calendar Integration")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("Optimize your schedule with AI-powered focus blocks")
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Icon
            ZStack {
                LinearGradient(
                    colors: [Color.purple, Color.blue],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: 128, height: 128)
                .cornerRadius(32)
                .shadow(color: .purple.opacity(0.3), radius: 16, y: 8)

                Image(systemName: "calendar")
                    .font(.system(size: 64))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)

            // Features
            VStack(spacing: 16) {
                Text("What we'll do:")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)

                CalendarFeatureRow(
                    icon: "🎯",
                    title: "Optimal Focus Blocks",
                    description: "Schedule deep work during your peak energy hours"
                )

                CalendarFeatureRow(
                    icon: "⏰",
                    title: "Smart Scheduling",
                    description: "Suggest meeting times that match your rhythm"
                )

                CalendarFeatureRow(
                    icon: "🔔",
                    title: "Energy-Aware Reminders",
                    description: "Get notified when it's time for breaks or important tasks"
                )
            }
            .padding()
            .background(Color.white)
            .cornerRadius(24)
            .shadow(color: .black.opacity(0.1), radius: 16, y: 8)

            // Example preview
            VStack(alignment: .leading, spacing: 12) {
                Text("Example:")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)

                HStack(spacing: 12) {
                    Text("🧠")
                        .font(.title2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Deep Work")
                            .fontWeight(.semibold)
                        Text("9:00 AM - 11:00 AM (Peak Energy)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white)
                .cornerRadius(12)
                .shadow(radius: 2)
            }
            .padding()
            .background(Color.purple.opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.purple.opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(16)

            // Buttons
            VStack(spacing: 12) {
                if isLoading {
                    HStack(spacing: 12) {
                        ProgressView()
                            .tint(.white)
                        Text("Connecting...")
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                    }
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
                } else {
                    Button(action: onEnable) {
                        Text("Enable Calendar Integration")
                            .fontWeight(.semibold)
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
                            .shadow(radius: 8)
                    }
                }

                Button(action: onSkip) {
                    Text("Skip for now")
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 12)
                }
            }
        }
    }
}

// MARK: - After State
struct CalendarAfterState: View {
    let isGranted: Bool
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Success icon
            ZStack {
                Circle()
                    .fill(isGranted ? Color.green : Color.orange)
                    .frame(width: 128, height: 128)
                    .shadow(color: (isGranted ? Color.green : Color.orange).opacity(0.3), radius: 16, y: 8)

                Image(systemName: isGranted ? "checkmark" : "info")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(.white)
            }

            // Title
            VStack(spacing: 8) {
                Text(isGranted ? "Calendar Connected!" : "Calendar Disabled")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text(isGranted ?
                     "Here are your recommended focus blocks" :
                     "You can enable calendar integration later in Settings if you change your mind")
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Focus block cards (only show if granted)
            if isGranted {
                VStack(spacing: 12) {
                    CalendarFocusBlockCard(
                        icon: "🧠",
                        title: "Deep Work",
                        time: "9:00 AM - 11:00 AM",
                        tag: "Peak Energy",
                        color: .purple
                    )

                    CalendarFocusBlockCard(
                        icon: "💡",
                        title: "Creative Tasks",
                        time: "2:00 PM - 4:00 PM",
                        tag: "High Focus",
                        color: .blue
                    )
                }
            }

            // Success message
            HStack(spacing: 8) {
                Text("📅")
                Text(isGranted ?
                     "**Blocks added!** We'll automatically schedule focus time based on your energy patterns." :
                     "**No problem!** You can still use the app without calendar integration.")
                    .font(.subheadline)
                    .foregroundColor((isGranted ? Color.purple : Color.orange).opacity(0.9))
            }
            .padding()
            .background((isGranted ? Color.purple : Color.orange).opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke((isGranted ? Color.purple : Color.orange).opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(16)

            // Continue button
            Button(action: onNext) {
                Text("Continue")
                    .fontWeight(.semibold)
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
                    .shadow(radius: 8)
            }
        }
    }
}

// MARK: - Supporting Views
struct CalendarFeatureRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(icon)
                .font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .fontWeight(.semibold)
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CalendarFocusBlockCard: View {
    let icon: String
    let title: String
    let time: String
    let tag: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Text(icon)
                .font(.system(size: 40))

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)

                Text(time)
                    .foregroundColor(.secondary)

                Text(tag)
                    .font(.caption)
                    .fontWeight(.medium)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(Color.white)
                    .cornerRadius(8)
            }

            Spacer()

            Image(systemName: "checkmark")
                .foregroundColor(.green)
                .font(.title3)
        }
        .padding()
        .background(color.opacity(0.1))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(color, lineWidth: 2)
        )
        .cornerRadius(16)
        .shadow(radius: 8)
    }
}

// MARK: - Preview
struct OnboardingCalendarPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingCalendarPermissionView(
            onNext: {},
            onBack: {}
        )
    }
}
