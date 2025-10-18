import Foundation
import SwiftUI

struct HomeView: View {
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var healthKitManager: HealthKitManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    @ObservedObject var streakManager = StreakManager.shared
    @ObservedObject var milestoneManager = MilestoneManager.shared
    @Binding var selectedTab: Tab
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @ObservedObject var coachActionHandler: CoachActionHandler
    let onShowBlockCreator: () -> Void
    @State private var currentTime = Date()
    @State private var greeting = ""
    @State private var showingClockView = false
    @State private var selectedHomeSection: HomeSection = .now

    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    enum HomeSection: String, CaseIterable {
        case now = "Now"
        case whatsNext = "What's Next"
        case progress = "Progress"
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // Header with tab selection
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("\(greeting), \(getUserName())")
                        .font(.h1)

                    Text("Ready to optimize your day?")
                        .font(.bodySecondary)
                        .foregroundColor(.textSecondary)

                    // Section Picker
                    Picker("Home Section", selection: $selectedHomeSection) {
                        ForEach(HomeSection.allCases, id: \.self) { section in
                            Text(section.rawValue)
                                .tag(section)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding(.top, Spacing.sm)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .screenPadding()
                .padding(.top, 20)
                .padding(.bottom, 12)
                .background(Color(UIColor.systemBackground))

                // Content based on selected section
                ScrollView {
                    VStack(spacing: Spacing.md) {
                        switch selectedHomeSection {
                        case .now:
                            nowSection
                        case .whatsNext:
                            whatsNextSection
                        case .progress:
                            progressSection
                        }
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 100)
                }
            }


            // Milestone Celebration Overlay
            if milestoneManager.showCelebration, let milestone = milestoneManager.currentMilestone {
                MilestoneCelebrationCard(milestone: milestone) {
                    milestoneManager.markMilestoneCelebrated(milestone)
                }
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: milestoneManager.showCelebration)
            }
        }
        .onAppear {
            updateGreeting()
            healthKitManager.loadDataIfAuthorized()

            // Check for new milestones
            milestoneManager.checkForNewMilestones()
        }
        .onReceive(timer) { _ in
            currentTime = Date()
            updateGreeting()
        }
    }

    // MARK: - Section Views

    private var nowSection: some View {
        Group {
            // Morning Briefing Card (Shown 6 AM - 10 AM)
            if shouldShowMorningBriefing() {
                MorningBriefingCard()
                    .screenPadding()
            }

            // Current Meal Guidance (Context-Aware)
            CurrentMealGuidanceCard(currentTime: currentTime)
                .screenPadding()

            // Evening Reflection Card (7 PM - 1 AM)
            if shouldShowEveningReflection() {
                EveningReflectionCard()
                    .screenPadding()
            }

            // Energy Now Card - Current energy status
            if shouldShowEnergyNowCard() {
                EnergyNowCard(
                    currentTime: currentTime,
                    locationManager: locationManager,
                    healthKitManager: healthKitManager,
                    energyDisplayMode: energyDisplayMode,
                    shouldShowMorningBriefing: shouldShowMorningBriefing(),
                    onNavigateToSchedule: {
                        selectedTab = .schedule
                    }
                )
                .screenPadding()
            }

            // Smart Suggestion Card - Actionable suggestion based on current context
            SmartSuggestionCard(
                selectedTab: $selectedTab,
                onShowBlockCreator: onShowBlockCreator,
                actionHandler: coachActionHandler
            )
        }
    }

    private var whatsNextSection: some View {
        Group {
            // Upcoming Focus Blocks
            UpcomingFocusBlocksCard(
                currentTime: currentTime,
                selectedTab: $selectedTab
            )
            .screenPadding()
        }
    }

    private var progressSection: some View {
        Group {
            // Goal Management Card
            GoalManagementCard()
                .screenPadding()

            // Today at a Glance - Simple today summary
            TodayAtAGlanceCard(selectedTab: $selectedTab)

            // Quick Feedback Widget
            QuickFeedbackWidget()
        }
    }
    
    private func updateGreeting() {
        let hour = Calendar.current.component(.hour, from: currentTime)
        greeting = hour < 12 ? "Good Morning" : hour < 18 ? "Good Afternoon" : "Good Evening"
    }
    
    private func getUserName() -> String {
        // In a real app, this would come from user profile or authentication
        // For now, return a default name or get from UserDefaults
        return UserDefaults.standard.string(forKey: "userName") ?? "User"
    }
    
    // MARK: - Helper Functions
    
    private func getEnergyTimeSlots() -> [EnergyTimeSlot] {
        var slots: [EnergyTimeSlot] = []
        
        for hour in 0..<24 {
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
            let activity = getOptimalActivityForHour(hour)
            let tcmPhase = getTCMPhaseForHour(hour)
            
            slots.append(EnergyTimeSlot(
                hour: hour,
                level: energyLevel,
                activity: activity,
                icon: getIconForActivity(activity),
                tcmPhase: tcmPhase,
                description: getDescriptionForHour(hour)
            ))
        }
        
        return slots
    }
    
    private func isCurrentHour(_ hour: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return currentHour == hour
    }
    
    private func getOptimalActivityForHour(_ hour: Int) -> String {
        switch hour {
        case 5..<7: return "Morning Routine"
        case 7..<9: return "Breakfast & Planning"
        case 9..<11: return "Deep Work"
        case 11..<13: return "Meetings & Communication"
        case 13..<15: return "Lunch & Light Tasks"
        case 15..<17: return "Creative Work"
        case 17..<19: return "Exercise & Movement"
        case 19..<21: return "Social & Family"
        case 21..<23: return "Wind Down"
        default: return "Rest & Sleep"
        }
    }
    
    private func getIconForActivity(_ activity: String) -> String {
        switch activity {
        case "Morning Routine": return "sunrise.fill"
        case "Breakfast & Planning": return "fork.knife"
        case "Deep Work": return "brain.head.profile"
        case "Meetings & Communication": return "person.2.fill"
        case "Lunch & Light Tasks": return "fork.knife.circle"
        case "Creative Work": return "paintbrush.fill"
        case "Exercise & Movement": return "figure.run"
        case "Social & Family": return "heart.fill"
        case "Wind Down": return "moon.fill"
        default: return "bed.double.fill"
        }
    }
    
    // FIXED: Now uses SmartRecommendationEngine with wake-relative logic
    private func getTCMPhaseForHour(_ hour: Int) -> String {
        return SmartRecommendationEngine.getTCMPhaseForHour(hour, focusBlockManager: focusBlockManager)
    }

    private func getPhaseDescription() -> String {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 0..<2: return "Ideal for elimination and starting your day"
        case 2..<4: return "Peak mental clarity and focus"
        case 4..<6: return "Heart energy peaks, good for meetings"
        case 6..<8: return "Time for meals and light activity"
        case 8..<10: return "Optimal for deep work and study"
        case 10..<12: return "Wind down and prepare for evening"
        case 12..<14: return "Social time and light activities"
        case 14..<16: return "Begin sleep preparation"
        case 16..<18: return "Sleep window - time to rest"
        case 18..<20: return "Deep sleep and detoxification"
        case 20..<22: return "Deep restoration and dream phase"
        case 22..<24: return "Final sleep cycle, prepare to wake"
        default: return "Time for rest and recovery"
        }
    }

    private func getCurrentRecommendations() -> [String] {
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: currentTime)
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        var hoursAfterWake = hour - wakeHour
        if hoursAfterWake < 0 { hoursAfterWake += 24 }

        switch hoursAfterWake {
        case 0..<2: return ["Drink warm water", "Light stretching", "Bathroom routine"]
        case 2..<4: return ["Deep work", "Problem solving", "Creative tasks"]
        case 4..<6: return ["Important meetings", "Collaboration", "Social interaction"]
        case 6..<8: return ["Meal break", "Short walk", "Light tasks"]
        case 8..<10: return ["Focused work", "Data analysis", "Study"]
        case 10..<12: return ["Wrap up work", "Exercise", "Prepare meals"]
        case 12..<14: return ["Family time", "Light reading", "Relaxation"]
        case 14..<16: return ["Dim lights", "Meditation", "Prepare for bed"]
        case 16..<18: return ["Sleep", "Rest", "Recovery"]
        case 18..<20: return ["Deep sleep", "Detoxification", "Restoration"]
        case 20..<22: return ["Deep rest", "Dream phase", "Restoration"]
        case 22..<24: return ["Final sleep cycle", "Prepare to wake", "Recovery"]
        default: return ["Rest", "Recover", "Prepare"]
        }
    }

    private func formatHours(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / Int(AppConstants.Duration.oneHour)
        let minutes = (Int(seconds) % Int(AppConstants.Duration.oneHour)) / 60
        return "\(hours)h \(minutes)m"
    }

    private func getDescriptionForHour(_ hour: Int) -> String {
        switch hour {
        case 5..<7: return "Elimination and morning preparation"
        case 7..<9: return "Best time for breakfast and digestion"
        case 9..<11: return "Peak mental clarity and focus"
        case 11..<13: return "Heart energy peaks, good for meetings"
        case 13..<15: return "Time for lunch and light activity"
        case 15..<17: return "Optimal for deep work and study"
        case 17..<19: return "Wind down and prepare for evening"
        case 19..<21: return "Social time and light activities"
        case 21..<23: return "Begin sleep preparation"
        case 23, 0: return "Decision making and planning"
        case 1..<3: return "Deep sleep and detoxification"
        case 3..<5: return "Respiratory restoration"
        default: return "Time for rest and recovery"
        }
    }


    // MARK: - Conditional Display Logic

    private func shouldShowMorningBriefing() -> Bool {
        return TimeHelpers.shouldShowMorningBriefing(at: currentTime)
    }

    private func shouldShowEnergyNowCard() -> Bool {
        // Show energy now card if:
        // 1. It's not morning briefing time, OR
        // 2. It's morning briefing time but the briefing card has been dismissed, OR
        // 3. Any context card (meal guidance, evening reflection) has been dismissed
        return !shouldShowMorningBriefing() || 
               isMorningBriefingDismissedToday() || 
               isMealGuidanceDismissedToday() || 
               isEveningReflectionDismissedToday()
    }
    
    private func isMorningBriefingDismissedToday() -> Bool {
        let key = "morningBriefing_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
        return UserDefaults.standard.bool(forKey: key)
    }
    
    private func isMealGuidanceDismissedToday() -> Bool {
        let key = "mealGuidance_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
        return UserDefaults.standard.bool(forKey: key)
    }
    
    private func isEveningReflectionDismissedToday() -> Bool {
        let key = "eveningReflection_dismissed_\(DateFormatterCache.dateKey.string(from: Date()))"
        return UserDefaults.standard.bool(forKey: key)
    }

    private func shouldShowStreakRiskWarning() -> Bool {
        return TimeHelpers.shouldShowStreakRiskWarning(
            at: currentTime,
            todayHasActivity: streakManager.todayHasActivity
        )
    }

    private func shouldShowEveningReflection() -> Bool {
        return TimeHelpers.shouldShowEveningReflection(at: currentTime)
    }
}
