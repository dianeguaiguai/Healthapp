import Foundation
import SwiftUI

struct SettingsRow<ActionView: View>: View {
    let icon: String
    let title: String
    let subtitle: String?
    let titleColor: Color
    let showChevron: Bool
    let action: () -> ActionView

    init(
        icon: String,
        title: String,
        subtitle: String? = nil,
        titleColor: Color = .primary,
        showChevron: Bool = true,
        @ViewBuilder action: @escaping () -> ActionView = { EmptyView() }
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.titleColor = titleColor
        self.showChevron = showChevron
        self.action = action
    }

    var body: some View {
        CardView {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .foregroundColor(.primaryRed)
                    .font(.title3)
                    .frame(width: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(titleColor)

                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }
                }

                Spacer()

                action()

                if showChevron && action() is EmptyView {
                    Image(systemName: "chevron.right")
                        .foregroundColor(.secondary)
                        .font(.caption)
                }
            }
            .frame(height: 80)
        }
    }
}
