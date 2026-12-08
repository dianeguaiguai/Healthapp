import SwiftUI

// MARK: - Coach Onboarding (3 steps)
// 1. Health vision: a core value (or the person's own words), what a good day looks like,
//    and why it matters to them
// 2. Rhythm: usual wake time + Apple Health access
// 3. First micro-habit with two MI rulers (importance, confidence). The rulers open a
//    short reflection ("Why a 6 and not a 3?"); they are never a pass/fail gate.
//
// Replaces the legacy OnboardingFlowView when CoachRedesignFlags.coachOnboardingEnabled is on.

// MARK: - Stored answers
enum CoachProfileKeys {
    static let coreValue = "coach.coreValue"
    static let customValueText = "coach.customValueText"
    static let healthVision = "coach.healthVision"
    static let visionWhy = "coach.visionWhy"
    static let visionUpdatedAt = "coach.visionUpdatedAt"

    static let firstHabitId = "coach.firstHabitId"
    static let firstHabitStartDate = "coach.firstHabitStartDate"
    static let firstHabitImportance = "coach.firstHabitImportance"
    static let firstHabitImportanceReason = "coach.firstHabitImportanceReason"
    static let firstHabitConfidence = "coach.firstHabitConfidence"
    static let firstHabitConfidenceReason = "coach.firstHabitConfidenceReason"
    static let firstHabitUsesSmallerVersion = "coach.firstHabitUsesSmallerVersion"
}

// MARK: - Core value
enum CoachCoreValue: String, CaseIterable, Identifiable {
    case family
    case creativity
    case lightness
    case calm
    case other

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .family: return "Being present for my family"
        case .creativity: return "Focused, creative work"
        case .lightness: return "Feeling light in my body"
        case .calm: return "Inner calm"
        case .other: return "Something else (in my own words)"
        }
    }

    var icon: String {
        switch self {
        case .family: return "heart.fill"
        case .creativity: return "lightbulb.fill"
        case .lightness: return "figure.walk"
        case .calm: return "leaf.fill"
        case .other: return "pencil"
        }
    }

    /// Two small starting habits that fit this value (ids match the content library).
    var suggestedHabits: [CoachMicroHabit] {
        switch self {
        case .family: return [.morningLight, .lighterDinner]
        case .creativity: return [.coffeeCutoff, .afternoonWalk]
        case .lightness: return [.afternoonWalk, .lighterDinner]
        case .calm: return [.breathing478, .coolDarkBedroom]
        case .other: return [.morningLight, .breathing478]
        }
    }
}

// MARK: - Micro-habit
struct CoachMicroHabit: Identifiable, Equatable {
    let id: String
    let title: LocalizedStringKey
    let smallerTitle: LocalizedStringKey
    let why: LocalizedStringKey

    static func == (lhs: CoachMicroHabit, rhs: CoachMicroHabit) -> Bool { lhs.id == rhs.id }

    static let morningLight = CoachMicroHabit(
        id: "SLP-01",
        title: "Spend 10 minutes outside or by a window within an hour of waking",
        smallerTitle: "Open the curtains and have breakfast facing the window",
        why: "Morning light tells your body the day has started, so you feel sleepy sooner at night."
    )
    static let coffeeCutoff = CoachMicroHabit(
        id: "SLP-04",
        title: "No coffee or strong tea after 2 pm",
        smallerTitle: "After 2 pm, have half a cup or switch to decaf",
        why: "Caffeine keeps working for hours, so an afternoon cup can push back your bedtime."
    )
    static let afternoonWalk = CoachMicroHabit(
        id: "SLP-05",
        title: "When the afternoon slump hits, walk outside for 5 minutes",
        smallerTitle: "Stand by a window and stretch for 2 minutes",
        why: "Light and movement help you through the afternoon dip without affecting tonight's sleep."
    )
    static let lighterDinner = CoachMicroHabit(
        id: "SLP-06",
        title: "Try finishing your last big meal 3 hours before bed",
        smallerTitle: "Make dinner about a third smaller",
        why: "Digestion affects body temperature and falling asleep. See if it makes a difference for you."
    )
    static let breathing478 = CoachMicroHabit(
        id: "SLP-07",
        title: "Before bed, do 4 rounds of 4-7-8 breathing",
        smallerTitle: "Do 1 round, or simply slow down your exhale",
        why: "A longer exhale helps your body switch into rest mode. Stop if you feel dizzy."
    )
    static let coolDarkBedroom = CoachMicroHabit(
        id: "SLP-08",
        title: "Tonight, make your bedroom a little cooler and darker",
        smallerTitle: "Put your phone face down, out of reach",
        why: "Cool and dark makes it easier to reach deep sleep."
    )

    static let all: [CoachMicroHabit] = [
        .morningLight, .coffeeCutoff, .afternoonWalk, .lighterDinner, .breathing478, .coolDarkBedroom
    ]

    static func find(id: String?) -> CoachMicroHabit? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }
}

// MARK: - Shared vision form (used in onboarding and in Profile)
struct HealthVisionForm: View {
    @Binding var selectedValue: CoachCoreValue?
    @Binding var customValueText: String
    @Binding var vision: String
    @Binding var why: String

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("If you had more energy three months from now, what would you most like to use it for?")
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

            ForEach(CoachCoreValue.allCases) { value in
                Button {
                    HapticManager.shared.impact(style: .light)
                    selectedValue = value
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: value.icon)
                            .font(.title3)
                            .frame(width: 28)
                        Text(value.title)
                            .font(.body.weight(.medium))
                            .multilineTextAlignment(.leading)
                        Spacer()
                        if selectedValue == value {
                            Image(systemName: "checkmark.circle.fill")
                        }
                    }
                    .foregroundStyle(selectedValue == value ? Color.white : Color.primary)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(selectedValue == value ? Color.crystalBlue : Color.white.opacity(0.8))
                    )
                }
                .buttonStyle(.plain)
            }

            if selectedValue == .other {
                TextField("In a few words, what matters most to you?", text: $customValueText, axis: .vertical)
                    .lineLimit(1...3)
                    .textFieldStyle(.roundedBorder)
            }

            if selectedValue != nil {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your health vision")
                        .font(.headline)
                    Text("Picture a good day three months from now. What are you doing, and how do you feel?")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    TextField("For example: I wake up rested and have the patience to play with my kids after work.", text: $vision, axis: .vertical)
                        .lineLimit(2...5)
                        .textFieldStyle(.roundedBorder)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Why is this important to you?")
                        .font(.headline)
                    TextField("In your own words", text: $why, axis: .vertical)
                        .lineLimit(2...5)
                        .textFieldStyle(.roundedBorder)
                }
            }

            Text("You can change this any time in Settings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// True when the form has what the coach needs.
    static func isComplete(value: CoachCoreValue?, customValueText: String, vision: String, why: String) -> Bool {
        guard let value else { return false }
        if value == .other && customValueText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return false
        }
        return !vision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Saves the vision answers.
    static func save(value: CoachCoreValue?, customValueText: String, vision: String, why: String) {
        let defaults = UserDefaults.standard
        defaults.set(value?.rawValue, forKey: CoachProfileKeys.coreValue)
        defaults.set(value == .other ? customValueText.trimmingCharacters(in: .whitespacesAndNewlines) : "",
                     forKey: CoachProfileKeys.customValueText)
        defaults.set(vision.trimmingCharacters(in: .whitespacesAndNewlines), forKey: CoachProfileKeys.healthVision)
        defaults.set(why.trimmingCharacters(in: .whitespacesAndNewlines), forKey: CoachProfileKeys.visionWhy)
        defaults.set(Date(), forKey: CoachProfileKeys.visionUpdatedAt)
    }
}

// MARK: - Onboarding view
struct CoachOnboardingView: View {
    @Binding var isFirstTime: Bool
    @ObservedObject private var userPreferences = UserPreferencesManager.shared

    @State private var step = 0

    // Step 1
    @State private var selectedValue: CoachCoreValue?
    @State private var customValueText = ""
    @State private var vision = ""
    @State private var why = ""

    // Step 2
    @State private var wakeTime: Date
    @State private var healthAccessRequested = false
    @State private var isRequestingHealth = false

    // Step 3
    @State private var selectedHabit: CoachMicroHabit?
    @State private var showWhy = false
    @State private var importance: Double = 5
    @State private var importanceReason = ""
    @State private var confidence: Double = 5
    @State private var confidenceReason = ""
    @State private var useSmallerVersion = false

    private let totalSteps = 3

    init(isFirstTime: Binding<Bool>) {
        _isFirstTime = isFirstTime
        _wakeTime = State(initialValue: UserPreferencesManager.shared.wakeTime)
    }

    var body: some View {
        VStack(spacing: 0) {
            stepIndicator
                .padding(.top, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    switch step {
                    case 0:
                        HealthVisionForm(
                            selectedValue: $selectedValue,
                            customValueText: $customValueText,
                            vision: $vision,
                            why: $why
                        )
                    case 1:
                        rhythmStep
                    default:
                        habitStep
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)

            navigationButtons
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
        .background(
            LinearGradient(
                gradient: Gradient(colors: [Color.gradientStart, Color.gradientEnd]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .animation(.easeInOut(duration: 0.25), value: step)
    }

    // MARK: Step indicator
    private var stepIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<totalSteps, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? Color.crystalBlue : Color.gray.opacity(0.25))
                    .frame(width: index == step ? 28 : 10, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(step + 1) of \(totalSteps)"))
    }

    // MARK: Step 2 - Rhythm
    private var rhythmStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("When do you usually wake up?")
                .font(.title2.weight(.semibold))

            DatePicker("Usual wake time", selection: $wakeTime, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.8)))

            VStack(alignment: .leading, spacing: 10) {
                Text("Apple Health (optional)")
                    .font(.headline)
                Text("If you allow it, the app quietly reads your sleep and steps so you don't have to log them. Your health data stays on your device.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    requestHealthAccess()
                } label: {
                    HStack {
                        if isRequestingHealth {
                            ProgressView()
                        } else {
                            Image(systemName: healthAccessRequested ? "checkmark.circle.fill" : "heart.text.square")
                        }
                        Text(healthAccessRequested ? "Apple Health connected" : "Connect Apple Health")
                    }
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.bordered)
                .disabled(isRequestingHealth || healthAccessRequested)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.8)))
        }
    }

    // MARK: Step 3 - First micro-habit
    private var habitStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Pick one small thing to try this week")
                .font(.title2.weight(.semibold))

            ForEach((selectedValue ?? .calm).suggestedHabits) { habit in
                Button {
                    HapticManager.shared.impact(style: .light)
                    selectedHabit = habit
                    useSmallerVersion = false
                    showWhy = false
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: selectedHabit == habit ? "checkmark.circle.fill" : "circle")
                        Text(habit.title)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .foregroundStyle(selectedHabit == habit ? Color.white : Color.primary)
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(selectedHabit == habit ? Color.crystalBlue : Color.white.opacity(0.8))
                    )
                }
                .buttonStyle(.plain)
            }

            if let habit = selectedHabit {
                // Ask-Tell-Ask: the reason is only shown if the person wants it
                Button {
                    showWhy.toggle()
                } label: {
                    Label(showWhy ? "Hide why" : "Want to know why this helps?", systemImage: "questionmark.circle")
                        .font(.subheadline)
                }
                if showWhy {
                    Text(habit.why)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ruler(
                    question: "How important is this to you right now?",
                    value: $importance,
                    followUp: importanceFollowUp,
                    reason: $importanceReason
                )

                ruler(
                    question: "How confident are you that you can do this most days this week?",
                    value: $confidence,
                    followUp: confidenceFollowUp,
                    reason: $confidenceReason
                )

                if confidence < 7 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Small steps that feel doable tend to stick. Would a smaller version suit you better this week?")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                        Toggle(isOn: $useSmallerVersion) {
                            Text(habit.smallerTitle)
                                .font(.subheadline.weight(.medium))
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.8)))
                }
            }
        }
    }

    // MI follow-ups: ask why the number is not lower, which invites the person's own reasons.
    private var importanceFollowUp: String {
        let score = Int(importance)
        if score == 0 {
            return String(localized: "What would need to change for this to matter a little more?")
        }
        return String(localized: "Why a \(score) and not a \(max(score - 3, 0))?")
    }

    private var confidenceFollowUp: String {
        let score = Int(confidence)
        if score >= 10 {
            return String(localized: "What makes you so sure you can do it?")
        }
        if score == 0 {
            return String(localized: "What would help you feel even a little more able to try?")
        }
        return String(localized: "Why a \(score) and not a \(max(score - 3, 0))? And what would move it up one point?")
    }

    private func ruler(question: LocalizedStringKey, value: Binding<Double>, followUp: String, reason: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(question)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("0")
                Slider(value: value, in: 0...10, step: 1)
                Text("10")
            }
            .font(.caption)

            Text("\(Int(value.wrappedValue)) / 10")
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity)

            Text(followUp)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("Optional", text: reason, axis: .vertical)
                .lineLimit(1...3)
                .textFieldStyle(.roundedBorder)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.5)))
    }

    // MARK: Navigation
    private var canContinue: Bool {
        switch step {
        case 0:
            return HealthVisionForm.isComplete(value: selectedValue, customValueText: customValueText, vision: vision, why: why)
        case 1:
            return !isRequestingHealth
        default:
            return selectedHabit != nil
        }
    }

    private var navigationButtons: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button("Back") {
                    step -= 1
                }
                .buttonStyle(.bordered)
            }

            Button {
                if step < totalSteps - 1 {
                    step += 1
                } else {
                    finish()
                }
            } label: {
                Text(step < totalSteps - 1 ? "Continue" : "Start")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.crystalBlue)
            .disabled(!canContinue)
        }
    }

    // MARK: Actions
    private func requestHealthAccess() {
        isRequestingHealth = true
        Task { @MainActor in
            _ = await PermissionManagerV2.shared.requestHealthKitPermission()
            // HealthKit never says whether reading was allowed, so we only record that we asked.
            healthAccessRequested = true
            isRequestingHealth = false
        }
    }

    private func finish() {
        HealthVisionForm.save(value: selectedValue, customValueText: customValueText, vision: vision, why: why)

        let defaults = UserDefaults.standard
        if let habit = selectedHabit {
            defaults.set(habit.id, forKey: CoachProfileKeys.firstHabitId)
            // Start date lets us later compare the confidence score with what actually happened in 7 days.
            defaults.set(Date(), forKey: CoachProfileKeys.firstHabitStartDate)
            defaults.set(Int(importance), forKey: CoachProfileKeys.firstHabitImportance)
            defaults.set(importanceReason.trimmingCharacters(in: .whitespacesAndNewlines), forKey: CoachProfileKeys.firstHabitImportanceReason)
            defaults.set(Int(confidence), forKey: CoachProfileKeys.firstHabitConfidence)
            defaults.set(confidenceReason.trimmingCharacters(in: .whitespacesAndNewlines), forKey: CoachProfileKeys.firstHabitConfidenceReason)
            defaults.set(confidence < 7 && useSmallerVersion, forKey: CoachProfileKeys.firstHabitUsesSmallerVersion)
        }

        userPreferences.wakeTime = wakeTime
        // Until the person tells us otherwise, assume about 8 hours of sleep.
        if let bedtime = Calendar.current.date(byAdding: .hour, value: -8, to: wakeTime) {
            userPreferences.sleepTime = bedtime
        }

        userPreferences.completeOnboarding()
        isFirstTime = false
    }
}

// MARK: - Edit vision later (Profile → My Health Vision)
struct HealthVisionEditView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedValue: CoachCoreValue?
    @State private var customValueText: String
    @State private var vision: String
    @State private var why: String

    init() {
        let defaults = UserDefaults.standard
        _selectedValue = State(initialValue: CoachCoreValue(rawValue: defaults.string(forKey: CoachProfileKeys.coreValue) ?? ""))
        _customValueText = State(initialValue: defaults.string(forKey: CoachProfileKeys.customValueText) ?? "")
        _vision = State(initialValue: defaults.string(forKey: CoachProfileKeys.healthVision) ?? "")
        _why = State(initialValue: defaults.string(forKey: CoachProfileKeys.visionWhy) ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                HealthVisionForm(
                    selectedValue: $selectedValue,
                    customValueText: $customValueText,
                    vision: $vision,
                    why: $why
                )
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("My Health Vision")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        HealthVisionForm.save(value: selectedValue, customValueText: customValueText, vision: vision, why: why)
                        dismiss()
                    }
                    .disabled(!HealthVisionForm.isComplete(value: selectedValue, customValueText: customValueText, vision: vision, why: why))
                }
            }
        }
    }
}

#Preview {
    CoachOnboardingView(isFirstTime: .constant(true))
}
