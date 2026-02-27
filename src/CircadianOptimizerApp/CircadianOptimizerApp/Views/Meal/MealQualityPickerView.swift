import SwiftUI

// MARK: - Meal Quality Picker View

/// Emoji-based meal quality picker for quick meal logging
/// Free tier: Simple emoji selection (🍟🥫🍳🥗🥑)
struct MealQualityPickerView: View {
    @Binding var selectedQuality: MealQualityLevel
    @Binding var selectedSize: MealSize
    let onSave: () -> Void
    let onCancel: () -> Void
    
    @State private var showingSizePicker = false
    
    var body: some View {
        VStack(spacing: 20) {
            // Quality Selection
            qualitySelectionSection
            
            // Size Selection (if quality selected)
            if selectedQuality != .minimallyProcessed || showingSizePicker {
                sizeSelectionSection
            }
            
            // Action Buttons
            actionButtonsSection
        }
        .padding(20)
        .background(Color(.systemBackground))
    }
    
    // MARK: - Quality Selection Section
    
    private var qualitySelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Meal Quality")
                .font(.headline)
                .foregroundColor(.primary)
            
            HStack(spacing: 10) {
                ForEach(MealQualityLevel.allCases, id: \.rawValue) { quality in
                    qualityButton(quality)
                }
            }
        }
    }
    
    private func qualityButton(_ quality: MealQualityLevel) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedQuality = quality
                showingSizePicker = true
            }
        }) {
            VStack(spacing: 6) {
                // Emoji
                Text(quality.emoji)
                    .font(.system(size: 36))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                
                // Description - allow wrapping to multiple lines
                Text(quality.description)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                
                // Quality number
                Text("\(quality.rawValue)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 110)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selectedQuality == quality ? qualityColor(quality).opacity(0.2) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selectedQuality == quality ? qualityColor(quality) : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Size Selection Section
    
    private var sizeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Meal Size")
                .font(.headline)
                .foregroundColor(.primary)
            
            HStack(spacing: 10) {
                ForEach(MealSize.allCases, id: \.rawValue) { size in
                    sizeButton(size)
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
    
    private func sizeButton(_ size: MealSize) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.2)) {
                selectedSize = size
            }
        }) {
            VStack(spacing: 4) {
                // Icon
                Image(systemName: size.icon)
                    .font(.caption)
                    .foregroundColor(selectedSize == size ? .blue : .secondary)
                
                // Label - smaller font, same size for all
                Text(size.rawValue)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 80)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selectedSize == size ? Color.blue.opacity(0.15) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selectedSize == size ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Action Buttons Section
    
    private var actionButtonsSection: some View {
        // Save Button only - Cancel is in navigation bar
        Button(action: onSave) {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                Text("Log Meal")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(canSave ? Color.blue : Color.gray.opacity(0.3))
            )
            .foregroundColor(canSave ? .white : .gray)
        }
        .disabled(!canSave)
        .buttonStyle(.plain)
    }
    
    // MARK: - Helpers
    
    private var canSave: Bool {
        return selectedQuality != .minimallyProcessed || showingSizePicker
    }
    
    private func qualityColor(_ quality: MealQualityLevel) -> Color {
        switch quality {
        case .ultraProcessed: return .red
        case .processed: return .orange
        case .minimallyProcessed: return .yellow
        case .wholeFoods: return .green
        case .nutrientDense: return .blue
        }
    }
}

// MARK: - Preview

#Preview {
    MealQualityPickerView(
        selectedQuality: .constant(.minimallyProcessed),
        selectedSize: .constant(.medium),
        onSave: {},
        onCancel: {}
    )
}

