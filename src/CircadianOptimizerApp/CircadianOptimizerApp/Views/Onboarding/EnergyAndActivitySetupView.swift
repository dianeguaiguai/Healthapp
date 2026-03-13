import SwiftUI

// MARK: - Energy and Activity Setup View
/// Combines energy patterns, activity requirements, energy baselines, and dopamine baselines into swipeable cards
struct EnergyAndActivitySetupView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @State private var currentCard: Int = 0
    
    private let totalCards = 4
    
    var body: some View {
        VStack(spacing: 24) {
            // Header with back button
            HStack {
                Button(action: onBack) {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 40, height: 40)
                        .shadow(radius: 4)
                        .overlay(
                            Image(systemName: "chevron.left")
                                .foregroundColor(.primary)
                        )
                }
                Spacer()
            }
            .padding(.horizontal)
            
            // Title
            VStack(alignment: .leading, spacing: 8) {
                Text("Your energy & activity profile")
                    .font(.title2)
                    .fontWeight(.bold)
                Text("Swipe through to set your preferences")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            
            // Page indicators
            HStack(spacing: 8) {
                ForEach(Array(0..<totalCards), id: \.self) { index in
                    Capsule()
                        .fill(currentCard == index ? Color.purple : Color.gray.opacity(0.3))
                        .frame(width: currentCard == index ? 32 : 8, height: 8)
                        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: currentCard)
                }
            }
            .padding(.vertical)
            
            // Cards
            TabView(selection: $currentCard) {
                // Card 1: Energy Problem Identification
                EnergyProblemIdentificationCard()
                    .tag(0)
                
                // Card 2: Activity Requirements
                ActivityRequirementsCard()
                    .tag(1)
                
                // Card 3: Activity Energy Baselines
                ActivityEnergyBaselinesCard()
                    .tag(2)
                
                // Card 4: Dopamine Baselines
                DopamineBaselinesCard()
                    .tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: currentCard)
            
            // Navigation buttons
            HStack(spacing: 12) {
                if currentCard > 0 {
                    Button(action: {
                        withAnimation {
                            currentCard -= 1
                        }
                        HapticManager.shared.impact(style: .light)
                    }) {
                        Text("Previous")
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(16)
                    }
                }
                
                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    if currentCard < totalCards - 1 {
                        withAnimation {
                            currentCard += 1
                        }
                    } else {
                        onNext()
                    }
                }) {
                    Text(currentCard < totalCards - 1 ? "Next Card" : "Continue")
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            LinearGradient(
                                colors: [Color.purple, Color.blue],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(16)
                        .shadow(radius: 8)
                }
            }
            .padding(.horizontal)
        }
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.05), Color.purple.opacity(0.05), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
    }
}

// MARK: - Energy Problem Identification Card
struct EnergyProblemIdentificationCard: View {
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @State private var selectedProblems: Set<OnboardingEnergyProblem> = []

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                headerSection
                problemOptionsSection
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .onAppear {
            loadExistingData()
        }
        .onDisappear {
            saveData()
        }
    }

    private var headerSection: some View {
        VStack(spacing: 12) {
            Text("⚡")
                .font(.system(size: 50))

            Text("What are the energy problems you want to solve?")
                .font(.title3)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)

            Text("Select all that apply")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var problemOptionsSection: some View {
        VStack(spacing: 12) {
            ForEach(OnboardingEnergyProblem.allCases, id: \.self) { problem in
                ProblemOptionCard(
                    problem: problem,
                    isSelected: selectedProblems.contains(problem)
                ) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                        if selectedProblems.contains(problem) {
                            selectedProblems.remove(problem)
                        } else {
                            selectedProblems.insert(problem)
                        }
                    }
                    HapticManager.shared.impact(style: .light)
                }
            }
        }
    }

    private func saveData() {
        guard !selectedProblems.isEmpty else { return }

        // Primary problem = first in enum order
        let ordered = OnboardingEnergyProblem.allCases.filter { selectedProblems.contains($0) }
        onboardingManager.primaryEnergyProblem = ordered.first

        // Union peak/low hours from all selected problems
        var peakSet: Set<Int> = []
        var lowSet:  Set<Int> = []
        for problem in ordered {
            let (peaks, lows) = inferEnergyPatterns(from: problem)
            peaks.forEach { peakSet.insert($0) }
            lows.forEach  { lowSet.insert($0) }
        }
        onboardingManager.personalEnergyPeaks = Array(peakSet).sorted()
        onboardingManager.personalEnergySlugs = Array(lowSet).sorted()

        AppLogger.info("[ONBOARDING] Saved \(ordered.count) energy problems, \(peakSet.count) peak hours, \(lowSet.count) low hours", category: .general)
    }

    private func loadExistingData() {
        if let problem = onboardingManager.primaryEnergyProblem {
            selectedProblems.insert(problem)
        }
    }
    
    // Infer peak and low energy hours based on the selected problem
    private func inferEnergyPatterns(from problem: OnboardingEnergyProblem) -> (peakHours: [Int], lowHours: [Int]) {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        
        switch problem {
        case .afternoonDip:
            // Peak: morning (2-4 hours after wake), Low: afternoon (6-8 hours after wake)
            let peakHours = [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 4) % 24]
            let lowHours = [(wakeHour + 6) % 24, (wakeHour + 7) % 24, (wakeHour + 8) % 24]
            return (peakHours, lowHours)
            
        case .morningSluggish:
            // Peak: afternoon (6-8 hours after wake), Low: morning (0-2 hours after wake)
            let peakHours = [(wakeHour + 6) % 24, (wakeHour + 7) % 24, (wakeHour + 8) % 24]
            let lowHours = [wakeHour % 24, (wakeHour + 1) % 24, (wakeHour + 2) % 24]
            return (peakHours, lowHours)
            
        case .inconsistentEnergy:
            // Peak: morning (2-4 hours after wake), Low: scattered (afternoon and evening dips)
            let peakHours = [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 4) % 24]
            let lowHours = [(wakeHour + 6) % 24, (wakeHour + 7) % 24, (wakeHour + 12) % 24, (wakeHour + 13) % 24]
            return (peakHours, lowHours)
            
        case .lowOverallEnergy:
            // Peak: minimal (just morning), Low: most of the day
            let peakHours = [(wakeHour + 2) % 24, (wakeHour + 3) % 24]
            let lowHours = Array((wakeHour + 4)..<(wakeHour + 16)).map { $0 % 24 }
            return (peakHours, lowHours)
            
        case .eveningCrash:
            // Peak: morning and afternoon (2-4 and 6-8 hours after wake), Low: evening (12+ hours after wake)
            let peakHours = [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 6) % 24, (wakeHour + 7) % 24]
            let lowHours = Array((wakeHour + 12)..<(wakeHour + 16)).map { $0 % 24 }
            return (peakHours, lowHours)
            
        case .postMealSlump:
            // Peak: morning (2-4 hours after wake), Low: after typical meal times (5-6, 12-13 hours after wake)
            let peakHours = [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 4) % 24]
            let lowHours = [(wakeHour + 5) % 24, (wakeHour + 6) % 24, (wakeHour + 12) % 24, (wakeHour + 13) % 24]
            return (peakHours, lowHours)
            
        case .noMajorProblem:
            // Peak: typical circadian peaks (2-4 and 6-8 hours after wake), Low: minimal
            let peakHours = [(wakeHour + 2) % 24, (wakeHour + 3) % 24, (wakeHour + 6) % 24, (wakeHour + 7) % 24]
            let lowHours: [Int] = [] // No major low energy periods
            return (peakHours, lowHours)
        }
    }
}

// MARK: - Problem Option Card
struct ProblemOptionCard: View {
    let problem: OnboardingEnergyProblem
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(problem.color.opacity(isSelected ? 0.2 : 0.1))
                        .frame(width: 50, height: 50)
                    
                    Image(systemName: problem.icon)
                        .font(.title3)
                        .foregroundColor(problem.color)
                }
                
                Text(problem.title)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(problem.color)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? problem.color.opacity(0.1) : Color(.systemGray6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(isSelected ? problem.color : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Activity Requirements Card
struct ActivityRequirementsCard: View {
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @State private var selectedActivities: Set<String> = []
    
    let activities = [
        (id: FocusBlockType.deepWork.rawValue, icon: "brain.head.profile", title: "Deep Work", description: "Coding, writing, analysis"),
        (id: FocusBlockType.creative.rawValue, icon: "paintbrush.fill", title: "Creative Work", description: "Design, brainstorming"),
        (id: FocusBlockType.learning.rawValue, icon: "book.fill", title: "Learning", description: "Study, courses, research"),
        (id: FocusBlockType.meeting.rawValue, icon: "person.3.fill", title: "Meetings", description: "Collaboration, discussions"),
        (id: FocusBlockType.admin.rawValue, icon: "folder.fill", title: "Administrative", description: "Email, paperwork"),
        (id: FocusBlockType.exercise.rawValue, icon: "figure.run", title: "Physical Exercise", description: "Workout, sports")
    ]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title (smaller title)
                VStack(spacing: 12) {
                    Text("🎯")
                        .font(.system(size: 50))
                    
                    Text("Activity Requirements")
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    Text("Which activities need your HIGHEST energy?")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // Selection count
                if !selectedActivities.isEmpty {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("\(selectedActivities.count) of 3 selected")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(.green)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(8)
                }
                
                // Activity grid
                VStack(spacing: 12) {
                    ForEach(activities, id: \.id) { activity in
                        ActivityButton(
                            icon: activity.icon,
                            title: activity.title,
                            description: activity.description,
                            isSelected: selectedActivities.contains(activity.id),
                            isDisabled: !selectedActivities.contains(activity.id) && selectedActivities.count >= 3
                        ) {
                            toggleActivity(activity.id)
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .onAppear {
            loadExistingData()
        }
        .onDisappear {
            saveData()
        }
    }
    
    private func toggleActivity(_ id: String) {
        if selectedActivities.contains(id) {
            selectedActivities.remove(id)
        } else if selectedActivities.count < 3 {
            selectedActivities.insert(id)
        }
        HapticManager.shared.impact(style: .medium)
    }
    
    private func saveData() {
        onboardingManager.highEnergyActivities = Array(selectedActivities)
    }
    
    private func loadExistingData() {
        selectedActivities = Set(onboardingManager.highEnergyActivities)
    }
}

// MARK: - Activity Energy Baselines Card
struct ActivityEnergyBaselinesCard: View {
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @StateObject private var viewModel = SimplifiedActivityEnergyBaselinesViewModel()
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title (smaller title)
                VStack(spacing: 12) {
                    Text("📊")
                        .font(.system(size: 50))
                    
                    Text("Energy Baselines")
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    Text("Fine-tune your top activities")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // Activity cards
                if viewModel.selectedActivities.isEmpty {
                    VStack(spacing: 16) {
                        HStack {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(.blue)
                            Text("No high-energy activities selected. We'll use default settings.")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(12)
                    }
                } else {
                    VStack(spacing: 16) {
                        ForEach(viewModel.selectedActivities, id: \.self) { activity in
                            SimplifiedActivityEnergyCard(
                                activity: activity,
                                baseline: viewModel.getBaseline(for: activity),
                                onUpdate: { updated in
                                    viewModel.updateBaseline(for: activity, baseline: updated)
                                }
                            )
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .onDisappear {
            viewModel.saveAndDismiss()
        }
    }
}

// MARK: - Dopamine Baselines Card
struct DopamineBaselinesCard: View {
    @ObservedObject private var onboardingManager = UserPreferencesManager.shared
    @StateObject private var viewModel = DopamineOnboardingViewModel()
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Icon and title (smaller title)
                VStack(spacing: 12) {
                    Text("🧠")
                        .font(.system(size: 50))
                    
                    Text("Focus Patterns")
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    Text("Understand your focus patterns")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                
                // Questions
                VStack(spacing: 16) {
                    DopamineQuestionCard(
                        title: "The \"Runner's High\" Sensitivity",
                        subtitle: "After a 20-minute moderate workout (like a brisk walk or light jog), how do you typically feel?",
                        options: [
                            ("exhausted", "Exhausted and drained.", "😴"),
                            ("same", "About the same.", "😐"),
                            ("energized", "Energized and clearer.", "⚡"),
                            ("buzzing", "Buzzing with energy!", "🚀")
                        ],
                        selectedValue: viewModel.baseline.exerciseSensitivity,
                        onSelectionChange: { value in
                            viewModel.updateExerciseSensitivity(value)
                        },
                        color: Color.blue
                    )
                    
                    DopamineQuestionCard(
                        title: "The \"Winner Effect\" Sensitivity",
                        subtitle: "When you finish a difficult task on your to-do list, what is your immediate reaction?",
                        options: [
                            ("relief", "Relief that it's over.", "😌"),
                            ("satisfaction", "Satisfaction and readiness for the next task.", "😊"),
                            ("keep_going", "I want to keep going!", "🔥")
                        ],
                        selectedValue: viewModel.baseline.winnerEffectSensitivity,
                        onSelectionChange: { value in
                            viewModel.updateWinnerEffectSensitivity(value)
                        },
                        color: .green
                    )
                    
                    DopamineQuestionCard(
                        title: "Novelty Seeking (Exploration Bonus)",
                        subtitle: "How does starting a brand new project or learning a new skill make you feel?",
                        options: [
                            ("anxious", "Anxious or tired.", "😰"),
                            ("neutral", "Neutral.", "😐"),
                            ("excited", "Excited and awake.", "🎯")
                        ],
                        selectedValue: viewModel.baseline.noveltySeeking,
                        onSelectionChange: { value in
                            viewModel.updateNoveltySeeking(value)
                        },
                        color: .orange
                    )
                }
            }
            .padding()
        }
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
        .padding()
        .onDisappear {
            viewModel.saveAndDismiss()
        }
    }
}
