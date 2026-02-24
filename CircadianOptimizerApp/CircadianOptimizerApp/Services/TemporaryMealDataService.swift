import Foundation

// MARK: - Temporary Meal Data Service
/// Mock service for simulated time calculations during onboarding baseline generation
/// Implements MealDataServiceProtocol for dependency injection

class TemporaryMealDataService: ObservableObject, MealDataServiceProtocol {
    private let providedMeals: [EnhancedMealEntry]
    
    init(meals: [EnhancedMealEntry]) {
        self.providedMeals = meals
    }
    
    func getMeals(for date: Date) async throws -> [EnhancedMealEntry] {
        let calendar = Calendar.current
        let dateComponents = calendar.dateComponents([.year, .month, .day], from: date)
        
        return providedMeals.filter { meal in
            let mealDateComponents = calendar.dateComponents([.year, .month, .day], from: meal.timestamp)
            return mealDateComponents == dateComponents
        }
    }
    
    func getAllMeals() async throws -> [EnhancedMealEntry] {
        return providedMeals
    }
    
    func getRecentMeals(within hours: Double) async throws -> [EnhancedMealEntry] {
        let cutoffTime = Date().addingTimeInterval(-hours * 3600)
        return providedMeals.filter { $0.timestamp >= cutoffTime }
    }
    
    func storeMeal(_ meal: EnhancedMealEntry) async throws {
        // No-op for temporary service
        AppLogger.debug("[TEMP_MEAL_DATA] Store meal called (no-op in temporary service)", category: .energy)
    }
}

