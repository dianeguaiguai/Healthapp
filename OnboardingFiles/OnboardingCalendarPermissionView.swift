import SwiftUI
import EventKit

/// Calendar permission types
enum CalendarPermissionType {
    case none
    case fullAccess
    case addEventsOnly
}

/// Calendar permission screen for onboarding flow
struct OnboardingCalendarPermissionView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @State private var isRequesting = false
    @State private var hasResponded = false
    @State private var permissionType: CalendarPermissionType = .none
    let onNext: () -> Void
    let onBack: () -> Void
    
    private var calendarStatusDescription: String {
        if permissionManager.calendarState == .granted {
            let status = EKEventStore.authorizationStatus(for: .event)
            if status == .writeOnly {
                return "Add Events Only enabled"
            } else if status == .fullAccess {
                return "Full Access enabled"
            } else {
                return "Calendar access enabled"
            }
        } else {
            return "Calendar access disabled"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    Spacer()
                        .frame(height: 40)
                    // Header
                    VStack(alignment: .leading, spacing: 24) {
                        // Icon
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.green.opacity(0.2), Color.green.opacity(0.1)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 120, height: 120)

                            Image(systemName: "calendar")
                                .font(.system(size: 50))
                                .foregroundColor(.green)
                        }
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Calendar Integration")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundColor(.primary)

                            Text("Sync your focus blocks with your schedule")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                    }

                    // ✅ UPDATED: Explanation for Calendar permission
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 12) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.orange)
                                .font(.title3)
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Why this is critical")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text("Calendar access is essential for scheduling your focus blocks at optimal energy times. We use your calendar to avoid conflicts and suggest the best times for your most important work based on your energy patterns.")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding()
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(12)
                        
                        Text("Automatically add your focus blocks to your calendar and avoid scheduling conflicts. This helps you stay committed to your optimal energy schedule.")
                            .font(.body)
                            .foregroundColor(.secondary)
                    }

                    // Benefits list
                    VStack(spacing: 16) {
                        OnboardingCalendarBenefitRow(
                            icon: "calendar.badge.plus",
                            title: "Auto-Schedule Focus Blocks",
                            description: "Your optimal focus times appear in your calendar"
                        )

                        OnboardingCalendarBenefitRow(
                            icon: "exclamationmark.triangle.fill",
                            title: "Conflict Detection",
                            description: "Avoid double-booking your most productive hours"
                        )

                        OnboardingCalendarBenefitRow(
                            icon: "arrow.clockwise",
                            title: "Smart Rescheduling",
                            description: "Suggestions when your schedule changes"
                        )

                        OnboardingCalendarBenefitRow(
                            icon: "person.2.fill",
                            title: "Team Coordination",
                            description: "Others can see when you're in focus mode"
                        )
                    }

                    // Action buttons
                    VStack(spacing: 12) {
                        if hasResponded {
                            // Completion state - show success indicator
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(.green)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Calendar Integration Configured")
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                    
                                    Text(calendarStatusDescription)
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                            }
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color.green.opacity(0.1))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.green.opacity(0.3), lineWidth: 1)
                            )
                        } else {
                            // Full Access button
                            Button(action: {
                                requestFullAccess()
                            }) {
                                HStack {
                                    if isRequesting && permissionType == .fullAccess {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(0.8)
                                        Text("Requesting...")
                                    } else {
                                        Text("Full Access")
                                        Image(systemName: "calendar.badge.checkmark")
                                    }
                                }
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        colors: [.green, .green.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                            }
                            .disabled(isRequesting)

                            // Add Events Only button
                            Button(action: {
                                requestAddEventsOnly()
                            }) {
                                HStack {
                                    if isRequesting && permissionType == .addEventsOnly {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(0.8)
                                        Text("Requesting...")
                                    } else {
                                        Text("Add Events Only")
                                        Image(systemName: "calendar.badge.plus")
                                    }
                                }
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        colors: [.blue, .blue.opacity(0.8)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                            }
                            .disabled(isRequesting)

                            // Do Not Allow button
                            Button(action: {
                                denyPermission()
                            }) {
                                HStack {
                                    if isRequesting && permissionType == .none {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .secondary))
                                            .scaleEffect(0.8)
                                        Text("Requesting...")
                                    } else {
                                        Text("Do Not Allow")
                                        Image(systemName: "xmark.circle")
                                    }
                                }
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(16)
                            }
                            .disabled(isRequesting)

                            // Privacy note
                            Text("We only create events. Your existing calendar data stays private.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 24)
            }

            // Back and Continue Buttons - Fixed layout with proper safe area handling
            VStack(spacing: 0) {
                // Divider
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                
                HStack(spacing: 16) {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        HStack {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .font(.headline)
                        .foregroundColor(hasResponded ? .secondary : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(hasResponded ? Color.gray.opacity(0.1) : Color.gray.opacity(0.3), lineWidth: 1)
                        )
                    }
                    .disabled(hasResponded)
                    .opacity(hasResponded ? 0.5 : 1.0)

                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        HStack(spacing: 8) {
                            if hasResponded {
                                Image(systemName: "checkmark.circle.fill")
                            }
                            Text("Continue")
                            Image(systemName: "arrow.right.circle.fill")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(hasResponded ? Color.green : Color.gray)
                        )
                    }
                    .disabled(!hasResponded)
                    .scaleEffect(hasResponded ? 1.02 : 1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hasResponded)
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

    private func requestFullAccess() {
        isRequesting = true
        permissionType = .fullAccess

        Task {
            let granted = await permissionManager.requestCalendarFullAccessPermission()

            await MainActor.run {
                isRequesting = false
                hasResponded = true
                permissionType = .none
                // If permission was granted, enable the feature
                if granted {
                    permissionManager.calendarEnabled = true
                    AppLogger.info("📅 Calendar full access granted during onboarding - enabled feature", category: .permissions)
                } else {
                    // If permission was denied, explicitly set as disabled
                    permissionManager.calendarEnabled = false
                    AppLogger.info("📅 Calendar full access denied during onboarding - disabled feature", category: .permissions)
                }

                // Immediate refresh to catch state change quickly
                permissionManager.refreshCalendarState()

                // Additional delayed refresh to ensure iOS has updated
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    AppLogger.info("📅 Force refreshing calendar state after onboarding permission request", category: .permissions)
                    permissionManager.refreshCalendarState()
                }

                // Also refresh all permission states to ensure sync
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    AppLogger.info("📅 Refreshing all permission states after calendar permission grant", category: .permissions)
                    permissionManager.refreshAllPermissionStates()
                }
            }
        }
    }
    
    private func requestAddEventsOnly() {
        isRequesting = true
        permissionType = .addEventsOnly

        Task {
            let granted = await permissionManager.requestCalendarAddEventsOnlyPermission()

            await MainActor.run {
                isRequesting = false
                hasResponded = true
                permissionType = .none
                // If permission was granted, enable the feature
                if granted {
                    permissionManager.calendarEnabled = true
                    AppLogger.info("📅 Calendar add events only granted during onboarding - enabled feature", category: .permissions)
                } else {
                    // If permission was denied, explicitly set as disabled
                    permissionManager.calendarEnabled = false
                    AppLogger.info("📅 Calendar add events only denied during onboarding - disabled feature", category: .permissions)
                }

                // Immediate refresh to catch state change quickly
                permissionManager.refreshCalendarState()

                // Additional delayed refresh to ensure iOS has updated
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    AppLogger.info("📅 Force refreshing calendar state after onboarding permission request", category: .permissions)
                    permissionManager.refreshCalendarState()
                }

                // Also refresh all permission states to ensure sync
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    AppLogger.info("📅 Refreshing all permission states after calendar permission grant", category: .permissions)
                    permissionManager.refreshAllPermissionStates()
                }
            }
        }
    }
    
    private func denyPermission() {
        // User clicked "Do Not Allow" - we need to trigger iOS permission dialog
        // so they can properly deny it and iOS Settings will show "Never"
        AppLogger.info("📅 User clicked 'Do Not Allow' - requesting permission so user can deny it in iOS dialog", category: .permissions)

        isRequesting = true
        permissionType = .none

        Task {
            // Request permission so iOS will show the dialog and user can deny it
            // This ensures iOS Settings will properly show "Never" instead of "Not configured"
            let granted = await permissionManager.requestCalendarPermission()

            await MainActor.run {
                isRequesting = false
                hasResponded = true
                permissionType = .none

                // Since user clicked "Do Not Allow", permission should be denied
                permissionManager.calendarEnabled = false

                // Mark as explicitly denied to persist this choice across app launches
                permissionManager.setCalendarExplicitlyDenied(true)

                // Also mark that user denied permission for status display
                permissionManager.setCalendarUserDenied()

                AppLogger.info("📅 Calendar permission dialog shown - result: \(granted). User intended to deny.", category: .permissions)
            }
        }
    }
}

// MARK: - Onboarding Calendar Benefit Row

struct OnboardingCalendarBenefitRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.green)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()
        }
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