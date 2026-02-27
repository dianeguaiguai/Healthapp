import Foundation

// MARK: - AI Usage Manager
/// Manages AI request limits and usage tracking for different subscription tiers

class AIUsageManager: ObservableObject {
    static let shared = AIUsageManager()

    // MARK: - Published State
    @Published var dailyUsage: [String: DailyUsage] = [:]

    // MARK: - Storage
    private let userDefaults = UserDefaults.standard
    private let usageKey = "ai_daily_usage"
    
    // Cache for current day's usage to avoid reading @Published during view updates
    private var usageCache: [String: DailyUsage] = [:]
    
    // Track pending async updates to prevent duplicate operations
    private var pendingAsyncUpdates: Set<String> = []
    private let updateQueue = DispatchQueue(label: "aiUsageUpdateQueue", qos: .utility)

    // MARK: - Subscription Tiers
    enum SubscriptionTier {
        case free
        case aiEnhanced
        case aiPro

        var explanationLimit: Int {
            switch self {
            case .free: return 3         // 3 explanations per day
            case .aiEnhanced: return 20  // 20 explanations per day
            case .aiPro: return -1       // Unlimited
            }
        }

        var conversationLimit: Int {
            switch self {
            case .free: return 0         // No chat for free tier
            case .aiEnhanced: return 10  // 10 messages per day
            case .aiPro: return -1       // Unlimited
            }
        }
    }

    // MARK: - Initialization
    init() {
        loadUsageFromStorage()
        cleanupOldData()
        // Initialize cache from loaded data
        usageCache = dailyUsage
    }

    // MARK: - Public API

    /// Check if user can make a request of the specified type
    func canMakeRequest(for userId: String, type: AIRequestType) -> Bool {
        let tier = getCurrentSubscriptionTier(for: userId)
        // Use async update to avoid SwiftUI warnings when called from view updates
        let usage = getDailyUsage(for: userId, async: true)

        let limit = getLimit(for: type, tier: tier)

        // Unlimited access
        if limit == -1 {
            return true
        }

        let currentCount = getCurrentCount(for: type, usage: usage)
        return currentCount < limit
    }

    /// Get remaining requests for a user and request type
    func getRemainingRequests(for userId: String, type: AIRequestType) -> Int {
        let tier = getCurrentSubscriptionTier(for: userId)
        // Use async update to avoid SwiftUI warnings when called from view updates
        let usage = getDailyUsage(for: userId, async: true)

        let limit = getLimit(for: type, tier: tier)

        // Unlimited access
        if limit == -1 {
            return Int.max
        }

        let currentCount = getCurrentCount(for: type, usage: usage)
        return max(0, limit - currentCount)
    }

    /// Check if user has any remaining requests
    func hasRemainingRequests(for userId: String) -> Bool {
        return canMakeRequest(for: userId, type: .explanation) ||
               canMakeRequest(for: userId, type: .conversation)
    }

    /// Increment request count for user
    func incrementRequestCount(for userId: String, type: AIRequestType) {
        var usage = getDailyUsage(for: userId)

        switch type {
        case .explanation:
            usage.explanationCount += 1
        case .conversation:
            usage.conversationCount += 1
        }

        usage.lastRequestTime = Date()
        
        // Update both cache and published property
        usageCache[userId] = usage
        dailyUsage[userId] = usage

        saveUsageToStorage()

        AppLogger.info("[AI_USAGE] \(type) count incremented for user. New count: \(getCurrentCount(for: type, usage: usage))", category: .ai)
    }

    /// Get usage summary for user
    func getUsageSummary(for userId: String) -> UsageSummary {
        let tier = getCurrentSubscriptionTier(for: userId)
        // Use async update to avoid SwiftUI warnings when called from view updates
        let usage = getDailyUsage(for: userId, async: true)

        return UsageSummary(
            explanationsUsed: usage.explanationCount,
            explanationsLimit: tier.explanationLimit,
            conversationsUsed: usage.conversationCount,
            conversationsLimit: tier.conversationLimit,
            subscriptionTier: tier
        )
    }

    /// Reset usage for testing
    func resetUsage(for userId: String) {
        let newUsage = DailyUsage()
        usageCache[userId] = newUsage
        dailyUsage[userId] = newUsage
        saveUsageToStorage()
    }

    // MARK: - Private Methods

    private func getDailyUsage(for userId: String, async: Bool = false) -> DailyUsage {
        let today = Calendar.current.startOfDay(for: Date())
        let calendar = Calendar.current

        // Use cache to avoid reading @Published property during view updates
        // Check cache first, then fall back to published property if needed
        let cachedUsage = usageCache[userId]
        let publishedUsage = async ? nil : dailyUsage[userId] // Only read published if not async
        
        // Determine which usage to check
        let usageToCheck = cachedUsage ?? publishedUsage
        
        // Check if we have usage for today
        if let usage = usageToCheck, calendar.isDate(usage.date, inSameDayAs: today) {
            // Same day - return existing usage (no update needed)
            // Update cache if we used published property
            if cachedUsage == nil && publishedUsage != nil {
                usageCache[userId] = usage
            }
            return usage
        }

        // New day or first time - create new usage for today
        let newUsage = DailyUsage(date: today)
        
        // Update cache immediately (non-published, safe)
        usageCache[userId] = newUsage
        
        if async {
            // Only create async update if not already pending (prevent duplicate operations)
            let shouldCreateUpdate = updateQueue.sync { () -> Bool in
                guard !pendingAsyncUpdates.contains(userId) else {
                    // Update already pending, skip creating new one
                    return false
                }
                pendingAsyncUpdates.insert(userId)
                return true
            }
            
            // Only create async block if we're not already updating
            if shouldCreateUpdate {
                // Defer @Published update to avoid SwiftUI warnings about publishing during view updates
                DispatchQueue.main.async { [weak self] in
                    guard let self = self else { return }
                    
                    // Double-check cache hasn't been updated by another thread
                    let currentCached = self.usageCache[userId]
                    if let cached = currentCached, calendar.isDate(cached.date, inSameDayAs: today) {
                        // Cache already has today's data, just sync published property
                        self.dailyUsage[userId] = cached
                    } else {
                        // Update both
                        self.dailyUsage[userId] = newUsage
                    }
                    
                    self.saveUsageToStorage()
                    
                    // Remove from pending set
                    self.updateQueue.sync {
                        self.pendingAsyncUpdates.remove(userId)
                    }
                }
            }
        } else {
            // Synchronous update (safe when not in view update cycle)
            dailyUsage[userId] = newUsage
            saveUsageToStorage()
        }
        
        // Return the new usage immediately (even if update is deferred)
        return newUsage
    }

    private func getCurrentSubscriptionTier(for userId: String) -> SubscriptionTier {
        // For Phase 1, we'll determine this based on app settings
        // Later this would integrate with your actual subscription system

        let userPrefs = UserPreferencesManager.shared

        // Check if user has AI features enabled (placeholder for subscription check)
        if userPrefs.hasAIProSubscription {
            return .aiPro
        } else if userPrefs.hasAIEnhancedSubscription {
            return .aiEnhanced
        } else {
            return .free
        }
    }

    private func getLimit(for type: AIRequestType, tier: SubscriptionTier) -> Int {
        switch type {
        case .explanation:
            return tier.explanationLimit
        case .conversation:
            return tier.conversationLimit
        }
    }

    private func getCurrentCount(for type: AIRequestType, usage: DailyUsage) -> Int {
        switch type {
        case .explanation:
            return usage.explanationCount
        case .conversation:
            return usage.conversationCount
        }
    }

    // MARK: - Persistence

    private func saveUsageToStorage() {
        do {
            let data = try JSONEncoder().encode(dailyUsage)
            userDefaults.set(data, forKey: usageKey)
        } catch {
            AppLogger.error("[AI_USAGE] Failed to save usage data: \(error)", category: .ai)
        }
    }

    private func loadUsageFromStorage() {
        guard let data = userDefaults.data(forKey: usageKey) else { return }

        do {
            dailyUsage = try JSONDecoder().decode([String: DailyUsage].self, from: data)
            usageCache = dailyUsage
        } catch {
            AppLogger.error("[AI_USAGE] Failed to load usage data: \(error)", category: .ai)
            dailyUsage = [:]
            usageCache = [:]
        }
    }

    private func cleanupOldData() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()

        dailyUsage = dailyUsage.filter { _, usage in
            usage.date >= cutoffDate
        }
        
        // Sync cache with cleaned data
        usageCache = dailyUsage

        saveUsageToStorage()
    }
}

// MARK: - Daily Usage Model
struct DailyUsage: Codable {
    var date: Date
    var explanationCount: Int
    var conversationCount: Int
    var lastRequestTime: Date?

    init(date: Date = Calendar.current.startOfDay(for: Date())) {
        self.date = date
        self.explanationCount = 0
        self.conversationCount = 0
        self.lastRequestTime = nil
    }
}

// MARK: - Usage Summary Model
struct UsageSummary {
    let explanationsUsed: Int
    let explanationsLimit: Int
    let conversationsUsed: Int
    let conversationsLimit: Int
    let subscriptionTier: AIUsageManager.SubscriptionTier

    var explanationsRemaining: Int {
        explanationsLimit == -1 ? Int.max : max(0, explanationsLimit - explanationsUsed)
    }

    var conversationsRemaining: Int {
        conversationsLimit == -1 ? Int.max : max(0, conversationsLimit - conversationsUsed)
    }

    var explanationsPercentUsed: Double {
        explanationsLimit == -1 ? 0 : Double(explanationsUsed) / Double(explanationsLimit)
    }

    var conversationsPercentUsed: Double {
        conversationsLimit == -1 ? 0 : Double(conversationsUsed) / Double(conversationsLimit)
    }

    var isNearLimit: Bool {
        explanationsPercentUsed > 0.8 || conversationsPercentUsed > 0.8
    }

    var hasReachedLimit: Bool {
        (explanationsLimit != -1 && explanationsUsed >= explanationsLimit) ||
        (conversationsLimit != -1 && conversationsUsed >= conversationsLimit)
    }
}

// MARK: - UserPreferencesManager Extension
extension UserPreferencesManager {
    // Add these properties to track AI subscription status
    // For Phase 1, these would be simple boolean flags
    // Later they would integrate with your actual subscription system

    var hasAIEnhancedSubscription: Bool {
        get { UserDefaults.standard.bool(forKey: "has_ai_enhanced_subscription") }
        set { UserDefaults.standard.set(newValue, forKey: "has_ai_enhanced_subscription") }
    }

    var hasAIProSubscription: Bool {
        get { UserDefaults.standard.bool(forKey: "has_ai_pro_subscription") }
        set { UserDefaults.standard.set(newValue, forKey: "has_ai_pro_subscription") }
    }

    var userId: String {
        get {
            if let existingId = UserDefaults.standard.string(forKey: "user_id") {
                return existingId
            } else {
                let newId = UUID().uuidString
                UserDefaults.standard.set(newId, forKey: "user_id")
                return newId
            }
        }
    }
}

// MARK: - App Logger Category Extension
// AI category is now defined in AppLogger.swift