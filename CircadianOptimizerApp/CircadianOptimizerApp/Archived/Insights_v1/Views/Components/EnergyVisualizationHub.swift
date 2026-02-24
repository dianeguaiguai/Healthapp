import SwiftUI

// MARK: - Energy Visualization Hub
/// Unified visualization combining energy patterns, heatmaps, waveforms, and meal timing
/// Replaces both EnergyPatternsCard and EnergyMealWindowGraph with tabbed interface
struct EnergyVisualizationHub: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    @ObservedObject private var fastingManager = IntermittentFastingManager.shared

    @State private var selectedPeriod: WeekPeriod = .thisWeek
    @State private var selectedVisualizationType: VisualizationType = .heatmap

    let energyDisplayMode: Bool

    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 20) {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .foregroundColor(.blue)
                            .font(.title2)

                        Text("Energy Visualization")
                            .font(.headline)
                            .fontWeight(.semibold)

                        Spacer()
                    }

                    // Visualization Type Selector
                    Picker("Visualization Type", selection: $selectedVisualizationType) {
                        ForEach(VisualizationType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // Period Selector (for heatmap and timeline)
                if selectedVisualizationType != .waveform {
                    VStack(spacing: 8) {
                        Picker("Period", selection: $selectedPeriod) {
                            ForEach(WeekPeriod.allCases, id: \.self) { period in
                                Text(period.rawValue).tag(period)
                            }
                        }
                        .pickerStyle(.segmented)

                        Text(WeekPeriodHelper.getWeekLabel(for: selectedPeriod))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // Learning Stage Context
                LearningStageContextBanner()

                // Visualization Content
                switch selectedVisualizationType {
                case .heatmap:
                    heatmapView
                case .waveform:
                    waveformView
                case .timeline:
                    timelineView
                }

                // Peak Hours Summary (always shown)
                peakHoursSummary
            }
        }
    }

    // MARK: - Visualization Views

    @ViewBuilder
    private var heatmapView: some View {
        VStack(spacing: 16) {
            Text("Energy Heatmap")
                .font(.subheadline)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, alignment: .leading)

            CompactEnergyHeatmap(selectedPeriod: selectedPeriod)

            // TCM Legend
            tcmLegend
        }
    }

    @ViewBuilder
    private var waveformView: some View {
        VStack(spacing: 16) {
            Text("24-Hour Energy Flow")
                .font(.subheadline)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, alignment: .leading)

            // 24-hour waveform with meal windows
            EnergyWaveformChart(
                energyScoringEngine: energyScoringEngine,
                showMealWindows: fastingManager.isActive,
                energyDisplayMode: energyDisplayMode
            )

            if fastingManager.isActive {
                mealWindowLegend
            }
        }
    }

    @ViewBuilder
    private var timelineView: some View {
        VStack(spacing: 16) {
            Text("Daily Energy Timeline")
                .font(.subheadline)
                .fontWeight(.medium)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Daily timeline showing energy blocks and context
            DailyEnergyTimeline(selectedPeriod: selectedPeriod)
        }
    }

    @ViewBuilder
    private var peakHoursSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your Peak Hours")
                .font(.subheadline)
                .fontWeight(.medium)

            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 8) {
                PeakHourCard(title: "Best Energy", time: getBestEnergyTime(), color: .green)
                PeakHourCard(title: "Low Energy", time: getWorstEnergyTime(), color: .orange)
            }
        }
    }

    @ViewBuilder
    private var tcmLegend: some View {
        VStack(spacing: 8) {
            Text("Traditional Chinese Medicine Energy Cycles")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.secondary)

            VStack(spacing: 4) {
                HStack(spacing: 16) {
                    LegendItem(time: "9-11", organ: "Spleen", description: "Mental clarity")
                    LegendItem(time: "11-13", organ: "Heart", description: "Social energy")
                    LegendItem(time: "13-15", organ: "Small Int.", description: "Processing")
                }

                HStack(spacing: 16) {
                    LegendItem(time: "15-17", organ: "Bladder", description: "Deep focus")
                    LegendItem(time: "17-19", organ: "Kidney", description: "Creative work")
                    LegendItem(time: "19-21", organ: "Pericardium", description: "Reflection")
                }
            }
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private var mealWindowLegend: some View {
        VStack(spacing: 8) {
            Text("Intermittent Fasting Windows")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.secondary)

            HStack(spacing: 16) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green.opacity(0.3))
                        .frame(width: 8, height: 8)
                    Text("Eating Window")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.blue.opacity(0.3))
                        .frame(width: 8, height: 8)
                    Text("Fasting Window")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    // MARK: - Helper Methods

    private func getBestEnergyTime() -> String {
        // Get peak energy hour from energy profiles
        guard let peak = energyProfileManager.energyProfiles.max(by: {
            $0.value.avgReportedScore < $1.value.avgReportedScore
        }) else {
            return "Not enough data"
        }

        return "\(peak.key):00"
    }

    private func getWorstEnergyTime() -> String {
        // Get lowest energy hour from energy profiles
        guard let low = energyProfileManager.energyProfiles.min(by: {
            $0.value.avgReportedScore < $1.value.avgReportedScore
        }) else {
            return "Not enough data"
        }

        return "\(low.key):00"
    }
}

// MARK: - Supporting Types

enum VisualizationType: String, CaseIterable {
    case heatmap = "heatmap"
    case waveform = "waveform"
    case timeline = "timeline"

    var displayName: String {
        switch self {
        case .heatmap:
            return "Heatmap"
        case .waveform:
            return "Waveform"
        case .timeline:
            return "Timeline"
        }
    }
}

// MARK: - Supporting Views

struct PeakHourCard: View {
    let title: String
    let time: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)

            Text(time)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.1))
        )
    }
}

struct LegendItem: View {
    let time: String
    let organ: String
    let description: String

    var body: some View {
        VStack(spacing: 2) {
            Text(time)
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundColor(.primary)

            Text(organ)
                .font(.caption2)
                .foregroundColor(.secondary)

            Text(description)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Placeholder Components (to be implemented)

struct EnergyWaveformChart: View {
    let energyScoringEngine: EnergyScoringEngine
    let showMealWindows: Bool
    let energyDisplayMode: Bool

    var body: some View {
        // This would contain the 24-hour waveform visualization
        // with meal windows overlay - for now, placeholder
        RoundedRectangle(cornerRadius: 12)
            .fill(Color.gray.opacity(0.1))
            .frame(height: 200)
            .overlay(
                Text("24-Hour Waveform\n(Implementation needed)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            )
    }
}

struct DailyEnergyTimeline: View {
    let selectedPeriod: WeekPeriod

    var body: some View {
        // This would show daily energy timeline with blocks and context
        // For now, placeholder
        RoundedRectangle(cornerRadius: 12)
            .fill(Color.gray.opacity(0.1))
            .frame(height: 180)
            .overlay(
                Text("Daily Timeline\n(Implementation needed)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            )
    }
}

// MARK: - Preview
struct EnergyVisualizationHub_Previews: PreviewProvider {
    static var previews: some View {
        EnergyVisualizationHub(energyDisplayMode: false)
            .environmentObject(FocusBlockManager())
            .environmentObject(EnergyDataManager.shared)
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}