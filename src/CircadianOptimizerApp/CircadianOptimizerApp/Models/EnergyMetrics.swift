import Foundation

// MARK: - Daily Energy Metrics
/// Common metrics for measuring daily energy quality
/// Used in both onboarding analysis and solo insights
struct DailyEnergyMetrics: Codable {
    let date: Date
    let workEnergy: Double      // Metric 1: Average energy during work hours
    let peakHours: Double       // Metric 2: Hours with energy > 50%
    
    // Legacy property names for backward compatibility (deprecated)
    @available(*, deprecated, renamed: "workEnergy")
    var wakeEnergyAverage: Double { workEnergy }
    
    @available(*, deprecated, renamed: "peakHours")
    var highEnergyDuration: Double { peakHours }
    
    // Helper computed properties for display
    var workEnergyPercentage: Int {
        // Convert 0-6 scale to 0-100%
        return Int(round((workEnergy / 6.0) * 100.0))
    }
    
    // Legacy property name
    @available(*, deprecated, renamed: "workEnergyPercentage")
    var wakeEnergyPercentage: Int { workEnergyPercentage }
    
    var peakHoursCount: Int {
        // Return actual hours count
        return Int(peakHours)
    }
    
    // Legacy property (deprecated - use peakHoursCount instead)
    @available(*, deprecated, renamed: "peakHoursCount")
    var capacityPercentage: Int {
        // High energy duration out of 16 active hours (6 AM - 10 PM)
        return Int(round((peakHours / 16.0) * 100.0))
    }
}

