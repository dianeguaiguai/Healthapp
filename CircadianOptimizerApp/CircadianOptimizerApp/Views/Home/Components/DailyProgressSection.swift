import Foundation
import SwiftUI

struct DailyProgressSection: View {
    // Phase 4: Use @EnvironmentObject instead of prop drilling
    @EnvironmentObject var focusBlockManager: FocusBlockManager

    @State private var currentTime = Date()

    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        CardView {
            VStack(spacing: 20) {
                HStack {
                    Label("Energy Alignment", systemImage: "chart.line.uptrend.xyaxis")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }

                HStack(spacing: 24) {
                    // Simplified Progress Ring
                    ZStack {
                        Circle()
                            .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                            .frame(width: 100, height: 100)

                        Circle()
                            .trim(from: 0.0, to: energyOptimizationScore / 100.0)
                            .stroke(
                                ringColor,
                                style: StrokeStyle(lineWidth: 8, lineCap: .round)
                            )
                            .frame(width: 100, height: 100)
                            .rotationEffect(.degrees(-90))
                            .animation(.easeInOut(duration: 1.0), value: energyOptimizationScore)

                        VStack(spacing: 2) {
                            Text("\(Int(energyOptimizationScore))%")
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)

                            Text("Optimized")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        // Better Text Wrapping for Alignment Stats
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(alignedActivitiesCount) of \(totalActivitiesCount) activities")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                            Text("perfectly timed")
                                .font(.subheadline)
                                .foregroundColor(.primary)
                        }
                    }

                    Spacer()
                }
            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            currentTime = Date()
        }
    }

    // MARK: - Computed Properties

    private var energyOptimizationScore: Double {
        calculateEnergyOptimizationScore()
    }

    private var alignedActivitiesCount: Int {
        getAlignedActivitiesCount()
    }

    private var totalActivitiesCount: Int {
        getTotalActivitiesCount()
    }

    private var ringColor: Color {
        switch energyOptimizationScore {
        case 80...100:
            return .green
        case 60..<80:
            return .orange
        default:
            return .red
        }
    }


    // MARK: - Helper Functions

    private func calculateEnergyOptimizationScore() -> Double {
        let today = Calendar.current.startOfDay(for: Date())
        let endOfToday = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()

        let todayBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < endOfToday && block.status == .completed
        }

        guard !todayBlocks.isEmpty else { return 0 }

        let alignedBlocks = todayBlocks.filter { block in
            isEnergyAligned(block: block)
        }

        return (Double(alignedBlocks.count) / Double(todayBlocks.count)) * 100
    }

    private func getAlignedActivitiesCount() -> Int {
        let today = Calendar.current.startOfDay(for: Date())
        let endOfToday = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()

        let todayBlocks = focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < endOfToday && block.status == .completed
        }

        return todayBlocks.filter { block in
            isEnergyAligned(block: block)
        }.count
    }

    private func getTotalActivitiesCount() -> Int {
        let today = Calendar.current.startOfDay(for: Date())
        let endOfToday = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? Date()

        return focusBlockManager.focusBlocks.filter { block in
            block.startTime >= today && block.startTime < endOfToday && block.status == .completed
        }.count
    }


    private func isEnergyAligned(block: FocusBlockManager.FocusBlock) -> Bool {
        let hour = Calendar.current.component(.hour, from: block.startTime)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)

        // Define alignment rules
        switch (energyLevel, block.type) {
        case ("High", .deepWork), ("High", .creative), ("High", .learning):
            return true
        case ("Medium-High", .deepWork), ("Medium-High", .meeting), ("Medium-High", .creative):
            return true
        case ("Medium", .meeting), ("Medium", .admin):
            return true
        case ("Medium-Low", .admin):
            return true
        case ("Low", .admin):
            return true
        default:
            return false
        }
    }
}
