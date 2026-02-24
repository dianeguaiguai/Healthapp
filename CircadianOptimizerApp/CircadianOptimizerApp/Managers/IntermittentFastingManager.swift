import Foundation
import SwiftUI

// MARK: - Fasting Protocol
enum FastingProtocol: String, Codable, CaseIterable {
    case sixteenEight = "16:8"
    case eighteenSix = "18:6"
    case twentyFour = "20:4"
    case omad = "OMAD"
    case fiveTwo = "5:2"
    case custom = "Custom"
    
    var fastingHours: Int {
        switch self {
        case .sixteenEight: return 16
        case .eighteenSix: return 18
        case .twentyFour: return 20
        case .omad: return 23
        case .fiveTwo: return 0 // Special case - handled differently
        case .custom: return 16 // Default, user can customize
        }
    }
    
    var eatingWindowHours: Int {
        switch self {
        case .sixteenEight: return 8
        case .eighteenSix: return 6
        case .twentyFour: return 4
        case .omad: return 1
        case .fiveTwo: return 24 // Special case
        case .custom: return 8
        }
    }
}

// MARK: - Fasting Window
struct FastingWindow: Identifiable {
    let id = UUID()
    let startTime: Date
    let endTime: Date
    let isEatingWindow: Bool
}

// MARK: - Meal Log Entry
struct MealLogEntry: Identifiable, Codable {
    let id = UUID()
    let timestamp: Date
    let mealType: String // "breakfast", "lunch", "dinner", "snack"
    let notes: String?

    init(timestamp: Date = Date(), mealType: String = "meal", notes: String? = nil) {
        self.timestamp = timestamp
        self.mealType = mealType
        self.notes = notes
    }

    // Only encode/decode the data fields, not the computed ID
    enum CodingKeys: String, CodingKey {
        case timestamp, mealType, notes
    }
}

// MARK: - Intermittent Fasting Manager
class IntermittentFastingManager: ObservableObject {
    static let shared = IntermittentFastingManager()
    
    @Published var activeProtocol: FastingProtocol?
    @Published var eatingWindowStart: Date?
    @Published var eatingWindowEnd: Date?
    @Published var customFastingHours: Int = 16
    @Published var customEatingHours: Int = 8
    @Published var mealLogs: [MealLogEntry] = []
    
    private let saveKey = "intermittentFasting.v1"
    private let protocolKey = "intermittentFastingProtocol"
    private let eatingWindowStartKey = "eatingWindowStart"
    private let customFastingHoursKey = "customFastingHours"
    private let customEatingHoursKey = "customEatingHours"
    private let mealLogsKey = "mealLogs"
    
    private init() {
        loadSettings()
        updateWindowsForToday()
        setupNotificationObservers()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Notification Observers

    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWakeSleepTimeChange),
            name: .userWakeSleepTimeChanged,
            object: nil
        )
    }

    @objc private func handleWakeSleepTimeChange() {
        // Update eating windows when wake/sleep times change
        updateWindowsForToday()

        // Trigger UI updates
        DispatchQueue.main.async {
            self.objectWillChange.send()
        }
    }
    
    var isActive: Bool {
        activeProtocol != nil
    }
    
    func setProtocol(_ fastingProtocol: FastingProtocol, eatingWindowStart: Date? = nil) {
        activeProtocol = fastingProtocol
        if let start = eatingWindowStart {
            self.eatingWindowStart = start
            calculateEatingWindowEnd()
        } else {
            // Default: start eating window at 12 PM if not specified
            let calendar = Calendar.current
            let defaultStart = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
            self.eatingWindowStart = defaultStart
            calculateEatingWindowEnd()
        }

        // Keep preferred meal start in sync so non-IF days use the same anchor
        if let start = self.eatingWindowStart {
            UserPreferencesManager.shared.preferredMealStartTime = start
        }

        saveSettings()
    }
    
    func disableProtocol() {
        activeProtocol = nil
        eatingWindowStart = nil
        eatingWindowEnd = nil
        saveSettings()
    }
    
    func isInEatingWindow(at time: Date = Date()) -> Bool {
        guard let start = eatingWindowStart, let end = eatingWindowEnd else { return false }
        let calendar = Calendar.current

        // Convert all times to today's date for comparison
        let timeComponents = calendar.dateComponents([.hour, .minute], from: time)
        let startComponents = calendar.dateComponents([.hour, .minute], from: start)
        let endComponents = calendar.dateComponents([.hour, .minute], from: end)

        let today = calendar.startOfDay(for: time)

        guard let todayTime = calendar.date(bySettingHour: timeComponents.hour ?? 0, minute: timeComponents.minute ?? 0, second: 0, of: today),
              let todayStart = calendar.date(bySettingHour: startComponents.hour ?? 0, minute: startComponents.minute ?? 0, second: 0, of: today),
              let todayEnd = calendar.date(bySettingHour: endComponents.hour ?? 0, minute: endComponents.minute ?? 0, second: 0, of: today) else {
            return false
        }

        // Check if we're in the eating window on the same day
        if todayTime >= todayStart && todayTime <= todayEnd {
            return true
        }

        // Handle case where eating window spans midnight
        if todayStart > todayEnd {
            return todayTime >= todayStart || todayTime <= todayEnd
        }

        return false
    }
    
    func timeRemainingInWindow(at time: Date = Date()) -> TimeInterval {
        guard isInEatingWindow(at: time), let end = eatingWindowEnd else {
            return 0
        }
        let calendar = Calendar.current

        // Convert end time to today's date for comparison
        let endComponents = calendar.dateComponents([.hour, .minute], from: end)
        let today = calendar.startOfDay(for: time)

        guard let todayEnd = calendar.date(bySettingHour: endComponents.hour ?? 0, minute: endComponents.minute ?? 0, second: 0, of: today) else {
            return 0
        }

        return max(0, todayEnd.timeIntervalSince(time))
    }
    
    func timeElapsedFasting(at time: Date = Date()) -> TimeInterval {
        guard !isInEatingWindow(at: time), let start = eatingWindowStart, let end = eatingWindowEnd else {
            return 0
        }
        let calendar = Calendar.current

        // Convert times to today's date for comparison
        let timeComponents = calendar.dateComponents([.hour, .minute], from: time)
        let startComponents = calendar.dateComponents([.hour, .minute], from: start)
        let endComponents = calendar.dateComponents([.hour, .minute], from: end)
        let today = calendar.startOfDay(for: time)

        guard let todayTime = calendar.date(bySettingHour: timeComponents.hour ?? 0, minute: timeComponents.minute ?? 0, second: 0, of: today),
              let todayStart = calendar.date(bySettingHour: startComponents.hour ?? 0, minute: startComponents.minute ?? 0, second: 0, of: today),
              let todayEnd = calendar.date(bySettingHour: endComponents.hour ?? 0, minute: endComponents.minute ?? 0, second: 0, of: today) else {
            return 0
        }

        // If we're fasting after eating window ended
        if todayTime > todayEnd {
            return todayTime.timeIntervalSince(todayEnd)
        }

        // If we're fasting before eating window starts
        if todayTime < todayStart {
            // Calculate time since yesterday's eating window ended
            let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
            if let yesterdayEnd = calendar.date(bySettingHour: endComponents.hour ?? 0, minute: endComponents.minute ?? 0, second: 0, of: yesterday) {
                return todayTime.timeIntervalSince(yesterdayEnd)
            }
        }

        return 0
    }
    
    func calculateEatingWindowEnd() {
        guard let start = eatingWindowStart, let fastingProtocol = activeProtocol else { return }
        let eatingHours = fastingProtocol == .custom ? customEatingHours : fastingProtocol.eatingWindowHours
        eatingWindowEnd = Calendar.current.date(byAdding: .hour, value: eatingHours, to: start)
    }
    
    func updateWindowsForToday() {
        guard let _ = activeProtocol else { return }
        
        // If eating window hasn't been set or is from yesterday, reset for today
        let calendar = Calendar.current
        if let start = eatingWindowStart, !calendar.isDateInToday(start) {
            // Reset to same time but today's date
            let hour = calendar.component(.hour, from: start)
            let minute = calendar.component(.minute, from: start)
            eatingWindowStart = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: Date())
            calculateEatingWindowEnd()
            saveSettings()
        }
    }
    
    func getMealWindowsForDay(date: Date = Date()) -> [FastingWindow] {
        guard let fastingProtocol = activeProtocol, let start = eatingWindowStart, let _ = eatingWindowEnd else {
            return []
        }
        
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        
        // Adjust start/end to be on the specified date
        let startHour = calendar.component(.hour, from: start)
        let startMinute = calendar.component(.minute, from: start)
        let eatingStart = calendar.date(bySettingHour: startHour, minute: startMinute, second: 0, of: dayStart) ?? dayStart
        
        let eatingEnd = calendar.date(byAdding: .hour, value: fastingProtocol == .custom ? customEatingHours : fastingProtocol.eatingWindowHours, to: eatingStart) ?? eatingStart
        
        var windows: [FastingWindow] = []
        
        // Check if eating window spans midnight
        if eatingEnd > eatingStart.addingTimeInterval(12 * 3600) {
            // Window likely spans midnight, handle differently
            let nextDayStart = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            
            // Fasting period before eating window (if any)
            if eatingStart > dayStart {
                windows.append(FastingWindow(
                    startTime: dayStart,
                    endTime: eatingStart,
                    isEatingWindow: false
                ))
            }
            
            // Eating window (may span midnight)
            if eatingEnd <= nextDayStart {
                windows.append(FastingWindow(
                    startTime: eatingStart,
                    endTime: eatingEnd,
                    isEatingWindow: true
                ))
            } else {
                // Eating window spans midnight - split into two
                windows.append(FastingWindow(
                    startTime: eatingStart,
                    endTime: nextDayStart,
                    isEatingWindow: true
                ))
            }
        } else {
            // Normal case: eating window doesn't span midnight
            // Fasting period before eating window
            if eatingStart > dayStart {
                windows.append(FastingWindow(
                    startTime: dayStart,
                    endTime: eatingStart,
                    isEatingWindow: false
                ))
            }
            
            // Eating window
            windows.append(FastingWindow(
                startTime: eatingStart,
                endTime: eatingEnd,
                isEatingWindow: true
            ))
            
            // Fasting period after eating window
            let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            if eatingEnd < nextDay {
                windows.append(FastingWindow(
                    startTime: eatingEnd,
                    endTime: nextDay,
                    isEatingWindow: false
                ))
            }
        }
        
        return windows
    }

    // MARK: - Meal Logging Functions

    func logMeal(mealType: String = "meal", notes: String? = nil) {
        let newMeal = MealLogEntry(mealType: mealType, notes: notes)
        mealLogs.append(newMeal)
        saveMealLogs()

        // Debug logging
        print("✅ Meal logged: \(mealType) at \(newMeal.timestamp)")
        print("📊 Total meals logged: \(mealLogs.count)")
        print("📅 Today's meals: \(getMealsForToday().count)")
    }

    func getMealsForToday() -> [MealLogEntry] {
        let calendar = Calendar.current
        return mealLogs.filter { calendar.isDateInToday($0.timestamp) }
    }

    func getMealsForDate(_ date: Date) -> [MealLogEntry] {
        let calendar = Calendar.current
        return mealLogs.filter { calendar.isDate($0.timestamp, inSameDayAs: date) }
    }

    func deleteMealLog(withId id: UUID) {
        mealLogs.removeAll { $0.id == id }
        saveMealLogs()
    }

    private func saveMealLogs() {
        do {
            let data = try JSONEncoder().encode(mealLogs)
            UserDefaults.standard.set(data, forKey: mealLogsKey)
        } catch {
            print("Failed to save meal logs: \(error)")
        }
    }

    private func loadMealLogs() {
        guard let data = UserDefaults.standard.data(forKey: mealLogsKey) else { return }
        do {
            mealLogs = try JSONDecoder().decode([MealLogEntry].self, from: data)
        } catch {
            print("Failed to load meal logs: \(error)")
        }
    }

    private func saveSettings() {
        // Save protocol
        if let fastingProtocol = activeProtocol {
            UserDefaults.standard.set(fastingProtocol.rawValue, forKey: protocolKey)
        } else {
            UserDefaults.standard.removeObject(forKey: protocolKey)
        }
        
        // Save eating window start
        if let start = eatingWindowStart {
            UserDefaults.standard.set(start, forKey: eatingWindowStartKey)
        } else {
            UserDefaults.standard.removeObject(forKey: eatingWindowStartKey)
        }
        
        // Save custom hours
        UserDefaults.standard.set(customFastingHours, forKey: customFastingHoursKey)
        UserDefaults.standard.set(customEatingHours, forKey: customEatingHoursKey)
    }
    
    private func loadSettings() {
        // Load protocol
        if let protocolString = UserDefaults.standard.string(forKey: protocolKey),
           let fastingProtocol = FastingProtocol(rawValue: protocolString) {
            activeProtocol = fastingProtocol
        }
        
        // Load eating window start
        if let start = UserDefaults.standard.object(forKey: eatingWindowStartKey) as? Date {
            eatingWindowStart = start
            calculateEatingWindowEnd()
        }
        
        // Load custom hours
        if UserDefaults.standard.object(forKey: customFastingHoursKey) != nil {
            customFastingHours = UserDefaults.standard.integer(forKey: customFastingHoursKey)
        }
        if UserDefaults.standard.object(forKey: customEatingHoursKey) != nil {
            customEatingHours = UserDefaults.standard.integer(forKey: customEatingHoursKey)
        }

        // Load meal logs
        loadMealLogs()
    }
}

