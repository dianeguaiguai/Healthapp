//
//  SmartContextSuggestions.swift
//  CircadianOptimizerApp
//
//  Created for Smart Context Suggestions Feature
//

import SwiftUI
import Foundation

struct SmartContextSuggestions: View {
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @Binding var selectedTags: Set<ContextTag>
    let currentTime: Date

    @State private var suggestions: [ContextSuggestion] = []

    var body: some View {
        if !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(.orange)
                        .font(.caption)

                    Text("Smart Suggestions")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    Spacer()
                }

                FlowLayout(spacing: 6) {
                    ForEach(suggestions) { suggestion in
                        SmartSuggestionButton(
                            suggestion: suggestion,
                            isSelected: selectedTags.contains(suggestion.tag),
                            onTap: {
                                if selectedTags.contains(suggestion.tag) {
                                    selectedTags.remove(suggestion.tag)
                                } else {
                                    selectedTags.insert(suggestion.tag)
                                }
                                HapticManager.shared.impact(style: .light)
                            }
                        )
                    }
                }
            }
            .padding(12)
            .background(Color.orange.opacity(0.05))
            .cornerRadius(8)
            .onAppear {
                generateSuggestions()
            }
        }
    }

    private func generateSuggestions() {
        let suggestionEngine = ContextSuggestionEngine(energyDataManager: energyProfileManager)
        suggestions = suggestionEngine.generateSuggestions(for: currentTime)
    }
}

// MARK: - Smart Suggestion Button

struct SmartSuggestionButton: View {
    let suggestion: ContextSuggestion
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: suggestion.tag.icon)
                    .font(.caption2)

                Text(suggestion.tag.rawValue)
                    .font(.caption2)

                if suggestion.confidence > 0.7 {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundColor(.orange)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isSelected ? Color.orange.opacity(0.2) : Color.orange.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 1)
            )
            .foregroundColor(isSelected ? .orange : .secondary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Context Suggestion Engine

class ContextSuggestionEngine {
    private let energyDataManager: EnergyDataManager

    init(energyDataManager: EnergyDataManager) {
        self.energyDataManager = energyDataManager
    }

    func generateSuggestions(for time: Date) -> [ContextSuggestion] {
        var suggestions: [ContextSuggestion] = []
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: time)
        let dayOfWeek = calendar.component(.weekday, from: time)

        // Get all feedback history
        let allFeedback = energyDataManager.getAllFeedbackHistory()

        // Time-based suggestions
        suggestions.append(contentsOf: getTimeBasedSuggestions(hour: hour))

        // Pattern-based suggestions (require historical data)
        if allFeedback.count >= 10 {
            suggestions.append(contentsOf: getPatternBasedSuggestions(
                allFeedback: allFeedback,
                hour: hour,
                dayOfWeek: dayOfWeek
            ))
        }

        // Remove duplicates and sort by confidence
        let uniqueSuggestions = Array(Set(suggestions.map { $0 }))
            .sorted { $0.confidence > $1.confidence }

        return Array(uniqueSuggestions.prefix(4)) // Limit to top 4 suggestions
    }

    private func getTimeBasedSuggestions(hour: Int) -> [ContextSuggestion] {
        var suggestions: [ContextSuggestion] = []

        // Morning suggestions (6-10 AM)
        if hour >= 6 && hour <= 10 {
            suggestions.append(ContextSuggestion(
                tag: .hadCoffee,
                reason: "Common morning energizer",
                confidence: 0.6
            ))
        }

        // Post-meal suggestions (12-2 PM, 6-8 PM)
        if (hour >= 12 && hour <= 14) || (hour >= 18 && hour <= 20) {
            suggestions.append(ContextSuggestion(
                tag: .postMeal,
                reason: "Typical meal time",
                confidence: 0.7
            ))
        }

        // Late day suggestions (4-6 PM)
        if hour >= 16 && hour <= 18 {
            suggestions.append(ContextSuggestion(
                tag: .underHydrated,
                reason: "Common afternoon issue",
                confidence: 0.5
            ))
        }

        // Evening suggestions (7-9 PM) - removed perfectSetup, no replacement needed

        return suggestions
    }

    private func getPatternBasedSuggestions(
        allFeedback: [FeedbackDataPoint],
        hour: Int,
        dayOfWeek: Int
    ) -> [ContextSuggestion] {
        var suggestions: [ContextSuggestion] = []

        // Find tags that frequently appear at this hour
        let hourFeedback = allFeedback.filter { $0.hour == hour }
        let tagFrequency = getTagFrequency(in: hourFeedback)

        for (tag, frequency) in tagFrequency {
            if frequency >= 0.3 { // Appears in 30%+ of sessions at this hour
                suggestions.append(ContextSuggestion(
                    tag: tag,
                    reason: "Often used at this time",
                    confidence: min(0.8, frequency)
                ))
            }
        }

        // Find tags that correlate with high energy
        let correlations = AdaptiveLearningAlgorithms.getSignificantTagCorrelations(
            feedbackHistory: allFeedback,
            minimumImpact: 0.3
        )

        for correlation in correlations.prefix(2) {
            if correlation.isPositive {
                suggestions.append(ContextSuggestion(
                    tag: correlation.tag,
                    reason: "Boosts your energy",
                    confidence: min(0.9, correlation.confidence)
                ))
            }
        }

        return suggestions
    }

    private func getTagFrequency(in feedback: [FeedbackDataPoint]) -> [ContextTag: Double] {
        guard !feedback.isEmpty else { return [:] }

        var tagCounts: [ContextTag: Int] = [:]

        for point in feedback {
            for tag in point.contextTags {
                tagCounts[tag, default: 0] += 1
            }
        }

        var frequency: [ContextTag: Double] = [:]
        for (tag, count) in tagCounts {
            frequency[tag] = Double(count) / Double(feedback.count)
        }

        return frequency
    }
}

// MARK: - Context Suggestion Model

struct ContextSuggestion: Identifiable, Hashable {
    let id = UUID()
    let tag: ContextTag
    let reason: String
    let confidence: Double // 0.0 to 1.0

    func hash(into hasher: inout Hasher) {
        hasher.combine(tag)
    }

    static func == (lhs: ContextSuggestion, rhs: ContextSuggestion) -> Bool {
        lhs.tag == rhs.tag
    }
}

// MARK: - Preview

#Preview {
    @Previewable @State var selectedTags: Set<ContextTag> = []

    return SmartContextSuggestions(
        selectedTags: $selectedTags,
        currentTime: Date()
    )
    .environmentObject(EnergyDataManager.shared)
    .padding()
}