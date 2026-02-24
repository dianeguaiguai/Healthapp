import SwiftUI

// MARK: - Create Challenge Modal
/// Modal for creating new family challenges with a 2-step category/type picker
struct CreateChallengeModal: View {
    @ObservedObject var viewModel: FamilyModeViewModel
    @Environment(\.dismiss) private var dismiss
    
    // Step 1: Category & Type selection
    @State private var selectedCategory: ChallengeCategory = .nutrition
    @State private var selectedBaseType: ChallengeType = .hydration
    
    // Step 2: Goal mode & target
    @State private var goalMode: GoalMode = .competitive
    @State private var targetValue: String = "2000"
    @State private var targetTime: Date = Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var endDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var selectedParticipantIds: Set<String> = []
    
    enum GoalMode: String, CaseIterable {
        case competitive = "Competitive"
        case dailyTarget = "Daily Target"
        case streak = "Streak"
        
        var icon: String {
            switch self {
            case .competitive: return "trophy.fill"
            case .dailyTarget: return "target"
            case .streak: return "flame.fill"
            }
        }
        
        var description: String {
            switch self {
            case .competitive: return "Who can do the most?"
            case .dailyTarget: return "Reach a specific goal each day"
            case .streak: return "Hit the goal for consecutive days"
            }
        }
    }
    
    private var resolvedChallengeType: ChallengeType {
        if goalMode == .streak, let streakVariant = selectedBaseType.streakVariant {
            return streakVariant
        }
        return selectedBaseType
    }
    
    private var resolvedTargetType: ChallengeTargetType {
        switch goalMode {
        case .competitive: return .competitive
        case .streak: return .streak
        case .dailyTarget: return .count
        }
    }
    
    private var challengeTitle: String {
        let target = effectiveTarget ?? 0
        return resolvedChallengeType.generateTitle(target: target, targetType: resolvedTargetType)
    }
    
    private var challengeDescription: String {
        let target = effectiveTarget ?? 0
        return resolvedChallengeType.generateDescription(target: target, targetType: resolvedTargetType)
    }
    
    private var effectiveTarget: Int? {
        if goalMode == .competitive {
            return 0 // No target for competitive
        } else if selectedBaseType.isTimeType {
            let hour = Calendar.current.component(.hour, from: targetTime)
            let minute = Calendar.current.component(.minute, from: targetTime)
            return hour * 60 + minute
        } else if goalMode == .streak {
            return Int(targetValue) ?? 7
        } else {
            return Int(targetValue)
        }
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection
                    
                    // Step 1: Category picker
                    categoryPickerSection
                    
                    // Step 2: Challenge type picker (within category)
                    challengeTypeSection
                    
                    // Step 3: Goal mode
                    goalModeSection
                    
                    // Step 4: Target value
                    targetSection
                    
                    // Preview
                    previewSection
                    
                    // Participants
                    participantSection
                    
                    // End date
                    endDateSection
                    
                    // Action buttons
                    actionButtons
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                if selectedParticipantIds.isEmpty {
                    selectedParticipantIds = Set(viewModel.familyMembers.map { $0.id })
                }
            }
        }
    }
    
    // MARK: - Header
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Text(resolvedChallengeType.emoji)
                .font(.system(size: 56))
                .animation(.easeInOut(duration: 0.2), value: selectedBaseType)
            
            Text("Create Challenge")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.primary)
            
            Text("Motivate your family to reach health goals together!")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .padding(.top, 24)
    }
    
    // MARK: - Category Picker
    
    private var categoryPickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Category")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
            
            HStack(spacing: 10) {
                ForEach(ChallengeCategory.allCases) { category in
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedCategory = category
                            // Auto-select first type in category
                            if let firstType = category.challengeTypes.first {
                                selectedBaseType = firstType
                                updateTargetForType(firstType)
                            }
                        }
                    }) {
                        VStack(spacing: 6) {
                            Image(systemName: category.icon)
                                .font(.system(size: 22, weight: .medium))
                                .foregroundColor(selectedCategory == category ? .white : category.color)
                            
                            Text(category.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(selectedCategory == category ? .white : .primary)
                            
                            Text(category.subtitle)
                                .font(.system(size: 10))
                                .foregroundColor(selectedCategory == category ? .white.opacity(0.8) : .secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(selectedCategory == category
                                      ? category.color
                                      : Color.secondary.opacity(0.08))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 24)
    }
    
    // MARK: - Challenge Type Picker
    
    private var challengeTypeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Challenge")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
            
            VStack(spacing: 6) {
                ForEach(selectedCategory.challengeTypes, id: \.self) { type in
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedBaseType = type
                            updateTargetForType(type)
                        }
                    }) {
                        HStack(spacing: 12) {
                            Text(type.emoji)
                                .font(.system(size: 24))
                                .frame(width: 36)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(type.displayName)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.primary)
                                
                                Text(type.shortDescription)
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            if selectedBaseType == type {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(selectedCategory.color)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(selectedBaseType == type
                                      ? selectedCategory.color.opacity(0.08)
                                      : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Color.secondary.opacity(0.05))
            .cornerRadius(14)
        }
        .padding(.horizontal, 24)
    }
    
    // MARK: - Goal Mode
    
    private var goalModeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Goal Mode")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
            
            VStack(spacing: 6) {
                ForEach(GoalMode.allCases, id: \.self) { mode in
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            goalMode = mode
                            if mode == .competitive {
                                // No target needed
                            } else if mode == .streak {
                                targetValue = "7"
                            } else {
                                targetValue = String(selectedBaseType.defaultTarget)
                            }
                        }
                    }) {
                        HStack(spacing: 10) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(goalMode == mode ? .white : selectedCategory.color)
                                .frame(width: 28)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.rawValue)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(goalMode == mode ? .white : .primary)
                                
                                Text(mode.description)
                                    .font(.system(size: 12))
                                    .foregroundColor(goalMode == mode ? .white.opacity(0.8) : .secondary)
                            }
                            
                            Spacer()
                            
                            if goalMode == mode {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(.white)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(goalMode == mode
                                      ? selectedCategory.color
                                      : Color.secondary.opacity(0.08))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 24)
    }
    
    // MARK: - Target
    
    @ViewBuilder
    private var targetSection: some View {
        if goalMode == .competitive {
            // No target input needed — competitive is purely leaderboard-based
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 8) {
                if goalMode == .streak {
                    Text("Streak Target (days)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                    
                    TextField("e.g., 7", text: $targetValue)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(12)
                } else if selectedBaseType.isTimeType {
                    Text("Target Time")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                    
                    DatePicker(
                        selectedBaseType == .wakeTime ? "Wake Up Time" : "Sleep Time",
                        selection: $targetTime,
                        displayedComponents: [.hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                    .padding(12)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(12)
                } else {
                    Text("Target (\(selectedBaseType.unit))")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                    
                    TextField("e.g., \(selectedBaseType.defaultTarget)", text: $targetValue)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color.secondary.opacity(0.1))
                        .cornerRadius(12)
                }
            }
            .padding(.horizontal, 24)
        }
    }
    
    // MARK: - Preview
    
    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Preview")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
            
            HStack(spacing: 12) {
                Text(resolvedChallengeType.emoji)
                    .font(.system(size: 32))
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(challengeTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                    
                    Text(challengeDescription)
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(selectedCategory.color.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(selectedCategory.color.opacity(0.15), lineWidth: 1)
                    )
            )
        }
        .padding(.horizontal, 24)
    }
    
    // MARK: - Participants
    
    private var participantSection: some View {
        Group {
            if viewModel.familyMembers.count > 1 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Participants")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                    
                    VStack(spacing: 6) {
                        ForEach(viewModel.familyMembers) { member in
                            Button(action: {
                                if selectedParticipantIds.contains(member.id) {
                                    if selectedParticipantIds.count > 1 {
                                        selectedParticipantIds.remove(member.id)
                                    }
                                } else {
                                    selectedParticipantIds.insert(member.id)
                                }
                            }) {
                                HStack(spacing: 10) {
                                    Image(systemName: selectedParticipantIds.contains(member.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20))
                                        .foregroundColor(selectedParticipantIds.contains(member.id) ? selectedCategory.color : .secondary)
                                    
                                    Text(member.avatar)
                                        .font(.system(size: 20))
                                    
                                    Text(member.name)
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundColor(.primary)
                                    
                                    if member.isCurrentUser {
                                        Text("You")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(selectedCategory.color)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(selectedCategory.color.opacity(0.1))
                                            .cornerRadius(6)
                                    }
                                    
                                    Spacer()
                                }
                                .padding(10)
                                .background(selectedParticipantIds.contains(member.id) ? selectedCategory.color.opacity(0.05) : Color.clear)
                                .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(Color.secondary.opacity(0.05))
                    .cornerRadius(12)
                }
                .padding(.horizontal, 24)
            }
        }
    }
    
    // MARK: - End Date
    
    private var endDateSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("End Date")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.primary)
            
            DatePicker(
                "End Date",
                selection: $endDate,
                in: Date()...,
                displayedComponents: [.date]
            )
            .datePickerStyle(.compact)
            .padding(12)
            .background(Color.secondary.opacity(0.1))
            .cornerRadius(12)
        }
        .padding(.horizontal, 24)
    }
    
    // MARK: - Actions
    
    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button(action: { createChallenge() }) {
                Text("Create Challenge")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        LinearGradient(
                            colors: [selectedCategory.color, selectedCategory.color.opacity(0.7)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(24)
            }
            .disabled(!isValidInput)
            .opacity(isValidInput ? 1.0 : 0.6)
            
            Button(action: { dismiss() }) {
                Text("Cancel")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.secondary.opacity(0.1))
                    .cornerRadius(24)
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 32)
    }
    
    // MARK: - Helpers
    
    private var isValidInput: Bool {
        if goalMode == .competitive { return true }
        if goalMode == .streak {
            guard let days = Int(targetValue), days > 0 else { return false }
            return true
        }
        if selectedBaseType.isTimeType { return true }
        guard let target = Int(targetValue), target > 0 else { return false }
        return true
    }
    
    private func updateTargetForType(_ type: ChallengeType) {
        if type.isTimeType {
            let defaultMinutes = type.defaultTarget
            let hour = defaultMinutes / 60
            let minute = defaultMinutes % 60
            targetTime = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
        } else if goalMode == .streak {
            targetValue = "7"
        } else {
            targetValue = String(type.defaultTarget)
        }
    }
    
    private func createChallenge() {
        let target: Int
        if goalMode == .competitive {
            target = 0
        } else if goalMode == .streak {
            guard let days = Int(targetValue), days > 0 else { return }
            target = days
        } else if selectedBaseType.isTimeType {
            let hour = Calendar.current.component(.hour, from: targetTime)
            let minute = Calendar.current.component(.minute, from: targetTime)
            target = hour * 60 + minute
        } else {
            guard let targetInt = Int(targetValue), targetInt > 0 else { return }
            target = targetInt
        }
        
        let finalType = resolvedChallengeType
        let title = finalType.generateTitle(target: target, targetType: resolvedTargetType)
        let description = finalType.generateDescription(target: target, targetType: resolvedTargetType)
        let emoji = finalType.emoji
        
        let participantIds = selectedParticipantIds.isEmpty
            ? viewModel.familyMembers.map { $0.id }
            : Array(selectedParticipantIds)
        
        viewModel.createChallenge(
            title: title,
            description: description,
            emoji: emoji,
            challengeType: finalType,
            targetValue: target,
            targetType: resolvedTargetType,
            participants: participantIds,
            endDate: endDate
        )
        
        dismiss()
    }
}

// MARK: - Preview
struct CreateChallengeModal_Previews: PreviewProvider {
    static var previews: some View {
        CreateChallengeModal(viewModel: FamilyModeViewModel())
    }
}
