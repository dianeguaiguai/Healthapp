import SwiftUI

struct ChronotypeInsightCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyDataManager: EnergyDataManager
    @StateObject private var analyticsEngine = RealTimeAnalyticsEngine()

    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 24, waterTheme: true) {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "person.crop.circle.fill")
                        .foregroundColor(.blue)
                        .font(.title2)

                    Text("Your Chronotype")
                        .font(.headline)
                        .fontWeight(.semibold)

                    Spacer()
                }

                // Main Content
                VStack(alignment: .leading, spacing: 12) {
                    if hasEnoughData {
                        HStack(spacing: 8) {
                            Image(systemName: chronotype.icon)
                                .foregroundColor(.blue)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(chronotype.displayName)
                                    .font(.title3)
                                    .fontWeight(.semibold)

                                Text("\(Int(confidence * 100))% confidence")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()
                        }

                        Text(chronotype.description)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .lineLimit(2)

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Peak Hours")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(getPeakHoursText())
                                    .font(.caption)
                                    .fontWeight(.medium)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("Data Points")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text("\(blocksWithEnergy.count)")
                                    .font(.caption)
                                    .fontWeight(.medium)
                            }
                        }
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "person.crop.circle")
                                .font(.system(size: 30))
                                .foregroundColor(.blue.opacity(0.6))

                            Text("Analyzing Your Chronotype")
                                .font(.headline)
                                .fontWeight(.semibold)

                            Text("Complete \(minimumDataPoints - blocksWithEnergy.count) more focus blocks with energy feedback")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                }
            }
            .padding(20)
        }
        .fluidGlassAppearance(delay: 0.1)
        .onAppear {
            setupAnalytics()
            performAnalysisIfReady()
        }
        .onReceive(focusBlockManager.$focusBlocks) { _ in
            performAnalysisIfReady()
        }
    }

    // MARK: - Enhanced Analytics Methods

    private let minimumDataPoints = 5

    private var blocksWithEnergy: [FocusBlock] {
        focusBlockManager.focusBlocks.filter { $0.reportedEnergyLevel != nil }
    }

    private var hasEnoughData: Bool {
        blocksWithEnergy.count >= minimumDataPoints
    }

    private var chronotype: Chronotype {
        if hasEnoughData, let analysis = analyticsEngine.chronotypeAnalysis {
            return analysis.chronotype
        }
        return ChronotypeDetector.detectChronotype(from: focusBlockManager.focusBlocks)
    }

    private var confidence: Double {
        if hasEnoughData, let analysis = analyticsEngine.chronotypeAnalysis {
            return analysis.confidence
        }
        return ChronotypeDetector.calculateConfidence(from: focusBlockManager.focusBlocks)
    }

    private func setupAnalytics() {
        analyticsEngine.setDependencies(
            focusBlockManager: focusBlockManager,
            energyDataManager: energyDataManager,
            healthKitManager: HealthKitManager.shared
        )
    }

    private func performAnalysisIfReady() {
        guard hasEnoughData else { return }
        analyticsEngine.performAnalysis()
    }

    private func getPeakHoursText() -> String {
        if hasEnoughData, let analysis = analyticsEngine.chronotypeAnalysis, !analysis.energyPeakHours.isEmpty {
            let sorted = analysis.energyPeakHours.sorted()
            return "\(sorted.first!)-\(sorted.last!) \(sorted.first! >= 12 ? "PM" : "AM")"
        }
        return "\(chronotype.peakEnergyWindow.lowerBound)-\(chronotype.peakEnergyWindow.upperBound) \(chronotype.peakEnergyWindow.lowerBound >= 12 ? "PM" : "AM")"
    }
}

struct ChronotypeDetector {
    static func detectChronotype(from blocks: [FocusBlock]) -> Chronotype {
        guard !blocks.isEmpty else { return .intermediate }

        let morningBlocks = blocks.filter { Calendar.current.component(.hour, from: $0.startTime) < 10 }
        let eveningBlocks = blocks.filter { Calendar.current.component(.hour, from: $0.startTime) >= 18 }
        let totalBlocks = blocks.count

        let morningRatio = Double(morningBlocks.count) / Double(totalBlocks)
        let eveningRatio = Double(eveningBlocks.count) / Double(totalBlocks)

        if morningRatio > 0.7 {
            return .extremeMorning
        } else if morningRatio > 0.5 {
            return .moderateMorning
        } else if eveningRatio > 0.5 {
            return .moderateEvening
        } else if eveningRatio > 0.3 {
            return .extremeEvening
        } else {
            return .intermediate
        }
    }

    static func calculateConfidence(from blocks: [FocusBlock]) -> Double {
        guard blocks.count >= 5 else { return 0.3 }

        let consistencyFactor = min(Double(blocks.count) / 20.0, 1.0)
        let baseFactor = 0.5 + (consistencyFactor * 0.4)

        return baseFactor
    }
}