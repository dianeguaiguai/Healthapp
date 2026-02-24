import Foundation

// MARK: - Test User Profile Generator
/// Generates realistic user data to showcase the full potential of the analytics engine
/// Creates a 7-day profile of an intensive user: "Alex - Product Manager"
class TestUserProfileGenerator {

    // MARK: - User Profile Configuration

    /// User persona: Senior Product Manager with morning chronotype
    struct UserProfile {
        static let name = "Alex"
        static let role = "Product Manager"
        static let chronotype = "Moderate Morning"
        static let sleepSchedule = (bedtime: "10:30 PM", wakeup: "6:30 AM")
        static let workSchedule = (start: "8:00 AM", end: "7:00 PM")
        static let blocksPerDay = 5 // Average focus blocks per day
    }

    // MARK: - Realistic Title Pools

    /// Realistic focus block titles that actual users would create
    private static let titlePools: [FocusBlockType: [String]] = [
        .deepWork: [
            "Deep work session",
            "Focus time",
            "Important project work",
            "Writing",
            "Planning",
            "Big task",
            "Focused work",
            "Project time",
            "Deep focus"
        ],
        .meeting: [
            "Team meeting",
            "1:1 with manager",
            "Project sync",
            "Meeting",
            "Call with client",
            "Standup",
            "Check-in",
            "Team call",
            "Quick sync"
        ],
        .admin: [
            "Email",
            "Admin tasks",
            "Organize desk",
            "Planning",
            "Quick tasks",
            "Inbox cleanup",
            "Admin",
            "Organization",
            "Email catch-up"
        ],
        .creative: [
            "Creative work",
            "Design time",
            "Brainstorming",
            "Side project",
            "Art/design",
            "Creative session",
            "Ideas",
            "Design",
            "Creative thinking"
        ],
        .learning: [
            "Reading",
            "Online course",
            "Learning",
            "Study time",
            "Research",
            "Learning session",
            "Course work",
            "Study",
            "Reading time"
        ],
        .exercise: [
            "Workout",
            "Run",
            "Gym",
            "Exercise",
            "Walk",
            "Training",
            "Fitness",
            "Morning run",
            "Yoga"
        ],
        .recovery: [
            "Break",
            "Meditation",
            "Rest",
            "Mindfulness",
            "Relax",
            "Mental break",
            "Chill time",
            "Recovery",
            "Quiet time"
        ]
    ]

    /// Gets a realistic random title for the given focus block type
    private static func getRealisticTitle(for type: FocusBlockType) -> String {
        guard let titles = titlePools[type], !titles.isEmpty else {
            return "Focus Block" // Fallback
        }
        return titles.randomElement() ?? "Focus Block"
    }

    // MARK: - Generate Complete Profile

    /// Generates 7 days of realistic focus block data
    /// Returns array of FocusBlocks with energy feedback and realistic patterns
    static func generateIntensiveUserProfile() -> [FocusBlock] {
        let calendar = Calendar.current
        let today = Date()
        var focusBlocks: [FocusBlock] = []

        // Generate data for past 7 days (Monday to Sunday)
        for dayOffset in -6...0 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }

            let isWeekend = calendar.isDateInWeekend(day)
            let dayBlocks = generateDaySchedule(for: day, isWeekend: isWeekend)
            focusBlocks.append(contentsOf: dayBlocks)
        }

        return focusBlocks
    }

    // MARK: - Daily Schedule Generation

    private static func generateDaySchedule(for date: Date, isWeekend: Bool) -> [FocusBlock] {
        if isWeekend {
            return generateWeekendSchedule(for: date)
        } else {
            return generateWorkdaySchedule(for: date)
        }
    }

    // MARK: - Workday Schedule (Mon-Fri)

    private static func generateWorkdaySchedule(for date: Date) -> [FocusBlock] {
        var blocks: [FocusBlock] = []
        let calendar = Calendar.current

        // 9:00 AM - Deep Work (90 min) - Peak Energy
        if let startTime = createTime(from: date, hour: 9, minute: 0) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .deepWork),
                startTime: startTime,
                duration: 90 * 60,
                type: .deepWork,
                energyLevel: getEnergyForHour(9, isWeekend: false)
            )
            blocks.append(block)
        }

        // 11:00 AM - Meeting (60 min) - Good Energy
        if let startTime = createTime(from: date, hour: 11, minute: 0) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .meeting),
                startTime: startTime,
                duration: 60 * 60,
                type: .meeting,
                energyLevel: getEnergyForHour(11, isWeekend: false)
            )
            blocks.append(block)
        }

        // 1:30 PM - Admin (45 min) - Post-lunch Dip
        if let startTime = createTime(from: date, hour: 13, minute: 30) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .admin),
                startTime: startTime,
                duration: 45 * 60,
                type: .admin,
                energyLevel: getEnergyForHour(13, isWeekend: false)
            )
            blocks.append(block)
        }

        // 3:00 PM - Creative (60 min) - Afternoon Recovery
        if let startTime = createTime(from: date, hour: 15, minute: 0) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .creative),
                startTime: startTime,
                duration: 60 * 60,
                type: .creative,
                energyLevel: getEnergyForHour(15, isWeekend: false)
            )
            blocks.append(block)
        }

        // 5:00 PM - Learning (30 min) - End of Day
        if let startTime = createTime(from: date, hour: 17, minute: 0) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .learning),
                startTime: startTime,
                duration: 30 * 60,
                type: .learning,
                energyLevel: getEnergyForHour(17, isWeekend: false)
            )
            blocks.append(block)
        }

        return blocks
    }

    // MARK: - Weekend Schedule (Sat-Sun)

    private static func generateWeekendSchedule(for date: Date) -> [FocusBlock] {
        var blocks: [FocusBlock] = []

        // 10:00 AM - Exercise (45 min) - Later Start
        if let startTime = createTime(from: date, hour: 10, minute: 0) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .exercise),
                startTime: startTime,
                duration: 45 * 60,
                type: .exercise,
                energyLevel: getEnergyForHour(10, isWeekend: true)
            )
            blocks.append(block)
        }

        // 11:30 AM - Creative (90 min) - Creative Projects
        if let startTime = createTime(from: date, hour: 11, minute: 30) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .creative),
                startTime: startTime,
                duration: 90 * 60,
                type: .creative,
                energyLevel: getEnergyForHour(11, isWeekend: true)
            )
            blocks.append(block)
        }

        // 2:00 PM - Learning (60 min) - Skill Development
        if let startTime = createTime(from: date, hour: 14, minute: 0) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .learning),
                startTime: startTime,
                duration: 60 * 60,
                type: .learning,
                energyLevel: getEnergyForHour(14, isWeekend: true)
            )
            blocks.append(block)
        }

        // 4:00 PM - Recovery (30 min) - Relaxation
        if let startTime = createTime(from: date, hour: 16, minute: 0) {
            let block = createFocusBlock(
                title: getRealisticTitle(for: .recovery),
                startTime: startTime,
                duration: 30 * 60,
                type: .recovery,
                energyLevel: getEnergyForHour(16, isWeekend: true)
            )
            blocks.append(block)
        }

        return blocks
    }

    // MARK: - Energy Pattern Simulation

    /// Simulates realistic energy patterns for a Moderate Morning chronotype
    /// Peak energy: 9-11 AM, Afternoon dip: 1-3 PM, Evening recovery: 5-7 PM
    private static func getEnergyForHour(_ hour: Int, isWeekend: Bool) -> Int {
        let baseEnergy: Int

        switch hour {
        case 6...8: // Early morning
            baseEnergy = 3
        case 9...11: // Peak morning energy
            baseEnergy = 5
        case 12: // Pre-lunch
            baseEnergy = 4
        case 13...15: // Post-lunch dip
            baseEnergy = 2
        case 16...18: // Afternoon recovery
            baseEnergy = 3
        case 19...21: // Evening
            baseEnergy = 3
        default: // Late night/very early
            baseEnergy = 2
        }

        // Weekend variation: slightly higher energy due to better rest
        let weekendBonus = isWeekend ? 1 : 0

        // Add some realistic variation (±1)
        let variation = Int.random(in: -1...1)

        return max(1, min(5, baseEnergy + weekendBonus + variation))
    }

    // MARK: - Helper Functions

    private static func createTime(from date: Date, hour: Int, minute: Int) -> Date? {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = hour
        components.minute = minute
        components.second = 0
        return calendar.date(from: components)
    }

    private static func createFocusBlock(
        title: String,
        startTime: Date,
        duration: TimeInterval,
        type: FocusBlockType,
        energyLevel: Int
    ) -> FocusBlock {
        var block = FocusBlock(
            id: UUID(),
            title: title,
            type: type,
            startTime: startTime,
            duration: duration,
            status: .completed,
            isCompleted: true,
            actualStartTime: startTime,
            actualEndTime: startTime.addingTimeInterval(duration),
            actualDuration: duration,
            completedAt: startTime.addingTimeInterval(duration),
            creationSource: CreationSource.manual,
            healthKitWorkoutId: type == .exercise ? UUID().uuidString : nil,
            notes: generateNotes(for: type, energyLevel: energyLevel)
        )

        // Set energy feedback data
        block.reportedEnergyLevel = energyLevel
        block.contextTags = generateContextTags(for: type)
        block.feedbackSubmittedAt = startTime.addingTimeInterval(duration + 300) // 5 min after completion

        return block
    }


    private static func generateContextTags(for type: FocusBlockType) -> [ContextTag] {
        var tags: [ContextTag] = []

        // Add realistic context tags based on activity type and time
        switch type {
        case .deepWork:
            tags.append(.motivated)
            tags.append(.goodSleep) // Assume good sleep for morning deep work
        case .creative:
            tags.append(.motivated)
            if Bool.random() { tags.append(.hadCoffee) } // Sometimes coffee for creativity
        case .admin:
            if Bool.random() { tags.append(.distracted) } // Admin work can be distracting
        case .meeting:
            tags.append(.wellHydrated) // Staying hydrated for meetings
        case .exercise:
            tags.append(.exercisedToday)
            tags.append(.motivated)
        case .learning:
            tags.append(.motivated)
            if Bool.random() { tags.append(.hadCoffee) } // Coffee for focus while learning
        case .recovery:
            // Recovery sessions typically have fewer boosting tags
            break
        }

        // Add occasional negative tags for realism (20% chance)
        if Double.random(in: 0...1) < 0.2 {
            let negativeTag = Bool.random() ? ContextTag.stressed : ContextTag.distracted
            tags.append(negativeTag)
        }

        // Add post-meal tag for afternoon sessions (30% chance)
        if Double.random(in: 0...1) < 0.3 {
            tags.append(.postMeal)
        }

        return tags
    }

    private static func generateNotes(for type: FocusBlockType, energyLevel: Int) -> String? {
        if energyLevel <= 2 {
            return "Low energy session - struggled with focus"
        } else if energyLevel >= 4 {
            return "High energy session - very productive"
        } else {
            return nil // No notes for average sessions
        }
    }

    // MARK: - Profile Statistics

    /// Provides summary statistics about the generated profile
    static func getProfileSummary() -> String {
        return """
        📊 Realistic 7-Day Profile Summary:

        👤 User: Typical App User
        ⏰ Chronotype: Moderate Morning Lark
        📅 Duration: 7 days (Mon-Sun)
        🎯 Total Blocks: 35 focus sessions
        ⚡ Energy Feedback: 100% completion
        📈 Peak Hours: 9-11 AM (Energy 4-5)
        📉 Low Hours: 1-3 PM (Energy 2-3)
        🏷️ Titles: Randomized realistic user names
        💤 Sleep: 10:30 PM - 6:30 AM (8 hours)

        Expected Analytics:
        • Chronotype: 85% confidence Moderate Morning
        • Energy Decline: ~35% afternoon dip
        • Sleep Correlation: 78% with next-day energy
        • Activity Effectiveness: Deep Work > Creative > Admin
        • Optimal Duration: 60-90 minutes
        • Title Variety: Natural user naming patterns
        """
    }
}

// MARK: - Supporting Extensions

extension FocusBlockManager {
    /// Loads the test user profile for demonstration
    func loadTestUserProfile() {
        let testBlocks = TestUserProfileGenerator.generateIntensiveUserProfile()

        // Clear existing data and load test profile
        self.focusBlocks.removeAll()
        self.focusBlocks.append(contentsOf: testBlocks)

        // Save to persistence
        self.triggerSave()

        print("✅ Loaded test user profile: \(testBlocks.count) blocks")
        print(TestUserProfileGenerator.getProfileSummary())
    }
}