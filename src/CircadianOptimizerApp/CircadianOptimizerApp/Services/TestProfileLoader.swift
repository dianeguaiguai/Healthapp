import Foundation
import SwiftUI

// MARK: - Test Profile Loader
/// Simple service to load and test the analytics with generated user profile
class TestProfileLoader: ObservableObject {

    @Published var isLoaded = false
    @Published var analyticsResults: AnalyticsResults?

    private var focusBlockManager: FocusBlockManager?
    private var energyDataManager: EnergyDataManager?
    private var analyticsEngine: RealTimeAnalyticsEngine?

    func setup(
        focusBlockManager: FocusBlockManager,
        energyDataManager: EnergyDataManager
    ) {
        self.focusBlockManager = focusBlockManager
        self.energyDataManager = energyDataManager
        self.analyticsEngine = RealTimeAnalyticsEngine()
        self.analyticsEngine?.setDependencies(
            focusBlockManager: focusBlockManager,
            energyDataManager: energyDataManager,
            healthKitManager: HealthKitManager.shared
        )
    }

    /// Loads the test profile and generates analytics
    func loadTestProfileAndAnalyze() {
        guard let focusBlockManager = focusBlockManager,
              let analyticsEngine = analyticsEngine else {
            print("❌ TestProfileLoader not properly setup")
            return
        }

        // Generate and load test data
        let testBlocks = TestUserProfileGenerator.generateIntensiveUserProfile()

        // Clear existing data and load test profile
        focusBlockManager.focusBlocks.removeAll()
        focusBlockManager.focusBlocks.append(contentsOf: testBlocks)

        // Save to persistence
        focusBlockManager.triggerSave()

        // Generate analytics
        analyticsEngine.performAnalysis()

        // Collect results
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.analyticsResults = AnalyticsResults(
                energyPatterns: analyticsEngine.energyPatterns,
                timingPatterns: analyticsEngine.timingPatterns,
                contextPatterns: analyticsEngine.contextPatterns,
                chronotypeAnalysis: analyticsEngine.chronotypeAnalysis,
                totalBlocks: testBlocks.count,
                daysAnalyzed: 7
            )
            self.isLoaded = true

            print("✅ Loaded test profile: \(testBlocks.count) blocks")
            print(TestUserProfileGenerator.getProfileSummary())
            self.printAnalyticsResults()
        }
    }

    /// Prints detailed analytics results to console
    private func printAnalyticsResults() {
        guard let results = analyticsResults else { return }

        print("\n📊 ANALYTICS RESULTS:")
        print("=" * 50)

        // Energy Patterns
        if let energy = results.energyPatterns {
            print("\n🔋 ENERGY PATTERNS:")
            print("Peak Hours: \(energy.peakHours)")
            print("Insight: \(energy.insight)")
            print("Recommendation: \(energy.recommendation)")
        }

        // Timing Patterns
        if let timing = results.timingPatterns {
            print("\n⏰ TIMING PATTERNS:")
            print("Most Productive: \(timing.mostProductiveHours)")
            print("Insight: \(timing.insight)")
            print("Recommendation: \(timing.recommendation)")
        }

        // Context Patterns
        if let context = results.contextPatterns {
            print("\n📋 CONTEXT PATTERNS:")
            print("Most Effective: \(context.mostEffectiveType?.rawValue ?? "N/A")")
            print("Optimal Duration: \(context.optimalDuration)")
            print("Insight: \(context.insight)")
            print("Recommendation: \(context.recommendation)")
        }

        // Chronotype Analysis
        if let chronotype = results.chronotypeAnalysis {
            print("\n🧬 CHRONOTYPE ANALYSIS:")
            print("Type: \(chronotype.chronotype.displayName)")
            print("Confidence: \(String(format: "%.0f", chronotype.confidence * 100))%")
            print("Insight: \(chronotype.insight)")
            print("Recommendation: \(chronotype.recommendation)")
        }

        print("\n" + "=" * 50)
    }
}

// MARK: - Analytics Results Container

struct AnalyticsResults {
    let energyPatterns: EnergyPatternAnalysis?
    let timingPatterns: TimingPatternAnalysis?
    let contextPatterns: ContextPatternAnalysis?
    let chronotypeAnalysis: ChronotypeAnalysis?
    let totalBlocks: Int
    let daysAnalyzed: Int

    var summary: String {
        return """
        📈 Analytics Generated:
        • \(totalBlocks) focus blocks over \(daysAnalyzed) days
        • Energy patterns: \(energyPatterns != nil ? "✅" : "❌")
        • Timing patterns: \(timingPatterns != nil ? "✅" : "❌")
        • Context patterns: \(contextPatterns != nil ? "✅" : "❌")
        • Chronotype analysis: \(chronotypeAnalysis != nil ? "✅" : "❌")
        """
    }
}

// MARK: - String Extension for Separator
// Note: String * operator extension moved to PerformanceValidationTests.swift to avoid duplication

// MARK: - SwiftUI Test Interface

struct TestProfileView: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    @StateObject private var testLoader = TestProfileLoader()

    var body: some View {
        VStack(spacing: 20) {
            Text("Test Analytics Engine")
                .font(.title)
                .fontWeight(.bold)

            Text("Load an intensive 7-day user profile to see the analytics in action")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            if testLoader.isLoaded {
                VStack(spacing: 12) {
                    Text("✅ Profile Loaded Successfully!")
                        .font(.headline)
                        .foregroundColor(.green)

                    if let results = testLoader.analyticsResults {
                        Text(results.summary)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                    }

                    Text("Check the Analytics tab to see the insights!")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                }
                .padding()
                .background(Color.green.opacity(0.1))
                .cornerRadius(12)
            } else {
                Button("Load Test Profile") {
                    testLoader.loadTestProfileAndAnalyze()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            Spacer()
        }
        .padding()
        .onAppear {
            testLoader.setup(
                focusBlockManager: focusBlockManager,
                energyDataManager: energyDataManager
            )
        }
    }
}