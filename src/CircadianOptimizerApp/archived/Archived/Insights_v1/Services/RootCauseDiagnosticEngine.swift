import Foundation
import SwiftUI

// MARK: - Root Cause Diagnostic Engine
/// Diagnoses root causes of energy mismatches between subjective and objective energy
/// Analyzes patterns to identify likely causes: sleep debt, chronotype, caffeine, stress, etc.
class RootCauseDiagnosticEngine: ObservableObject {
    
    // MARK: - Dependencies
    private weak var energyDataManager: EnergyDataManager?
    private weak var healthKitManager: HealthKitManager?
    private weak var coffeeManager: CoffeeManager?
    private weak var mismatchAnalyzer: EnergyMismatchAnalyzer?
    
    init(
        energyDataManager: EnergyDataManager? = nil,
        healthKitManager: HealthKitManager? = nil,
        coffeeManager: CoffeeManager? = nil,
        mismatchAnalyzer: EnergyMismatchAnalyzer? = nil
    ) {
        self.energyDataManager = energyDataManager
        self.healthKitManager = healthKitManager
        self.coffeeManager = coffeeManager
        self.mismatchAnalyzer = mismatchAnalyzer
    }
    
    func setDependencies(
        energyDataManager: EnergyDataManager,
        healthKitManager: HealthKitManager,
        coffeeManager: CoffeeManager? = nil,
        mismatchAnalyzer: EnergyMismatchAnalyzer
    ) {
        self.energyDataManager = energyDataManager
        self.healthKitManager = healthKitManager
        self.coffeeManager = coffeeManager
        self.mismatchAnalyzer = mismatchAnalyzer
    }
    
    // MARK: - Public API
    
    /// Diagnose root causes for energy mismatches
    func diagnoseRootCauses(mismatchAnalysis: EnergyMismatchAnalysis, blocks: [FocusBlock]) -> [RootCauseDiagnosis] {
        var diagnoses: [RootCauseDiagnosis] = []
        
        // 1. Sleep Debt Analysis
        if let sleepDebtDiagnosis = diagnoseSleepDebt(mismatchAnalysis: mismatchAnalysis) {
            diagnoses.append(sleepDebtDiagnosis)
        }
        
        // 2. Chronotype Mismatch
        if let chronotypeDiagnosis = diagnoseChronotypeMismatch(mismatchAnalysis: mismatchAnalysis, blocks: blocks) {
            diagnoses.append(chronotypeDiagnosis)
        }
        
        // 3. Caffeine Impact
        if let caffeineDiagnosis = diagnoseCaffeineImpact(mismatchAnalysis: mismatchAnalysis, blocks: blocks) {
            diagnoses.append(caffeineDiagnosis)
        }
        
        // 4. Stress/Adrenaline
        if let stressDiagnosis = diagnoseStressPattern(mismatchAnalysis: mismatchAnalysis, blocks: blocks) {
            diagnoses.append(stressDiagnosis)
        }
        
        // 5. Activity-Induced Energy
        if let activityDiagnosis = diagnoseActivityInducedEnergy(mismatchAnalysis: mismatchAnalysis, blocks: blocks) {
            diagnoses.append(activityDiagnosis)
        }
        
        // 6. Inconsistent Wake Time
        if let wakeTimeDiagnosis = diagnoseWakeTimeInconsistency(blocks: blocks) {
            diagnoses.append(wakeTimeDiagnosis)
        }
        
        // Sort by confidence (highest first)
        return diagnoses.sorted { $0.confidence > $1.confidence }
    }
    
    // MARK: - Diagnostic Methods
    
    /// Diagnose sleep debt as a root cause
    private func diagnoseSleepDebt(mismatchAnalysis: EnergyMismatchAnalysis) -> RootCauseDiagnosis? {
        guard let healthKit = healthKitManager else { return nil }
        
        let sleepDebtHours = healthKit.sleepDebtHours
        
        // If sleep debt > 2 hours and average gap > 1.0, likely contributor
        if sleepDebtHours > 2.0 && mismatchAnalysis.averageGap > 1.0 {
            let confidence = min(0.9, Double(sleepDebtHours) / 8.0 * 0.7 + 0.3)
            
            return RootCauseDiagnosis(
                cause: .sleepDebt,
                confidence: confidence,
                description: "You have \(String(format: "%.1f", sleepDebtHours)) hours of sleep debt. This can cause you to feel more tired than your circadian rhythm suggests.",
                evidence: "Sleep debt: \(String(format: "%.1f", sleepDebtHours))h, Average energy gap: \(String(format: "%.1f", mismatchAnalysis.averageGap)) points",
                recommendation: "Prioritize getting \(String(format: "%.0f", ceil(sleepDebtHours))) hours of extra sleep over the next few days to restore energy balance.",
                impact: .high
            )
        }
        
        return nil
    }
    
    /// Diagnose chronotype mismatch
    private func diagnoseChronotypeMismatch(mismatchAnalysis: EnergyMismatchAnalysis, blocks: [FocusBlock]) -> RootCauseDiagnosis? {
        guard let energyDataManager = energyDataManager else { return nil }
        
        // Analyze if user consistently has high energy at night (night owl pattern)
        let eveningMismatches = mismatchAnalysis.consistentPatterns.filter { pattern in
            pattern.hour >= 20 && pattern.direction == .higher
        }
        
        if !eveningMismatches.isEmpty {
            let avgEveningGap = eveningMismatches.map { $0.averageGap }.reduce(0, +) / Double(eveningMismatches.count)
            
            if avgEveningGap > 1.5 {
                let confidence = min(0.85, Double(eveningMismatches.count) / 5.0 * 0.6 + 0.4)
                
                return RootCauseDiagnosis(
                    cause: .chronotypeMismatch,
                    confidence: confidence,
                    description: "You consistently report high energy in the evening (9-11 PM) when your circadian rhythm expects low energy. This suggests you may be a night owl chronotype.",
                    evidence: "\(eveningMismatches.count) evening hours with high energy mismatch (avg gap: \(String(format: "%.1f", avgEveningGap)))",
                    recommendation: "Consider adjusting your schedule to align with your natural chronotype. Schedule important work during your natural peak hours.",
                    impact: .high
                )
            }
        }
        
        // Check for morning lark pattern (low energy in morning)
        let morningMismatches = mismatchAnalysis.consistentPatterns.filter { pattern in
            pattern.hour >= 6 && pattern.hour <= 9 && pattern.direction == .lower
        }
        
        if !morningMismatches.isEmpty {
            let avgMorningGap = morningMismatches.map { $0.averageGap }.reduce(0, +) / Double(morningMismatches.count)
            
            if avgMorningGap > 1.5 {
                let confidence = min(0.8, Double(morningMismatches.count) / 5.0 * 0.6 + 0.3)
                
                return RootCauseDiagnosis(
                    cause: .chronotypeMismatch,
                    confidence: confidence,
                    description: "You consistently report lower energy in the morning when your circadian rhythm expects higher energy. Your natural peak may be later in the day.",
                    evidence: "\(morningMismatches.count) morning hours with low energy mismatch (avg gap: \(String(format: "%.1f", avgMorningGap)))",
                    recommendation: "Try scheduling lighter tasks in the morning and important work in the afternoon when your energy naturally peaks.",
                    impact: .medium
                )
            }
        }
        
        return nil
    }
    
    /// Diagnose caffeine impact
    private func diagnoseCaffeineImpact(mismatchAnalysis: EnergyMismatchAnalysis, blocks: [FocusBlock]) -> RootCauseDiagnosis? {
        // Check if blocks with coffee context tags show higher energy than expected
        let coffeeBlocks = blocks.filter { $0.contextTags.contains(.hadCoffee) && $0.reportedEnergyLevel != nil }
        guard coffeeBlocks.count >= 3 else { return nil }
        
        guard let energyDataManager = energyDataManager else { return nil }
        
        var coffeeGaps: [Double] = []
        for block in coffeeBlocks {
            guard let reportedEnergy = block.reportedEnergyLevel else { continue }
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = energyDataManager.getTCMEnergyScore(for: hour)
            let gap = Double(reportedEnergy) - tcmEnergy // Positive = higher than expected
            coffeeGaps.append(gap)
        }
        
        let avgCoffeeGap = coffeeGaps.reduce(0, +) / Double(coffeeGaps.count)
        
        // If coffee consistently boosts energy above expected
        if avgCoffeeGap > 1.0 {
            let confidence = min(0.75, Double(coffeeBlocks.count) / 10.0 * 0.5 + 0.4)
            
            return RootCauseDiagnosis(
                cause: .caffeine,
                confidence: confidence,
                description: "Your energy is consistently higher than expected when you've had coffee. Caffeine may be masking your natural energy patterns.",
                evidence: "\(coffeeBlocks.count) blocks with coffee show +\(String(format: "%.1f", avgCoffeeGap)) points above expected energy",
                recommendation: "Try reducing evening caffeine intake to see your natural energy patterns. Consider timing coffee for when you actually need a boost, not when you're already energetic.",
                impact: .medium
            )
        }
        
        return nil
    }
    
    /// Diagnose stress/adrenaline patterns
    private func diagnoseStressPattern(mismatchAnalysis: EnergyMismatchAnalysis, blocks: [FocusBlock]) -> RootCauseDiagnosis? {
        // Check for high energy during typically low-energy times (stress/adrenaline)
        let stressPatterns = mismatchAnalysis.consistentPatterns.filter { pattern in
            // High energy during late evening/night (9 PM - 1 AM) when TCM expects low
            (pattern.hour >= 21 || pattern.hour <= 1) && pattern.direction == .higher && pattern.averageGap > 1.5
        }
        
        if !stressPatterns.isEmpty {
            let confidence = min(0.7, Double(stressPatterns.count) / 5.0 * 0.5 + 0.3)
            
            return RootCauseDiagnosis(
                cause: .stressAdrenaline,
                confidence: confidence,
                description: "You're experiencing high energy during times when your body naturally expects low energy. This could be due to stress, adrenaline, or overstimulation.",
                evidence: "\(stressPatterns.count) late evening/night hours with high energy mismatch",
                recommendation: "Practice stress management techniques. Consider reducing screen time, implementing a wind-down routine, and ensuring adequate recovery time.",
                impact: .medium
            )
        }
        
        return nil
    }
    
    /// Diagnose activity-induced energy
    private func diagnoseActivityInducedEnergy(mismatchAnalysis: EnergyMismatchAnalysis, blocks: [FocusBlock]) -> RootCauseDiagnosis? {
        // Check if exercise blocks show higher energy than expected
        let exerciseBlocks = blocks.filter { $0.type == .exercise && $0.reportedEnergyLevel != nil }
        guard exerciseBlocks.count >= 3 else { return nil }
        
        guard let energyDataManager = energyDataManager else { return nil }
        
        var exerciseGaps: [Double] = []
        for block in exerciseBlocks {
            guard let reportedEnergy = block.reportedEnergyLevel else { continue }
            let hour = Calendar.current.component(.hour, from: block.startTime)
            let tcmEnergy = energyDataManager.getTCMEnergyScore(for: hour)
            let gap = Double(reportedEnergy) - tcmEnergy
            exerciseGaps.append(gap)
        }
        
        let avgExerciseGap = exerciseGaps.reduce(0, +) / Double(exerciseGaps.count)
        
        if avgExerciseGap > 1.0 {
            let confidence = min(0.7, Double(exerciseBlocks.count) / 10.0 * 0.5 + 0.3)
            
            return RootCauseDiagnosis(
                cause: .activityInduced,
                confidence: confidence,
                description: "Exercise appears to boost your energy above your natural circadian pattern. This is normal and healthy - exercise can temporarily increase alertness.",
                evidence: "Exercise blocks show +\(String(format: "%.1f", avgExerciseGap)) points above expected energy",
                recommendation: "This is actually a positive pattern! Exercise is boosting your energy. Consider timing workouts strategically to maximize this effect.",
                impact: .low // This is actually good, not a problem
            )
        }
        
        return nil
    }
    
    /// Diagnose inconsistent wake time
    private func diagnoseWakeTimeInconsistency(blocks: [FocusBlock]) -> RootCauseDiagnosis? {
        // Analyze wake times from morning blocks or reflections
        // For now, we'll check if there's significant variance in morning energy patterns
        // This is a simplified check - in a full implementation, we'd track actual wake times
        
        let morningBlocks = blocks.filter {
            let hour = Calendar.current.component(.hour, from: $0.startTime)
            return hour >= 6 && hour <= 10 && $0.reportedEnergyLevel != nil
        }
        
        guard morningBlocks.count >= 5 else { return nil }
        
        // Calculate variance in morning energy
        let morningEnergies = morningBlocks.compactMap { $0.reportedEnergyLevel }.map { Double($0) }
        let mean = morningEnergies.reduce(0, +) / Double(morningEnergies.count)
        let variance = morningEnergies.map { pow($0 - mean, 2) }.reduce(0, +) / Double(morningEnergies.count)
        let stdDev = sqrt(variance)
        
        // High variance suggests inconsistent wake times
        if stdDev > 1.2 {
            let confidence = min(0.65, Double(morningBlocks.count) / 10.0 * 0.5 + 0.3)
            
            return RootCauseDiagnosis(
                cause: .inconsistentWakeTime,
                confidence: confidence,
                description: "Your morning energy levels are highly variable, suggesting inconsistent wake times. This can disrupt your circadian rhythm.",
                evidence: "Morning energy variance: \(String(format: "%.2f", stdDev)) (high variability)",
                recommendation: "Try to wake up at the same time every day, even on weekends. Consistency in wake time is crucial for circadian rhythm alignment.",
                impact: .high
            )
        }
        
        return nil
    }
}

// MARK: - Root Cause Diagnosis Models

struct RootCauseDiagnosis: Identifiable {
    let id = UUID()
    let cause: RootCause
    let confidence: Double // 0.0 to 1.0
    let description: String
    let evidence: String
    let recommendation: String
    let impact: DiagnosisImpact
}

enum RootCause: String, CaseIterable {
    case sleepDebt = "sleepDebt"
    case chronotypeMismatch = "chronotypeMismatch"
    case caffeine = "caffeine"
    case stressAdrenaline = "stressAdrenaline"
    case activityInduced = "activityInduced"
    case inconsistentWakeTime = "inconsistentWakeTime"
    case healthCondition = "healthCondition" // Placeholder for future
    case medication = "medication" // Placeholder for future
    
    var displayName: String {
        switch self {
        case .sleepDebt:
            return "Sleep Debt"
        case .chronotypeMismatch:
            return "Chronotype Mismatch"
        case .caffeine:
            return "Caffeine Impact"
        case .stressAdrenaline:
            return "Stress/Adrenaline"
        case .activityInduced:
            return "Activity-Induced Energy"
        case .inconsistentWakeTime:
            return "Inconsistent Wake Time"
        case .healthCondition:
            return "Health Condition"
        case .medication:
            return "Medication"
        }
    }
    
    var icon: String {
        switch self {
        case .sleepDebt:
            return "bed.double.fill"
        case .chronotypeMismatch:
            return "clock.arrow.circlepath"
        case .caffeine:
            return "cup.and.saucer.fill"
        case .stressAdrenaline:
            return "waveform.path.ecg"
        case .activityInduced:
            return "figure.run"
        case .inconsistentWakeTime:
            return "alarm.fill"
        case .healthCondition:
            return "cross.case.fill"
        case .medication:
            return "pills.fill"
        }
    }
}

enum DiagnosisImpact {
    case low
    case medium
    case high
    
    var displayName: String {
        switch self {
        case .low:
            return "Low Impact"
        case .medium:
            return "Medium Impact"
        case .high:
            return "High Impact"
        }
    }
    
    var color: Color {
        switch self {
        case .low:
            return .blue
        case .medium:
            return .orange
        case .high:
            return .red
        }
    }
}

