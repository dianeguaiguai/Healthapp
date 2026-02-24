import SwiftUI

// MARK: - Distraction List Sheet
// Bottom sheet showing all distractions logged for a focus block

struct DistractionListSheet: View {
    let blockId: UUID
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var distractionManager: DistractionManager
    
    private var distractions: [DistractionLog] {
        distractionManager.getDistractions(for: blockId)
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if distractions.isEmpty {
                    // Empty state
                    VStack(spacing: Spacing.md) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.green)
                        
                        Text("No Distractions")
                            .font(.h3)
                            .foregroundColor(.textPrimary)
                        
                        Text("Great focus! Keep it up.")
                            .font(.body)
                            .foregroundColor(.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        Section {
                            ForEach(distractions) { distraction in
                                DistractionRow(
                                    distraction: distraction,
                                    onDelete: {
                                        distractionManager.deleteDistraction(distractionId: distraction.id)
                                    },
                                    onCategorize: { type in
                                        distractionManager.updateDistractionType(
                                            distractionId: distraction.id,
                                            type: type
                                        )
                                    }
                                )
                            }
                        } header: {
                            HStack {
                                Text("Logged Distractions")
                                Spacer()
                                Text("\(distractions.count) total")
                                    .font(.caption)
                                    .foregroundColor(.textSecondary)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("Distractions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Distraction Row
struct DistractionRow: View {
    let distraction: DistractionLog
    let onDelete: () -> Void
    let onCategorize: (DistractionType) -> Void
    
    @State private var showCategoryPicker = false
    
    private var timeString: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: distraction.timestamp)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack {
                // Icon based on type
                Image(systemName: distraction.distractionType?.icon ?? "circle")
                    .foregroundColor(distraction.distractionType != nil ? .primaryRed : .textSecondary)
                
                Text(timeString)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundColor(.textPrimary)
                
                Spacer()
                
                // Delete button
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption)
                        .foregroundColor(.red)
                }
                .buttonStyle(.plain)
            }
            
            // Category label or categorize button
            if let type = distraction.distractionType {
                Text(type.rawValue)
                    .font(.caption)
                    .foregroundColor(.textSecondary)
            } else {
                Button(action: {
                    showCategoryPicker = true
                }) {
                    Text("Categorize")
                        .font(.caption)
                        .foregroundColor(.primaryRed)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
        .actionSheet(isPresented: $showCategoryPicker) {
            ActionSheet(
                title: Text("What distracted you?"),
                buttons: DistractionType.allCases.map { type in
                    .default(Text(type.rawValue)) {
                        onCategorize(type)
                    }
                } + [.cancel()]
            )
        }
    }
}

// MARK: - Preview
struct DistractionListSheet_Previews: PreviewProvider {
    static var previews: some View {
        DistractionListSheet(blockId: UUID())
            .environmentObject(DistractionManager.shared)
    }
}



