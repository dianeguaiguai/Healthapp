import Foundation
import SwiftUI

// MARK: - Active Focus Block Card
/// Displays active focus block with timer, controls, and project/task info
/// Extracted from EnergyNowCard for use in ScheduleView
struct ActiveFocusBlockCard: View {
    let activeBlock: FocusBlock
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @State private var timeRemaining: TimeInterval = 0
    @State private var showExtendOptions = false
    @StateObject private var timeUpdateService = TimeUpdateService.shared
    @State private var isCountdownActive = false
    @State private var lastDisplayedSeconds: Int = -1
    
    var body: some View {
        VStack(spacing: 16) {
            // Subtitle for Active Focus Block
            HStack {
                Text("Active Session")
                    .font(.headline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                Spacer()
            }
            
            // Active Focus Block Content
            VStack(spacing: 16) {
                // Activity Title as Card Header
                HStack(spacing: 8) {
                    Image(systemName: activeBlock.type.icon)
                        .font(.title3)
                        .foregroundColor(.primaryRed)
                    
                    Text(activeBlock.title)
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    // Start Time Info
                    Text("Started \(activeBlock.startTime, style: .time)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                // Project/Task Display
                if activeBlock.projectName != nil || activeBlock.taskName != nil {
                    VStack(spacing: 8) {
                        // Project Badge
                        if let projectName = activeBlock.projectName {
                            HStack(spacing: 8) {
                                Image(systemName: "folder.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.blue)
                                
                                Text(projectName)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.blue)
                                    .lineLimit(1)
                                
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.blue.opacity(0.12))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.blue.opacity(0.3), lineWidth: 1)
                                    )
                            )
                        }
                        
                        // Task Badge
                        if let taskName = activeBlock.taskName {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(.green)
                                
                                Text(taskName)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.green)
                                    .lineLimit(2)
                                
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(Color.green.opacity(0.12))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(Color.green.opacity(0.3), lineWidth: 1)
                                    )
                            )
                        }
                    }
                    .padding(.top, 8)
                }
                
                // Main Content Row with Circular Progress Counter
                HStack {
                    Spacer()
                    
                    // Circular Progress Counter centered
                    circularProgressCounter
                    
                    Spacer()
                }
                
                // Action Buttons - Complete and Extend
                HStack(spacing: 12) {
                    Button("Complete") {
                        focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                        HapticManager.shared.impact(style: .medium)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(.green)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .font(.system(size: 14, weight: .semibold))
                    
                    Button("Extend") {
                        showExtendOptions = true
                        HapticManager.shared.impact(style: .light)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .foregroundColor(.primaryRed)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .font(.system(size: 14, weight: .semibold))
                    .confirmationDialog(
                        "Extend session by:",
                        isPresented: $showExtendOptions,
                        titleVisibility: .visible
                    ) {
                        Button("15 minutes") {
                            extendBlock(by: 15)
                        }
                        
                        Button("30 minutes") {
                            extendBlock(by: 30)
                        }
                        
                        Button("60 minutes") {
                            extendBlock(by: 60)
                        }
                        
                        Button("Cancel", role: .cancel) {}
                    }
                }
            }
            .padding(16)
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
        .onAppear {
            updateTimerForActiveBlock()
        }
        .onDisappear {
            stopCountdownTimer()
        }
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            updateTimerForActiveBlock()
        }
        .onReceive(timeUpdateService.secondPublisher) { _ in
            if isCountdownActive {
                updateCountdown()
            }
        }
    }
    
    // MARK: - Timer Management
    
    private func updateTimerForActiveBlock() {
        let newTimeRemaining = max(0, activeBlock.actualEndTime.timeIntervalSince(Date()))
        timeRemaining = newTimeRemaining
        lastDisplayedSeconds = Int(newTimeRemaining)
        
        if timeRemaining > 0 && !isCountdownActive {
            startCountdownTimer()
        } else if timeRemaining <= 0 {
            stopCountdownTimer()
            timeRemaining = 0
            lastDisplayedSeconds = -1
        }
    }
    
    private func startCountdownTimer() {
        guard !isCountdownActive else { return }
        isCountdownActive = true
        timeUpdateService.subscribeToSeconds()
    }
    
    private func stopCountdownTimer() {
        guard isCountdownActive else { return }
        isCountdownActive = false
        timeUpdateService.unsubscribeFromSeconds()
    }
    
    private func updateCountdown() {
        guard isCountdownActive else { return }
        
        let newTimeRemaining = max(0, activeBlock.actualEndTime.timeIntervalSince(Date()))
        let newDisplayedSeconds = Int(newTimeRemaining)
        
        if newDisplayedSeconds != lastDisplayedSeconds {
            timeRemaining = newTimeRemaining
            lastDisplayedSeconds = newDisplayedSeconds
        }
        
        if newTimeRemaining <= 0 {
            stopCountdownTimer()
            timeRemaining = 0
            lastDisplayedSeconds = -1
            
            // Auto-stop workout and recovery blocks when timer expires
            if activeBlock.type == .exercise || activeBlock.type == .recovery {
                focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                AppLogger.info("Auto-stopped expired \(activeBlock.type.rawValue) block: \(activeBlock.title)", category: .focusBlock)
                HapticManager.shared.notification(type: .success)
            }
        }
    }
    
    // MARK: - Extend Block Handler
    
    private func extendBlock(by minutes: Int) {
        focusBlockManager.extendFocusBlock(withId: activeBlock.id, additionalMinutes: minutes)
        HapticManager.shared.notification(type: .success)
        
        DispatchQueue.main.async {
            self.updateTimerForActiveBlock()
        }
    }
    
    // MARK: - Circular Progress Counter
    
    private var circularProgressCounter: some View {
        let currentTimeRemaining = max(0, activeBlock.actualEndTime.timeIntervalSince(Date()))
        let progress = min(max(1.0 - (currentTimeRemaining / activeBlock.duration), 0.0), 1.0)
        
        return ZStack {
            // Background circle
            Circle()
                .stroke(
                    Color.primaryRed.opacity(0.2),
                    lineWidth: 8
                )
            
            // Progress circle
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    Color.primaryRed,
                    style: StrokeStyle(
                        lineWidth: 8,
                        lineCap: .round
                    )
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1.0), value: Int(progress * 100))
            
            // Center content
            VStack(spacing: 3) {
                Text(formatTimeRemainingForCounter(currentTimeRemaining))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(.primaryRed)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                
                Text("Ends \(activeBlock.actualEndTime, style: .time)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .padding(4)
        }
        .frame(width: 100, height: 100)
    }
    
    // MARK: - Helper Functions
    
    private func formatTimeRemainingForCounter(_ timeInterval: TimeInterval) -> String {
        let totalSeconds = Int(timeInterval)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        
        if minutes > 0 {
            return String(format: "%d:%02d", minutes, seconds)
        } else {
            return String(format: "0:%02d", seconds)
        }
    }
}

