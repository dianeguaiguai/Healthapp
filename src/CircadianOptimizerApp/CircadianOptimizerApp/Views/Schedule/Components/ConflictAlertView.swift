import Foundation
import SwiftUI

struct ConflictAlertView: View {
    let conflict: ScheduleConflict
    let onResolve: (ConflictAction, UUID) -> Void

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: conflict.type.icon)
                        .foregroundColor(conflict.severity.color)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(conflict.type.title)
                            .font(.headline)
                            .foregroundColor(.primary)

                        Text(conflict.suggestion)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    // Energy impact indicator
                    let bestAction = conflict.actions.max(by: { $0.impact < $1.impact })
                    if let action = bestAction, action.impact > 0 {
                        VStack {
                            Text("+\(Int(action.impact))")
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.green)

                            Text("energy")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Action Buttons (wrapped layout)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(stride(from: 0, to: conflict.actions.count, by: 2)), id: \.self) { index in
                        HStack(spacing: 8) {
                            Button(conflict.actions[index].title) {
                                HapticManager.shared.impact(style: .light)
                                onResolve(conflict.actions[index], conflict.id)
                            }
                            .buttonStyle(.bordered)
                            .tint(conflict.actions[index].impact > 0 ? .green : (conflict.actions[index].impact < 0 ? .red : .blue))
                            .controlSize(.small)
                            .frame(maxWidth: .infinity)

                            if index + 1 < conflict.actions.count {
                                Button(conflict.actions[index + 1].title) {
                                    HapticManager.shared.impact(style: .light)
                                    onResolve(conflict.actions[index + 1], conflict.id)
                                }
                                .buttonStyle(.bordered)
                                .tint(conflict.actions[index + 1].impact > 0 ? .green : (conflict.actions[index + 1].impact < 0 ? .red : .blue))
                                .controlSize(.small)
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(conflict.severity.color.opacity(0.3), lineWidth: 1)
        )
    }
}
