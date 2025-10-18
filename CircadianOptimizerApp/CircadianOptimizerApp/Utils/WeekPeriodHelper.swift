import Foundation

enum WeekPeriod: String, CaseIterable {
    case thisWeek = "This Week"
    case lastWeek = "Last Week"
}

struct WeekPeriodHelper {
    /// Get calendar week range (Sunday-Saturday) for a given period
    static func getWeekRange(for period: WeekPeriod) -> (start: Date, end: Date)? {
        var calendar = Calendar.current
        calendar.firstWeekday = 1  // Force Sunday as first day of week (1 = Sunday, 2 = Monday, etc.)
        let now = Date()

        switch period {
        case .thisWeek:
            // Get this week's Sunday-Saturday range
            guard let interval = calendar.dateInterval(of: .weekOfYear, for: now) else {
                return nil
            }
            return (start: interval.start, end: interval.end)

        case .lastWeek:
            // Get last week's Sunday-Saturday range
            guard let lastWeekDate = calendar.date(byAdding: .weekOfYear, value: -1, to: now),
                  let interval = calendar.dateInterval(of: .weekOfYear, for: lastWeekDate) else {
                return nil
            }
            return (start: interval.start, end: interval.end)
        }
    }
    
    /// Get array of dates for the week (Sunday-Saturday)
    static func getDaysInWeek(for period: WeekPeriod) -> [Date] {
        guard let range = getWeekRange(for: period) else { return [] }
        
        let calendar = Calendar.current
        var dates: [Date] = []
        var currentDate = range.start
        
        while currentDate < range.end {
            dates.append(currentDate)
            guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else {
                break
            }
            currentDate = nextDate
        }
        
        return dates
    }
    
    /// Get formatted week label (e.g., "Oct 13 - Oct 19")
    static func getWeekLabel(for period: WeekPeriod) -> String {
        guard let range = getWeekRange(for: period) else { return "" }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        
        let startStr = formatter.string(from: range.start)
        let endDate = Calendar.current.date(byAdding: .day, value: -1, to: range.end) ?? range.end
        let endStr = formatter.string(from: endDate)
        
        return "\(startStr) - \(endStr)"
    }
}
