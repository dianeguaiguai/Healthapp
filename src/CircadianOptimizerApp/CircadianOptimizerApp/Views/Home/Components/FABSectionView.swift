import SwiftUI

// MARK: - FAB Section View
/// Container for all FAB timeline cards with header
struct FABSectionView: View {
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    
    @State private var healthData: HealthData = .empty
    @State private var currentTime: Date = Date()
    
    let onFABClick: (ActionType) -> Void
    var onMealLogTapped: (() -> Void)? = nil
    var onFocusLogTapped: (() -> Void)? = nil
    var onRecoveryLogTapped: (() -> Void)? = nil
    var onExerciseViewTapped: (() -> Void)? = nil
    var onSleepViewTapped: (() -> Void)? = nil
    var onLightViewTapped: (() -> Void)? = nil
    
    // Optional recovery tracking service (passed from parent if available)
    var recoveryTrackingService: RecoveryTrackingService? = nil
    // Optional focus block manager (for exercise FocusBlocks)
    var focusBlockManager: FocusBlockManager? = nil
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Daily Health Actions")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Text("Current time: \(formattedTime)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
            .padding(.bottom, 24)
            
            // FAB Items
            VStack(spacing: 12) {
                FABTimelineCard(
                    type: .focus,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick,
                    onFocusLogTapped: onFocusLogTapped,
                    focusBlockManager: focusBlockManager
                )
                
                FABTimelineCard(
                    type: .water,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABTimelineCard(
                    type: .meals,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick,
                    onMealLogTapped: onMealLogTapped
                )
                
                FABTimelineCard(
                    type: .coffee,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick
                )
                
                FABTimelineCard(
                    type: .recovery,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick,
                    onRecoveryLogTapped: onRecoveryLogTapped,
                    focusBlockManager: focusBlockManager
                )
                
                FABTimelineCard(
                    type: .sleep,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick,
                    onSleepViewTapped: onSleepViewTapped
                )
                
                FABTimelineCard(
                    type: .exercise,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick,
                    onExerciseViewTapped: onExerciseViewTapped,
                    focusBlockManager: focusBlockManager
                )
                
                FABTimelineCard(
                    type: .light,
                    healthData: healthData,
                    currentTime: currentTime,
                    onAction: onFABClick,
                    onLightViewTapped: onLightViewTapped
                )
            }
        }
        .onAppear {
            updateHealthData()
            currentTime = Date()
        }
        .onReceive(timeUpdateService.minutePublisher) { time in
            currentTime = time
            // Update health data every minute to reflect new entries
            updateHealthData()
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RecoverySessionStarted"))) { _ in
            // ✅ FIX: Refresh health data when recovery session starts
            updateHealthData()
        }
    }
    
    private var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: currentTime)
    }
    
    private func updateHealthData() {
        healthData = HealthDataAdapter.shared.generateTodayHealthData(
            recoveryTrackingService: recoveryTrackingService,
            focusBlockManager: focusBlockManager
        )
    }
}

