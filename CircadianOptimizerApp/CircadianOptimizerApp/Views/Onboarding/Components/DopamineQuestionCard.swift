import SwiftUI

// MARK: - Dopamine Question Card Component
struct DopamineQuestionCard: View {
    let title: String
    let subtitle: String
    let options: [(String, String, String)]  // (value, text, emoji)
    let selectedValue: String
    let onSelectionChange: (String) -> Void
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)

                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
            }

            // Options
            VStack(spacing: 8) {
                ForEach(options, id: \.0) { option in
                    Button(action: {
                        onSelectionChange(option.0)
                        HapticManager.shared.impact(style: .light)
                    }) {
                        HStack(spacing: 12) {
                            Text(option.2)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.1)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .multilineTextAlignment(.leading)
                            }

                            Spacer()

                            if selectedValue == option.0 {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(color)
                                    .font(.title3)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 16)
                        .padding(.horizontal, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(selectedValue == option.0 ? color.opacity(0.1) : Color(.systemGray6))
                        )
                        .foregroundColor(.primary)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(
                                    selectedValue == option.0 ? color : Color.clear,
                                    lineWidth: 2
                                )
                        )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(UIColor.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
    }
}







