//
//  SimpleAutoCompleteField.swift
//  CircadianOptimizerApp
//
//  Simple auto-complete text field with dropdown suggestions
//

import SwiftUI

struct SimpleAutoCompleteField: View {
    let title: String
    let placeholder: String
    @Binding var text: String
    let suggestions: [String]
    let onCommit: () -> Void

    @State private var showingSuggestions = false
    @State private var filteredSuggestions: [String] = []
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)

            VStack(spacing: 0) {
                TextField(placeholder, text: $text)
                    .textFieldStyle(.roundedBorder)
                    .focused($isTextFieldFocused)
                    .onChange(of: text) { _, newValue in
                        updateSuggestions(for: newValue)
                    }
                    .onChange(of: isTextFieldFocused) { _, focused in
                        if focused {
                            updateSuggestions(for: text)
                            showingSuggestions = !filteredSuggestions.isEmpty
                        } else {
                            // Small delay before hiding to allow selection
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                showingSuggestions = false
                            }
                        }
                    }

                // Suggestions dropdown
                if showingSuggestions && !filteredSuggestions.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(filteredSuggestions, id: \.self) { suggestion in
                            Button(action: {
                                text = suggestion
                                showingSuggestions = false
                                isTextFieldFocused = false
                                onCommit()
                                HapticManager.shared.impact(style: .light)
                            }) {
                                HStack {
                                    Text(suggestion)
                                        .foregroundColor(.primary)
                                        .font(.subheadline)
                                    Spacer()
                                    Image(systemName: "arrow.up.left")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color(.systemBackground))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())

                            if suggestion != filteredSuggestions.last {
                                Divider()
                            }
                        }
                    }
                    .background(Color(.systemBackground))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color(.systemGray4), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
                    .zIndex(1)
                }
            }
        }
    }

    private func updateSuggestions(for input: String) {
        if input.isEmpty {
            filteredSuggestions = Array(suggestions.prefix(5))
        } else {
            let lowercaseInput = input.lowercased()
            filteredSuggestions = suggestions.filter {
                $0.lowercased().contains(lowercaseInput)
            }.prefix(5).map { $0 }
        }
    }
}

// MARK: - Project Auto-Complete Field
struct ProjectAutoCompleteField: View {
    @Binding var text: String
    let onCommit: () -> Void

    @StateObject private var storage = ProjectTaskStorage.shared

    var body: some View {
        SimpleAutoCompleteField(
            title: "Project Name",
            placeholder: "e.g., Q4 Planning",
            text: $text,
            suggestions: storage.getProjectSuggestions(for: text),
            onCommit: onCommit
        )
        .onChange(of: text) { _, newValue in
            // Update suggestions dynamically as user types
            storage.objectWillChange.send()
        }
    }
}

// MARK: - Task Auto-Complete Field
struct TaskAutoCompleteField: View {
    @Binding var text: String
    let onCommit: () -> Void

    @StateObject private var storage = ProjectTaskStorage.shared

    var body: some View {
        SimpleAutoCompleteField(
            title: "Task Name",
            placeholder: "e.g., Review quarterly report",
            text: $text,
            suggestions: storage.getTaskSuggestions(for: text),
            onCommit: onCommit
        )
        .onChange(of: text) { _, newValue in
            // Update suggestions dynamically as user types
            storage.objectWillChange.send()
        }
    }
}

// MARK: - Preview
#Preview {
    VStack(spacing: 20) {
        ProjectAutoCompleteField(text: .constant(""), onCommit: {})
        TaskAutoCompleteField(text: .constant(""), onCommit: {})
    }
    .padding()
}