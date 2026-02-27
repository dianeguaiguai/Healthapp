import SwiftUI

struct ScheduleOptimizationPopup: View {
    let conflicts: [ScheduleConflict]
    let onAction: (ConflictAction, UUID) -> Void
    @Binding var isPresented: Bool

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .font(.title)
                            .foregroundColor(.orange)

                        Text("Schedule Optimizations")
                            .font(.title2)
                            .fontWeight(.bold)

                        Text("We found \(conflicts.count) suggestion\(conflicts.count == 1 ? "" : "s") to optimize your schedule")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)

                    // Optimization suggestions
                    LazyVStack(spacing: 16) {
                        ForEach(conflicts, id: \.id) { conflict in
                            OptimizationSuggestionCard(
                                conflict: conflict,
                                onAction: { action in
                                    onAction(action, conflict.id)
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 20)

                    Spacer(minLength: 40)
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Later") {
                        isPresented = false
                        HapticManager.shared.impact(style: .light)
                    }
                    .foregroundColor(.secondary)
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        isPresented = false
                        HapticManager.shared.impact(style: .medium)
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

struct OptimizationSuggestionCard: View {
    let conflict: ScheduleConflict
    let onAction: (ConflictAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Conflict header
            HStack(spacing: 12) {
                Image(systemName: iconForConflictType(conflict.type))
                    .font(.title3)
                    .foregroundColor(colorForSeverity(conflict.severity))
                    .frame(width: 24, height: 24)

                VStack(alignment: .leading, spacing: 4) {
                    Text(titleForConflictType(conflict.type))
                        .font(.headline)
                        .fontWeight(.semibold)

                    Text(conflict.suggestion)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                // Severity indicator
                SeverityBadge(severity: conflict.severity)
            }

            // Action buttons
            VStack(spacing: 8) {
                ForEach(conflict.actions, id: \.id) { action in
                    ActionButton(action: action) {
                        onAction(action)
                    }
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(colorForSeverity(conflict.severity).opacity(0.3), lineWidth: 1)
        )
    }

    private func iconForConflictType(_ type: ConflictType) -> String {
        switch type {
        case .timeOverlap:
            return "clock.badge.exclamationmark"
        case .energyMismatch:
            return "bolt.slash"
        case .focusFragmentation:
            return "shuffle"
        }
    }

    private func titleForConflictType(_ type: ConflictType) -> String {
        switch type {
        case .timeOverlap:
            return "Time Conflict"
        case .energyMismatch:
            return "Energy Mismatch"
        case .focusFragmentation:
            return "Too Many Switches"
        }
    }

    private func colorForSeverity(_ severity: ConflictSeverity) -> Color {
        return severity.color
    }
}

struct SeverityBadge: View {
    let severity: ConflictSeverity

    var body: some View {
        Text(severityText(severity))
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(severity.color)
            .cornerRadius(8)
    }

    private func severityText(_ severity: ConflictSeverity) -> String {
        switch severity {
        case .high:
            return "High"
        case .medium:
            return "Medium"
        case .low:
            return "Low"
        }
    }
}

struct ActionButton: View {
    let action: ConflictAction
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                Text(action.title)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Spacer()

                if action.impact > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.caption)
                        Text("+\(Int(action.impact))")
                            .font(.caption2)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.green)
                }
            }
            .foregroundColor(isIgnoreAction(action.type) ? .secondary : .primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isIgnoreAction(action.type) ? Color(.systemGray6) : Color.accentColor.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isIgnoreAction(action.type) ? Color(.systemGray4) : Color.accentColor.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func isIgnoreAction(_ actionType: ConflictActionType) -> Bool {
        switch actionType {
        case .ignore:
            return true
        case .reschedule, .changeType:
            return false
        }
    }
}

#Preview {
    ScheduleOptimizationPopup(
        conflicts: [
            ScheduleConflict(
                id: UUID(),
                type: .energyMismatch,
                severity: .high,
                items: [],
                suggestion: "🧠 Deep Work at 2:00 PM is during low energy time. Move to peak energy hours for maximum cognitive performance.",
                actions: [
                    ConflictAction(id: UUID(), title: "Move to 10:00", type: .reschedule(item: ScheduleItem(id: "test", title: "Deep Work", startTime: Date(), endTime: Date(), type: .focusBlock, icon: "brain", isActive: false)), impact: 70),
                    ConflictAction(id: UUID(), title: "Keep Current Time", type: .ignore, impact: 0)
                ]
            )
        ],
        onAction: { _, _ in },
        isPresented: .constant(true)
    )
}