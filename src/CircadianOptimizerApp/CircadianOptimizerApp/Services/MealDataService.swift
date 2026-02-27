import Foundation

// MARK: - Meal Data Service Protocol

/// Protocol for meal data services (allows dependency injection for testing/simulation)
protocol MealDataServiceProtocol: ObservableObject {
    func getMeals(for date: Date) async throws -> [EnhancedMealEntry]
    func getAllMeals() async throws -> [EnhancedMealEntry]
    func getRecentMeals(within hours: Double) async throws -> [EnhancedMealEntry]
    func storeMeal(_ meal: EnhancedMealEntry) async throws
}

// MARK: - Meal Data Service

/// Service for managing meal data and meal-related queries
/// Uses UserDefaults for persistence following app's storage pattern
class MealDataService: ObservableObject, MealDataServiceProtocol {
    static let shared = MealDataService()

    // MARK: - Storage Configuration
    private struct StorageConstants {
        static let mealsKey = "stored_meals"
        static let maxStorageDays = 30 // Keep meals for 30 days
    }

    // MARK: - Private Properties
    private var cachedMeals: [EnhancedMealEntry] = []
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private init() {
        loadCachedMeals()
    }

    /// Get meals for a specific date
    func getMeals(for date: Date) async throws -> [EnhancedMealEntry] {
        let dateString = dateFormatter.string(from: date)
        let dayMeals = cachedMeals.filter { meal in
            let mealDateString = dateFormatter.string(from: meal.timestamp)
            return mealDateString == dateString
        }

        AppLogger.debug("[MEAL_DATA] Retrieved \(dayMeals.count) meals for \(dateString)", category: .energy)
        return dayMeals
    }

    /// Store a new meal entry
    func storeMeal(_ meal: EnhancedMealEntry) async throws {
        await MainActor.run {
            // Remove any existing meal with same ID (update scenario)
            cachedMeals.removeAll { $0.id == meal.id }

            // Add new meal
            cachedMeals.append(meal)

            // Sort by timestamp (most recent first)
            cachedMeals.sort { $0.timestamp > $1.timestamp }

            // Clean up old meals beyond storage limit
            cleanupOldMeals()

            // Save to UserDefaults
            saveCachedMeals()

            AppLogger.info("[MEAL_DATA] 💾 Stored meal: quality=\(meal.mealQuality), size=\(meal.estimatedSize.rawValue), movement=\(meal.movementMinutes)min", category: .energy)
        }
    }

    /// Get recent meals within specified hours
    func getRecentMeals(within hours: Double) async throws -> [EnhancedMealEntry] {
        let cutoffTime = Date().addingTimeInterval(-hours * 3600)
        let recentMeals = cachedMeals.filter { $0.timestamp >= cutoffTime }

        AppLogger.debug("[MEAL_DATA] Found \(recentMeals.count) meals within last \(hours) hours", category: .energy)
        return recentMeals
    }

    /// Get all stored meals (for analytics/patterns)
    func getAllMeals() async throws -> [EnhancedMealEntry] {
        return cachedMeals
    }
    
    /// Get all cached meals synchronously (for energy calculations)
    /// Note: This returns the in-memory cache, which is updated when meals are stored
    func getCachedMeals() -> [EnhancedMealEntry] {
        return cachedMeals
    }

    // MARK: - Private Methods

    private func loadCachedMeals() {
        guard let data = UserDefaults.standard.data(forKey: StorageConstants.mealsKey) else {
            AppLogger.info("[MEAL_DATA] No cached meals found", category: .energy)
            return
        }

        do {
            let meals = try JSONDecoder().decode([EnhancedMealEntry].self, from: data)
            cachedMeals = meals

            // Clean up old meals on load
            cleanupOldMeals()

            AppLogger.info("[MEAL_DATA] Loaded \(cachedMeals.count) cached meals", category: .energy)
        } catch {
            AppLogger.error("[MEAL_DATA] Failed to load cached meals: \(error)", category: .energy)
        }
    }

    private func saveCachedMeals() {
        do {
            let data = try JSONEncoder().encode(cachedMeals)
            UserDefaults.standard.set(data, forKey: StorageConstants.mealsKey)
            AppLogger.debug("[MEAL_DATA] Cached \(cachedMeals.count) meals to storage", category: .energy)
        } catch {
            AppLogger.error("[MEAL_DATA] Failed to save meals: \(error)", category: .energy)
        }
    }

    private func cleanupOldMeals() {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -StorageConstants.maxStorageDays, to: Date()) ?? Date()
        let originalCount = cachedMeals.count

        cachedMeals.removeAll { $0.timestamp < cutoffDate }

        if cachedMeals.count < originalCount {
            AppLogger.info("[MEAL_DATA] Cleaned up \(originalCount - cachedMeals.count) old meals", category: .energy)
        }
    }
}