import Foundation

// MARK: - Coffee Log Model
// Tracks user coffee intake throughout the day

struct CoffeeLog: Codable, Identifiable {
    let id: UUID
    let timestamp: Date
    let duringFocusBlock: Bool
    let blockId: UUID?
    
    init(id: UUID = UUID(), timestamp: Date = Date(), duringFocusBlock: Bool = false, blockId: UUID? = nil) {
        self.id = id
        self.timestamp = timestamp
        self.duringFocusBlock = duringFocusBlock
        self.blockId = blockId
    }
}

// MARK: - Coffee Constants
enum CoffeeConstants {
    static let maxDailyCups = 3
    static let optimalWindowStartHours: Int = 1 // 1.5 hours after wake
    static let optimalWindowEndHours: Int = -6 // 6 hours before sleep
    static let impactWindowHours: Int = 3 // Coffee affects energy for 3 hours
}

