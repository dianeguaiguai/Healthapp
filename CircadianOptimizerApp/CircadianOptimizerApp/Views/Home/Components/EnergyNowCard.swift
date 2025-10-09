import Foundation
import SwiftUI

// MARK: - Learn More View Type
enum LearnMoreViewType: String, CaseIterable {
    case energyClock = "Energy Clock"
    case sleepQuality = "Sleep Quality Impact"
}

// MARK: - Energy Now Card
/// Displays current energy status, TCM phase information, and active focus block countdown
/// Provides navigation to detailed energy clock and sleep analysis views
struct EnergyNowCard: View {
    
    // MARK: - Properties
    
    // Input properties
    let currentTime: Date
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool
    let shouldShowMorningBriefing: Bool
    let onNavigateToSchedule: (() -> Void)?
    
    // State properties
    @State private var showingFullClock = false
    @State private var timeRemaining: TimeInterval = 0
    @State private var modalSelectedHour: Int? = nil
    @State private var showingSleepDetailsSheet = false
    @State private var showExtendOptions = false
    @State private var showingUnifiedLearnMore = false
    @State private var selectedLearnMoreView: LearnMoreViewType = .energyClock

    // Timer for active focus block countdown
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    // MARK: - Computed Properties
    
    private var activeBlock: FocusBlockManager.FocusBlock? {
        focusBlockManager.getActiveBlock()
    }
    
    private var currentHour: Int {
        Calendar.current.component(.hour, from: currentTime)
    }
    
    // MARK: - Body

    var body: some View {
        CardView {
            VStack(spacing: 20) {
                // Header: Energy Status Now
                HStack {
                    Text("Energy Status Now")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    Spacer()
                }
                
                // Top: Current Energy Status (moved to top)
                HStack(spacing: 12) {
                    // Smaller Chinese Character Circle
                    ZStack {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 70, height: 70)

                        Text(getCurrentTCMPhase().character)
                            .font(.system(size: 30))
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(getCurrentEnergyLevel())
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)

                        Text(getCurrentEnergyDescription())
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }

                    Spacer()
                }
                
                // Unified Learn More Banner (moved above active session)
                Button(action: {
                    showingUnifiedLearnMore = true
                    HapticManager.shared.impact(style: .light)
                }) {
                    HStack {
                        Image(systemName: "info.circle.fill")
                            .font(.title3)
                            .foregroundColor(.white)

                        Text("Learn more about your energy clock")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.white)

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(.white)
                    }
                    .padding(.vertical, 12)
                    .padding(.horizontal, 16)
                    .background(getCurrentEnergyColor().opacity(0.8))
                    .cornerRadius(12)
                }
                .buttonStyle(PlainButtonStyle())

                Divider()

                // Active Focus Block (moved below learn more banner)
                if let activeBlock = activeBlock {
                    // Active Focus Block Section with background and subtitle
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
                        VStack(spacing: 12) {
                            HStack {
                                Image(systemName: activeBlock.type.icon)
                                    .font(.title3)
                                    .foregroundColor(.primaryRed)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(activeBlock.title)
                                        .font(.headline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primary)

                                    Text("Started \(activeBlock.startTime, style: .time)")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(formatTimeRemaining(timeRemaining))
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.primaryRed)

                                    Text("Ends \(activeBlock.actualEndTime, style: .time)")
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }

                            // Progress Bar
                            ProgressView(value: 1.0 - (timeRemaining / activeBlock.duration))
                                .progressViewStyle(LinearProgressViewStyle(tint: .primaryRed))
                                .scaleEffect(x: 1, y: 2, anchor: .center)

                            // Action Buttons aligned to progress bar edges
                            HStack {
                                Button("Complete") {
                                    focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                                    HapticManager.shared.impact(style: .medium)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .tint(.green)
                                .frame(maxWidth: .infinity)

                                Spacer()

                                Button("Extend") {
                                    showExtendOptions = true
                                    HapticManager.shared.impact(style: .light)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.large)
                                .foregroundColor(.primaryRed)
                                .frame(maxWidth: .infinity)
                                .confirmationDialog(
                                    "Extend session by:",
                                    isPresented: $showExtendOptions,
                                    titleVisibility: .visible
                                ) {
                                    Button("15 minutes") {
                                        focusBlockManager.extendFocusBlock(withId: activeBlock.id, additionalMinutes: 15)
                                        HapticManager.shared.notification(type: .success)
                                    }

                                    Button("30 minutes") {
                                        focusBlockManager.extendFocusBlock(withId: activeBlock.id, additionalMinutes: 30)
                                        HapticManager.shared.notification(type: .success)
                                    }

                                    Button("60 minutes") {
                                        focusBlockManager.extendFocusBlock(withId: activeBlock.id, additionalMinutes: 60)
                                        HapticManager.shared.notification(type: .success)
                                    }

                                    Button("Cancel", role: .cancel) {}
                                }
                            }
                        }
                        .padding(16)
                        .background(Color(.systemGray6))
                        .cornerRadius(12)
                    }
                } else {
                    // No Active Session
                    VStack(spacing: 8) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.title2)
                            .foregroundColor(.secondary)

                        Text("No active session")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.secondary)

                        Text("Create a focus block to get started")
                            .font(.caption)
                            .foregroundColor(.secondary.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(Color(.systemGray6).opacity(0.5))
                    .cornerRadius(12)
                }
            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            if let activeBlock = activeBlock {
                timeRemaining = max(0, activeBlock.actualEndTime.timeIntervalSince(Date()))
            }
        }
        .sheet(isPresented: $showingUnifiedLearnMore) {
            UnifiedLearnMoreView(
                selectedView: $selectedLearnMoreView,
                currentTime: currentTime,
                locationManager: locationManager,
                focusBlockManager: focusBlockManager,
                healthKitManager: healthKitManager,
                energyDisplayMode: energyDisplayMode
            )
        }
    }

    // MARK: - Helper Functions

    /// Gets the TCM phase for the current time
    private func getCurrentTCMPhase() -> EnergyHelpers.TCMPhase {
        return EnergyHelpers.getTCMPhase(for: currentHour)
    }

    /// Returns the energy color based on current time and display mode
    private func getCurrentEnergyColor() -> Color {
        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: currentHour)
            return EnergyColorSystem.getEnergyColor(score: energyScore)
        } else {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour)
            return EnergyColorSystem.getEnergyColor(level: energyLevel)
        }
    }

    /// Returns the energy level description for the current time
    private func getCurrentEnergyLevel() -> String {
        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: currentHour)
            return EnergyHelpers.convertEnergyScoreToLevel(energyScore)
        } else {
            return SmartRecommendationEngine.getTCMEnergyLevel(for: currentHour)
        }
    }

    /// Returns a user-friendly description of the current energy level
    private func getCurrentEnergyDescription() -> String {
        if energyDisplayMode {
            let energyScore = focusBlockManager.getUserEnergyScore(for: currentHour)
            let level = EnergyHelpers.convertEnergyScoreToLevel(energyScore)
            return EnergyHelpers.getEnergyLevelDescription(for: level)
        } else {
            // TCM mode - use traditional TCM phase description
            return getCurrentTCMPhase().description
        }
    }
    
    /// Formats time remaining to show minutes and seconds clearly
    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let totalSeconds = Int(timeInterval)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        
        if minutes > 0 {
            return String(format: "%dm %02ds left", minutes, seconds)
        } else {
            return String(format: "%02ds left", seconds)
        }
    }
}

// MARK: - Unified Learn More View
struct UnifiedLearnMoreView: View {
    @Binding var selectedView: LearnMoreViewType
    let currentTime: Date
    let locationManager: LocationManager
    let focusBlockManager: FocusBlockManager
    let healthKitManager: HealthKitManager
    let energyDisplayMode: Bool
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Toggle Segmented Control
                Picker("View Type", selection: $selectedView) {
                    ForEach(LearnMoreViewType.allCases, id: \.self) { viewType in
                        Text(viewType.rawValue).tag(viewType)
                    }
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding()
                
                // Content based on selection
                Group {
                    switch selectedView {
                    case .energyClock:
                        TCMEnergyClock(
                            currentTime: currentTime,
                            locationManager: locationManager,
                            focusBlockManager: focusBlockManager,
                            energyDisplayMode: energyDisplayMode,
                            autoSelectCurrentHour: true
                        )
                    case .sleepQuality:
                        SleepView(healthKitManager: healthKitManager)
                    }
                }
            }
            .navigationTitle("Learn More")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundColor(.primaryRed)
                }
            }
        }
    }
}