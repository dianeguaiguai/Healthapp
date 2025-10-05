import Foundation
import SwiftUI
import EventKit

struct EditFocusBlockView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var focusBlockManager: FocusBlockManager
    let block: FocusBlockManager.FocusBlock
    let todayEvents: [EKEvent]

    @State private var selectedType: FocusBlockManager.FocusBlockType
    @State private var startDate: Date
    @State private var durationMinutes: Int

    private let typeOptions = FocusBlockManager.FocusBlockType.allCases
    private let durationOptions = Array(stride(from: 15, through: 180, by: 15))

    init(focusBlockManager: FocusBlockManager, block: FocusBlockManager.FocusBlock, todayEvents: [EKEvent]) {
        self.focusBlockManager = focusBlockManager
        self.block = block
        self.todayEvents = todayEvents

        _selectedType = State(initialValue: block.type)
        _startDate = State(initialValue: block.startTime)
        _durationMinutes = State(initialValue: Int(block.duration / 60))
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Focus Type")) {
                    Picker("Type", selection: $selectedType) {
                        ForEach(typeOptions, id: \.self) { type in
                            HStack {
                                Image(systemName: type.icon)
                                    .foregroundColor(type.color)
                                Text(type.rawValue)
                            }
                            .tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section(header: Text("Start Time")) {
                    DatePicker("Start", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                }

                Section(header: Text("Duration")) {
                    Picker("Minutes", selection: $durationMinutes) {
                        ForEach(durationOptions, id: \.self) { minutes in
                            Text("\(minutes) min")
                        }
                    }
                }

                if hasConflict {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                            Text("This time overlaps another focus block.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section {
                    HStack {
                        Button("Delete") {
                            focusBlockManager.deleteFocusBlock(block)
                            HapticManager.shared.impact(style: .medium)
                            dismiss()
                        }
                        .foregroundColor(.red)

                        Spacer()

                        Button("Save Changes") {
                            let durationSeconds = TimeInterval(durationMinutes * 60)
                            let tcmRecommendation = focusBlockManager.getTCMRecommendation(for: startDate)

                            // Create updated block preserving ALL original properties
                            let updatedBlock = FocusBlockManager.FocusBlock(
                                id: block.id, // Preserve original ID
                                title: selectedType.rawValue,
                                startTime: startDate,
                                duration: durationSeconds,
                                tcmPhase: tcmRecommendation,
                                type: selectedType,
                                eventIdentifier: block.eventIdentifier,
                                reminderOffsetMinutes: block.reminderOffsetMinutes,
                                createdAt: block.createdAt, // Preserve original creation date
                                reportedEnergyLevel: block.reportedEnergyLevel, // Preserve feedback data
                                contextTags: block.contextTags, // Preserve context tags
                                feedbackSubmittedAt: block.feedbackSubmittedAt, // Preserve feedback timestamp
                                actualDuration: block.actualDuration, // Preserve stop data
                                stoppedAt: block.stoppedAt // Preserve stop timestamp
                            )

                            focusBlockManager.updateFocusBlock(updatedBlock)
                            HapticManager.shared.impact(style: .medium)
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(hasConflict)
                    }
                }
            }
            .navigationTitle("Edit Focus Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var hasConflict: Bool {
        let durationSeconds = TimeInterval(durationMinutes * 60)
        return focusBlockManager.hasConflict(startTime: startDate, duration: durationSeconds, excludingId: block.id)
    }
}
