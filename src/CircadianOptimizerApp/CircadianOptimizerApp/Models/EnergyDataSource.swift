import Foundation

// MARK: - Energy Data Source
/// Tracks the source of energy score data for visual differentiation
enum EnergyDataSource {
    case historical  // Stored historical data
    case current     // Live calculation for current hour
    case predicted   // Future prediction
}

