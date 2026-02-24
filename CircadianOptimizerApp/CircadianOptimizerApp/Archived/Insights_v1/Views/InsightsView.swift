import SwiftUI

// MARK: - Insights View
/// Insights view with analysis engines (goal-related UI removed)
/// Provides energy pattern analysis, problem detection, and protocol optimization
struct InsightsView: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    let energyDisplayMode: Bool
    @ObservedObject var workoutSyncService: WorkoutSyncService
    @ObservedObject var recoveryTrackingService: RecoveryTrackingService
    @ObservedObject var coachActionHandler: CoachActionHandler
    let onShowRecoverySession: () -> Void

    @State private var selectedPeriod: WeekPeriod = .thisWeek
    @State private var showingTestProfileAlert = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("Insights")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    HStack {
                        Text("Find your optimal energy protocol")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .onLongPressGesture(minimumDuration: 2.0) {
                                showingTestProfileAlert = true
                            }

                        Spacer()

                        // Debug button for easier access
                        Button("Load Demo Data") {
                            showingTestProfileAlert = true
                        }
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.blue.opacity(0.2))
                        .foregroundColor(.blue)
                        .cornerRadius(8)
                    }
                    
                    // Week Period Selector
                    Picker("Week", selection: $selectedPeriod) {
                        ForEach(WeekPeriod.allCases, id: \.self) { period in
                            Text(period.rawValue).tag(period)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 24)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 16)

                // Show empty state if user has < 5 blocks
                if focusBlockManager.focusBlocks.count < 5 {
                    RichEmptyStateView(
                        icon: "brain.head.profile",
                        title: "Building your energy profile...",
                        subtitle: "Complete a few more focus blocks to unlock personalized insights",
                        progress: (current: focusBlockManager.focusBlocks.count, total: 5),
                        quickTips: [
                            "Tip: Provide energy feedback after each block for better predictions",
                            "Tip: Add context tags to understand what affects your energy"
                        ]
                    )
                    .padding(.horizontal, 24)
                } else {
                    // General Insights View (without goal-specific filtering)
                    GeneralInsightsView(period: selectedPeriod)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                }
            }
            .padding(.bottom, 100) // Account for tab bar
        }
        .alert("Load Test Analytics Profile?", isPresented: $showingTestProfileAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Load Profile") {
                loadTestProfile()
            }
        } message: {
            Text("This will load 7 days of realistic focus block data to demonstrate the analytics capabilities. Current data will be replaced.")
        }
    }

    // MARK: - Test Profile Loading

    private func loadTestProfile() {
        // Clear existing data
        focusBlockManager.focusBlocks.removeAll()

        // Generate and load test data
        let testBlocks = TestUserProfileGenerator.generateIntensiveUserProfile()
        focusBlockManager.focusBlocks.append(contentsOf: testBlocks)

        // Save to persistence
        focusBlockManager.triggerSave()

        print("✅ Loaded test user profile: \(testBlocks.count) blocks")
        print(TestUserProfileGenerator.getProfileSummary())
    }
}

// MARK: - General Insights View (without goals)
struct GeneralInsightsView: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    let period: WeekPeriod
    
    var body: some View {
        VStack(spacing: 24) {
            // Protocol Optimization (includes problem detection and optimizations)
            ProtocolOptimizationCard()
                .padding(.horizontal, 24)
            
            // AI Pattern Analysis
            AIInsightsCard()
                .padding(.horizontal, 24)
        }
    }
}

// WeekPeriod enum is defined in Utils/WeekPeriodHelper.swift

