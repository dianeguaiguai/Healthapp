import XCTest
@testable import CircadianOptimizerApp

// MARK: - AI Integration Tests
/// Test suite for validating Phase 1 AI features
/// Run these tests to ensure proper integration

class AIIntegrationTests: XCTestCase {

    var aiService: EnergyAIService!
    var dataAdapter: EnergyDataAdapter!
    var usageManager: AIUsageManager!
    var mockFocusBlockManager: FocusBlockManager!
    var mockEnergyProfileManager: EnergyDataManager!

    @MainActor
    override func setUp() {
        super.setUp()

        // Set up test dependencies
        mockFocusBlockManager = FocusBlockManager()
        mockEnergyProfileManager = EnergyDataManager.shared // Use shared singleton
        dataAdapter = EnergyDataAdapter()
        usageManager = AIUsageManager()

        // Use mock provider for testing
        aiService = EnergyAIService(
            llmProvider: MockLLMProvider(),
            dataAdapter: dataAdapter,
            usageManager: usageManager
        )

        // Set up dependencies
        dataAdapter.setDependencies(
            focusBlockManager: mockFocusBlockManager,
            energyProfileManager: mockEnergyProfileManager
        )
    }

    override func tearDown() {
        // Reset usage for clean tests
        let testUserId = "test-user-123"
        usageManager.resetUsage(for: testUserId)
        super.tearDown()
    }

    // MARK: - Data Adapter Tests

    func testDataAdapterBuildsContext() async {
        // Test that data adapter properly builds user context
        let context = await dataAdapter.buildCurrentContext()

        XCTAssertNotNil(context.currentEnergyLevel)
        XCTAssertNotNil(context.currentTime)
        XCTAssertEqual(context.recentActivities.isEmpty, false) // Should have placeholder data
    }

    func testDataAdapterHandlesMissingData() async {
        // Test graceful handling when no data is available
        let context = await dataAdapter.buildCurrentContext()

        // Should not crash and should provide sensible defaults
        XCTAssertFalse(context.currentEnergyLevel.isEmpty)
        XCTAssertTrue(context.sleepData.contains("No") || context.sleepData.contains("available"))
    }

    // MARK: - AI Service Tests

    func testAIServiceGeneratesExplanation() async {
        // Create a test suggestion
        let testSuggestion = SmartSuggestion(
            activity: .deepWork,
            energyScore: 85.0,
            actualEnergyScore: 4.2,
            generalEnergyScore: 4.0,
            timeScore: 85.0,
            confidence: 90.0,
            startTime: Date(),
            duration: 3600,
            reason: "High energy period",
            detailedReasons: ["Peak cortisol", "No recent fatigue"],
            action: .startNow,
            isQuickAction: true,
            isActiveBlock: false
        )

        let explanation = await aiService.explainRecommendation(testSuggestion)

        XCTAssertFalse(explanation.isEmpty)
        XCTAssertTrue(explanation.count > 50) // Should be a substantial explanation
        XCTAssertTrue(explanation.contains("deep work") || explanation.contains("energy"))
    }

    @MainActor
    func testAIServiceHandlesErrors() async {
        // Use a provider that will fail
        let failingService = EnergyAIService(
            llmProvider: FailingMockProvider(),
            dataAdapter: dataAdapter,
            usageManager: usageManager
        )

        let testSuggestion = SmartSuggestion(
            activity: .admin,
            energyScore: 60.0,
            actualEnergyScore: 3.0,
            generalEnergyScore: 3.0,
            timeScore: 60.0,
            confidence: 70.0,
            startTime: Date(),
            duration: 1800,
            reason: "Light administrative work",
            detailedReasons: ["Low energy period"],
            action: .startNow,
            isQuickAction: false,
            isActiveBlock: false
        )

        let explanation = await failingService.explainRecommendation(testSuggestion)

        // Should fall back to detailed reasons
        XCTAssertFalse(explanation.isEmpty)
        XCTAssertTrue(explanation.contains("Light administrative work") || explanation.contains("Low energy"))
    }

    func testAIServiceProcessesQueries() async {
        let response = await aiService.processUserQuery("Why am I tired in the afternoon?")

        XCTAssertFalse(response.isEmpty)
        XCTAssertTrue(response.count > 30) // Should be a meaningful response
    }

    // MARK: - Usage Manager Tests

    func testUsageLimitsEnforced() {
        let testUserId = "test-user-123"

        // Test free tier limits
        UserPreferencesManager.shared.hasAIEnhancedSubscription = false
        UserPreferencesManager.shared.hasAIProSubscription = false

        // Should allow some explanations for free tier
        XCTAssertTrue(usageManager.canMakeRequest(for: testUserId, type: .explanation))

        // But not conversations
        XCTAssertFalse(usageManager.canMakeRequest(for: testUserId, type: .conversation))
    }

    func testUsageTracking() {
        let testUserId = "test-user-456"

        // Enable AI Enhanced for testing
        UserPreferencesManager.shared.hasAIEnhancedSubscription = true

        let initialRemaining = usageManager.getRemainingRequests(for: testUserId, type: .explanation)

        // Use one request
        usageManager.incrementRequestCount(for: testUserId, type: .explanation)

        let afterUseRemaining = usageManager.getRemainingRequests(for: testUserId, type: .explanation)

        XCTAssertEqual(afterUseRemaining, initialRemaining - 1)
    }

    func testProTierUnlimited() {
        let testUserId = "test-user-pro"

        // Enable AI Pro
        UserPreferencesManager.shared.hasAIProSubscription = true

        // Should have unlimited access
        XCTAssertTrue(usageManager.canMakeRequest(for: testUserId, type: .explanation))
        XCTAssertTrue(usageManager.canMakeRequest(for: testUserId, type: .conversation))

        let remaining = usageManager.getRemainingRequests(for: testUserId, type: .explanation)
        XCTAssertEqual(remaining, Int.max)
    }

    // MARK: - LLM Provider Tests

    func testMockProviderResponds() async {
        let mockProvider = MockLLMProvider()

        do {
            let response = try await mockProvider.generateResponse(prompt: "Test prompt")
            XCTAssertFalse(response.isEmpty)
        } catch {
            XCTFail("Mock provider should not throw errors: \(error)")
        }
    }

    func testOpenAIProviderInitialization() {
        // Test that OpenAI provider initializes properly
        let provider = OpenAIProvider()

        // Should not crash during initialization
        XCTAssertNotNil(provider)
    }

    // MARK: - Integration Tests

    func testEndToEndAIExplanation() async {
        // Test complete flow from suggestion to explanation

        // 1. Create realistic suggestion
        let suggestion = SmartSuggestion(
            activity: .creative,
            energyScore: 75.0,
            actualEnergyScore: 3.8,
            generalEnergyScore: 3.5,
            timeScore: 75.0,
            confidence: 80.0,
            startTime: Date(),
            duration: 2700, // 45 minutes
            reason: "Good time for creative work",
            detailedReasons: [
                "Energy level is Medium-High, matching creative work",
                "Afternoon energy dip has passed",
                "Performance forecast around 75% based on your energy data"
            ],
            action: .startNow,
            isQuickAction: false,
            isActiveBlock: false
        )

        // 2. Get AI explanation
        let explanation = await aiService.explainRecommendation(suggestion)

        // 3. Validate explanation quality
        XCTAssertFalse(explanation.isEmpty)
        XCTAssertTrue(explanation.contains("creative") || explanation.contains("energy"))
        XCTAssertTrue(explanation.count > 80) // Should be detailed

        // 4. Should reference circadian concepts
        let lowercased = explanation.lowercased()
        let hasCircadianConcepts = lowercased.contains("cortisol") ||
                                  lowercased.contains("adenosine") ||
                                  lowercased.contains("circadian") ||
                                  lowercased.contains("rhythm") ||
                                  lowercased.contains("energy") ||
                                  lowercased.contains("focus")

        XCTAssertTrue(hasCircadianConcepts, "Explanation should reference circadian science")
    }

    func testSubscriptionTierFeatures() {
        let testUserId = "tier-test-user"

        // Test Free Tier
        UserPreferencesManager.shared.hasAIEnhancedSubscription = false
        UserPreferencesManager.shared.hasAIProSubscription = false

        var summary = usageManager.getUsageSummary(for: testUserId)
        XCTAssertEqual(summary.subscriptionTier, .free)
        XCTAssertEqual(summary.conversationsLimit, 0)

        // Test AI Enhanced Tier
        UserPreferencesManager.shared.hasAIEnhancedSubscription = true

        summary = usageManager.getUsageSummary(for: testUserId)
        XCTAssertEqual(summary.subscriptionTier, .aiEnhanced)
        XCTAssertEqual(summary.explanationsLimit, 20)
        XCTAssertEqual(summary.conversationsLimit, 10)

        // Test AI Pro Tier
        UserPreferencesManager.shared.hasAIProSubscription = true

        summary = usageManager.getUsageSummary(for: testUserId)
        XCTAssertEqual(summary.subscriptionTier, .aiPro)
        XCTAssertEqual(summary.explanationsLimit, -1) // Unlimited
        XCTAssertEqual(summary.conversationsLimit, -1) // Unlimited
    }

    // MARK: - Performance Tests

    func testAIResponseTime() async {
        let startTime = Date()

        let suggestion = SmartSuggestion(
            activity: .admin,
            energyScore: 60.0,
            actualEnergyScore: 3.0,
            generalEnergyScore: 3.0,
            timeScore: 60.0,
            confidence: 70.0,
            startTime: Date(),
            duration: 1800,
            reason: "Light work during energy dip",
            detailedReasons: ["Medium energy suitable for administrative tasks"],
            action: .startNow,
            isQuickAction: true,
            isActiveBlock: false
        )

        let _ = await aiService.explainRecommendation(suggestion)

        let responseTime = Date().timeIntervalSince(startTime)

        // Mock provider should respond quickly (< 2 seconds)
        XCTAssertLessThan(responseTime, 2.0, "AI response should be fast with mock provider")
    }
}

// MARK: - Mock Providers for Testing

class FailingMockProvider: LLMProvider {
    func generateResponse(prompt: String) async throws -> String {
        throw AIError.networkError
    }
}

// MARK: - Test Extensions

extension AIUsageManager {
    /// Reset usage for testing
    func resetUsage(for userId: String) {
        dailyUsage[userId] = DailyUsage()
        // Note: saveUsageToStorage is private, but dailyUsage is @Published
        // so changes will be persisted automatically via the didSet observer
        // If explicit save is needed, we can call incrementRequestCount with a dummy type
        // or access the internal storage mechanism
    }
}

// MARK: - Test Configuration

extension XCTestCase {
    /// Set up test environment for AI features
    @MainActor
    func configureAITestEnvironment() {
        // Reset user preferences
        UserPreferencesManager.shared.hasAIEnhancedSubscription = false
        UserPreferencesManager.shared.hasAIProSubscription = false

        // Set test peak hours by adjusting wakeTime (peakEnergyHours is computed from wakeTime)
        // Peak hours are calculated as: wakeHour + 2, wakeHour + 3, wakeHour + 7
        // To get [9, 10, 15, 16], we'd need wakeHour = 7 (gives [9, 10, 14])
        // Or we can use personalEnergyPeaks which is a settable property
        let calendar = Calendar.current
        let testWakeTime = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date()
        UserPreferencesManager.shared.wakeTime = testWakeTime
        UserPreferencesManager.shared.personalEnergyPeaks = [9, 10, 15, 16]
    }
}