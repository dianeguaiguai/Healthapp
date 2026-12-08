import SwiftUI

// MARK: - Coach Onboarding (3 steps)
// 1. Core value: what the person wants their energy for
// 2. Rhythm: usual wake time + Apple Health access
// 3. First micro-habit, with a 0-10 confidence ruler
//
// Replaces the legacy OnboardingFlowView when CoachRedesignFlags.coachOnboardingEnabled is on.

// MARK: - Stored answers
enum CoachProfileKeys {
    static let coreValue = "coach.coreValue"
    static let firstHabitId = "coach.firstHabitId"
    static let firstHabitConfidence = "coach.firstHabitConfidence"
    static let firstHabitUsesSmallerVersion = "coach.firstHabitUsesSmallerVersion"
}

// MARK: - Core value
enum CoachCoreValue: String, CaseIterable, Identifiable {
    case family
    case creativity
    case lightness
    case calm

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .family: return "Being present for my family"
        case .creativity: return "Focused, creative work"
        case .lightness: return "Feeling light in my body"
        case .calm: return "Inner calm"
        }
    }

    var icon: String {
        switch self {
        case .family: return "heart.fill"
        case .creativity: return "lightbulb.fill"
        case .lightness: return "figure.walk"
        case .calm: return "leaf.fill"
        }
    }

    /// Two small starting habits that fit this value (ids match the content library).
    var suggestedHabits: [CoachMicroHabit] {
        switch self {
        case .family: return [.morningLight, .lighterDinner]
        case .creativity: return [.coffeeCutoff, .afternoonWalk]
        case .lightness: return [.afternoonWalk, .lighterDinner]
        case .calm: return [.breathing478, .coolDarkBedroom]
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
}

// MARK: - View
struct CoachOnboardingView: View {
    @Binding var isFirstTime: Bool
    @ObservedObject private var userPreferences = UserPreferencesManager.shared

    @State private var step = 0
    @State private var selectedValue: CoachCoreValue?
    @State private var wakeTime: Date
    @State private var healthAccessRequested = false
    @State private var isRequestingHealth = false
    @State private var selectedHabit: CoachMicroHabit?
    @State private var confidence: Double = 7
    @State private var useSmallerVersion = false
    @State private var showWhy = false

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
                    case 0: valueStep
                    case 1: rhythmStep
                    default: habitStep
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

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

    // MARK: Step 1 - Core value
    private var valueStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("If you had more energy three months from now, what would you most like to use it for?")
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

            ForEach(CoachCoreValue.allCases) { value in
                Button {
                    HapticManager.shared.impact(style: .light)
                    selectedValue = value
                    selectedHabit = nil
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
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(selectedValue == value ? Color.crystalBlue : Color.white.opacity(0.8))
                    )
                }
                .buttonStyle(.plain)
            }

            Text("You can change this any time.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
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
                    confidence = 7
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

                confidenceRuler(for: habit)
            }
        }
    }

    private func confidenceRuler(for habit: CoachMicroHabit) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("How confident are you that you can do this most days this week?")
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Text("0")
                Slider(value: $confidence, in: 0...10, step: 1)
                Text("10")
            }
            .font(.caption)

            Text("\(Int(confidence)) / 10")
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity)

            if confidence < 7 {
                VStack(alignment: .leading, spacing: 8) {
                    Text("That's honest, thank you. Small steps that feel doable tend to stick. Want to try a smaller version?")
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
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.5)))
    }

    // MARK: Navigation
    private var canContinue: Bool {
        switch step {
        case 0: return selectedValue != nil
        case 1: return !isRequestingHealth
        default: return selectedHabit != nil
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
        let defaults = UserDefaults.standard
        if let value = selectedValue {
            defaults.set(value.rawValue, forKey: CoachProfileKeys.coreValue)
        }
        if let habit = selectedHabit {
            defaults.set(habit.id, forKey: CoachProfileKeys.firstHabitId)
            defaults.set(Int(confidence), forKey: CoachProfileKeys.firstHabitConfidence)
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

#Preview {
    CoachOnboardingView(isFirstTime: .constant(true))
}
