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
    
    /// Personalized anchor for Focus Energy normalization.
    /// Uses onboarding-derived S_GOLD when available so 100% means "your optimized ideal".
    /// Falls back to the global chart anchor when S_GOLD is unavailable.
    private var focusEnergyAnchor: Double {
        let personalized = UserPreferencesManager.shared.idealWorkEnergy
        if personalized.isFinite, personalized > 0.1 {
            return personalized
        }
        return AppConstants.EnergyScoring.chartNormalizationAnchor
    }

    /// True when work energy exceeds the user's personalized ideal anchor.
    var workEnergyIsPeak: Bool {
        return workEnergy > focusEnergyAnchor
    }

    var workEnergyPercentage: Int {
        let ratio = workEnergy / focusEnergyAnchor // linear 0–1 (may exceed 1.0 on peak days)
        let clamped = min(1.0, max(0.0, ratio))
        let curved = pow(clamped, 0.65)       // sigmoid-like: maps 50% → ~64%, 100% → 100%
        return min(100, Int(round(curved * 100.0)))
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

