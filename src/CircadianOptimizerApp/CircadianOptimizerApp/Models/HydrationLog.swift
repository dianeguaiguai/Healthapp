import Foundation

// MARK: - Hydration Log Model
// Tracks user hydration throughout the day

struct HydrationLog: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let amount: Int // in ml
    let duringFocusBlock: Bool
    let blockId: UUID?
    
    init(id: UUID = UUID(), timestamp: Date = Date(), amount: Int, duringFocusBlock: Bool = false, blockId: UUID? = nil) {
        self.id = id
        self.timestamp = timestamp
        self.amount = amount
        self.duringFocusBlock = duringFocusBlock
        self.blockId = blockId
    }
}

// MARK: - Hydration Constants
enum HydrationConstants {
    static let defaultDailyGoal = 2000 // ml
    static let reminderInterval: TimeInterval = 90 * 60 // 90 minutes in seconds
    static let quickLogAmount250ml = 250
    static let quickLogAmount500ml = 500
}



