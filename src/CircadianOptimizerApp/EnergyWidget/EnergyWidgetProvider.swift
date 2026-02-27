import WidgetKit
import SwiftUI
import Foundation

struct EnergyWidgetProvider: TimelineProvider {

    // MARK: - Timeline Provider Methods

    func placeholder(in context: Context) -> EnergyWidgetEntry {
        return EnergyWidgetEntry.placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (EnergyWidgetEntry) -> Void) {
        let entry: EnergyWidgetEntry

        if context.isPreview {
            entry = EnergyWidgetEntry.placeholder
        } else {
            entry = loadCurrentEnergyData()
        }

        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EnergyWidgetEntry>) -> Void) {
        print("📡 [WIDGET_TIMELINE] getTimeline called")
        let currentEntry = loadCurrentEnergyData()

        // Determine next refresh time based on focus block status
        let nextRefreshTime: Date
        if currentEntry.isInFocusBlock,
           let timeRemaining = currentEntry.focusTimeRemaining,
           timeRemaining > 0 {
            // Refresh more frequently during focus blocks (every 5 minutes)
            nextRefreshTime = Date().addingTimeInterval(300)
            print("📡 [WIDGET_TIMELINE] Focus block active — next refresh in 5 min")
        } else {
            // Normal refresh every 15 minutes
            nextRefreshTime = Date().addingTimeInterval(900)
            print("📡 [WIDGET_TIMELINE] No focus block — next refresh in 15 min")
        }

        print("📡 [WIDGET_TIMELINE] Entry: energy=\(currentEntry.energyPercentage)%, score=\(String(format: "%.2f", currentEntry.energyScore)), color=\(currentEntry.energyColor), focus=\(currentEntry.isInFocusBlock)")

        let timeline = Timeline(entries: [currentEntry], policy: .after(nextRefreshTime))
        completion(timeline)
    }

    // MARK: - Data Loading

    private func loadCurrentEnergyData() -> EnergyWidgetEntry {
        guard let data = loadWidgetEnergyData() else {
            print("📡 [WIDGET_TIMELINE] ⚠️ No widget data available — using empty entry (0% energy)")
            return EnergyWidgetEntry.empty
        }

        let entry = data.toWidgetEntry()
        print("📡 [WIDGET_TIMELINE] ✅ Loaded entry — energy=\(entry.energyPercentage)%, score=\(String(format: "%.2f", entry.energyScore))")
        return entry
    }

    private func loadWidgetEnergyData() -> WidgetEnergyData? {
        return WidgetDataReader.shared.loadWidgetEnergyData()
    }
}