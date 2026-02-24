import Foundation

// MARK: - Genetic Algorithm Work Energy Optimizer

/// Genetic Algorithm-based optimizer for work schedules
/// Explores solution space more thoroughly than heuristic approaches
class GeneticWorkEnergyOptimizer {
    static let shared = GeneticWorkEnergyOptimizer()
    
    private init() {}
    
    // GA Parameters
    // ✅ OPTIMIZED: Further reduced for better performance
    private let populationSize = 20  // ✅ REDUCED from 30 (33% reduction)
    private let maxGenerations = 30  // ✅ REDUCED from 50 (40% reduction)
    private let mutationRate = 0.15
    private let crossoverRate = 0.7
    private let elitismCount = 2  // ✅ REDUCED from 3
    private let tournamentSize = 3
    private let minSpacing: TimeInterval = 15 * 60  // 15 minutes
    private let maxActivities = 6
    
    // ✅ ADD: White-collar worker constraints
    private let maxExerciseSessions = 1  // Max 1 exercise session per day (realistic for white-collar)
    private let minExerciseSessions = 1  // ✅ ADD: At least 1 exercise session per day
    private let minFocusBlocks = 2  // At least 2 focus blocks per day
    private let minHighEnergyFocusBlocks = 2  // ✅ ADD: At least 2-3 high-energy focus blocks
    private let maxHighEnergyFocusBlocks = 3  // ✅ ADD: Up to 3 high-energy focus blocks
    private let minRecoverySessions = 1  // ✅ ADD: At least 1 recovery session per day
    private let maxExerciseDurationPerDay: TimeInterval = 60 * 60  // Max 60 minutes total exercise per day
    private let maxTotalExerciseDuration: TimeInterval = 90 * 60  // Absolute max 90 minutes (for very active users)
    
    // MARK: - Chromosome Representation
    
    struct ScheduleChromosome {
        var genes: [ActivityGene]
        
        struct ActivityGene {
            let activityType: WorkActivityType
            let startHour: Int
            let startMinute: Int  // 0, 15, 30, 45
            let duration: TimeInterval
            
            var startTime: Date {
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())
                return calendar.date(bySettingHour: startHour, minute: startMinute, second: 0, of: today) ?? today
            }
            
            var endTime: Date {
                startTime.addingTimeInterval(duration)
            }
        }
    }
    
    // MARK: - Main Optimization
    
    func optimize(
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        workStartHour: Int,
        workEndHour: Int,
        energyRequirements: [FocusBlockType: Double],
        focusDuration: TimeInterval,
        dopamineProfile: DopamineSensitivityProfile,
        highEnergyActivities: Set<String>,
        userHabits: OnboardingHealthData,
        userPreferences: UserPreferencesManager,
        onboardingReport: OnboardingHealthReport? = nil  // ✅ ADD: Pass report for sleep/light data
    ) -> OptimizedWorkSchedule? {
        AppLogger.info("🧬 [GA_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🧬 [GA_OPTIMIZER] Starting Genetic Algorithm optimization", category: .energy)
        AppLogger.info("🧬 [GA_OPTIMIZER] Population: \(populationSize), Generations: \(maxGenerations)", category: .energy)
        
        // ✅ OPTIMIZE: Pre-calculate energy scores once for all work hours (before initialization)
        let cachedEnergyScores = precalculateEnergyScores(workHours: workHours)
        
        // 1. Initialize population
        var population = initializePopulation(
            workHours: workHours,
            workStartHour: workStartHour,
            focusDuration: focusDuration,
            highEnergyActivities: highEnergyActivities,
            dopamineProfile: dopamineProfile,
            userPreferences: userPreferences,
            energyRequirements: energyRequirements,
            cachedEnergyScores: cachedEnergyScores  // ✅ ADD: Pass cached scores
        )
        
        var bestFitness: Double = -Double.infinity
        var bestChromosome: ScheduleChromosome?
        var convergenceCount = 0
        let convergenceThreshold = 10  // Stop if no improvement for 10 generations
        
        // 2. Evolve
        for generation in 0..<maxGenerations {
            // Evaluate fitness
            let fitnessScores = evaluatePopulation(
                population: population,
                baselineProfile: baselineProfile,
                workHours: workHours,
                energyRequirements: energyRequirements,
                dopamineProfile: dopamineProfile,
                userHabits: userHabits,
                highEnergyActivities: highEnergyActivities,
                generation: generation,  // ✅ ADD: Pass generation for conditional energy matching
                cachedEnergyScores: cachedEnergyScores,  // ✅ ADD: Pass cached scores
                onboardingReport: onboardingReport  // ✅ ADD: Pass report for sleep/light data
            )
            
            // Track best
            if let maxFitness = fitnessScores.max(), maxFitness > bestFitness {
                let bestIndex = fitnessScores.firstIndex(of: maxFitness)!
                bestFitness = maxFitness
                bestChromosome = population[bestIndex]
                convergenceCount = 0
                
                // ✅ DEBUG: Log activity type diversity in best schedule
                let activityTypes = bestChromosome!.genes.map { $0.activityType }
                let exerciseCount = activityTypes.filter { if case .exercise = $0 { return true }; return false }.count
                let focusCount = activityTypes.filter { if case .focusBlock = $0 { return true }; return false }.count
                let recoveryCount = activityTypes.filter { if case .recovery = $0 { return true }; return false }.count
                
                AppLogger.info("🧬 [GA_OPTIMIZER] Generation \(generation): Best fitness = \(String(format: "%.2f", maxFitness))", category: .energy)
                AppLogger.info("🧬 [GA_OPTIMIZER] Best schedule diversity: \(exerciseCount) exercise, \(focusCount) focus, \(recoveryCount) recovery", category: .energy)
            } else {
                convergenceCount += 1
            }
            
            // Early stopping
            if convergenceCount >= convergenceThreshold {
                AppLogger.info("🧬 [GA_OPTIMIZER] Converged after \(generation) generations", category: .energy)
                break
            }
            
            // Create new population
            var newPopulation: [ScheduleChromosome] = []
            
            // Elitism: keep best schedules
            let sorted = population.enumerated().sorted { 
                fitnessScores[$0.offset] > fitnessScores[$1.offset] 
            }
            
            for i in 0..<min(elitismCount, sorted.count) {
                newPopulation.append(sorted[i].element)
            }
            
            // Generate offspring
            while newPopulation.count < populationSize {
                let parent1 = tournamentSelection(
                    population: population,
                    fitness: fitnessScores
                )
                let parent2 = tournamentSelection(
                    population: population,
                    fitness: fitnessScores
                )
                
                if Double.random(in: 0...1) < crossoverRate {
                    let offspring = crossover(
                        parent1: parent1,
                        parent2: parent2,
                        workHours: workHours
                    )
                    newPopulation.append(offspring)
                } else {
                    newPopulation.append(parent1)
                }
            }
            
            // Mutation
            for i in elitismCount..<newPopulation.count {
                if Double.random(in: 0...1) < mutationRate {
                    newPopulation[i] = mutate(
                        chromosome: newPopulation[i],
                        workHours: workHours,
                        focusDuration: focusDuration,
                        highEnergyActivities: highEnergyActivities,
                        userPreferences: userPreferences,
                        energyRequirements: energyRequirements,
                        cachedEnergyScores: cachedEnergyScores  // ✅ ADD: Pass cached scores
                    )
                }
            }
            
            population = newPopulation
        }
        
        // 3. Convert best chromosome to schedule
        guard let best = bestChromosome else {
            AppLogger.error("🧬 [GA_OPTIMIZER] ❌ No solution found", category: .energy)
            return nil
        }
        
        let schedule = convertToSchedule(
            chromosome: best,
            baselineProfile: baselineProfile,
            workHours: workHours,
            energyRequirements: energyRequirements,
            dopamineProfile: dopamineProfile,
            userHabits: userHabits,
            onboardingReport: onboardingReport  // ✅ ADD: Pass report
        )
        
        AppLogger.info("🧬 [GA_OPTIMIZER] ✅ Best work energy: \(String(format: "%.2f", schedule.workEnergy))", category: .energy)
        AppLogger.info("🧬 [GA_OPTIMIZER] ═══════════════════════════════════════", category: .energy)
        
        return schedule
    }
    
    // MARK: - Initialization
    
    private func initializePopulation(
        workHours: Set<Int>,
        workStartHour: Int,
        focusDuration: TimeInterval,
        highEnergyActivities: Set<String>,
        dopamineProfile: DopamineSensitivityProfile,
        userPreferences: UserPreferencesManager,
        energyRequirements: [FocusBlockType: Double],
        cachedEnergyScores: [Int: Double]  // ✅ ADD: Pass cached scores
    ) -> [ScheduleChromosome] {
        var population: [ScheduleChromosome] = []
        
        // Seed with heuristic schedules (10-20% of population)
        let seedCount = max(5, populationSize / 5)
        let heuristicSchedules = generateHeuristicSchedules(
            workHours: workHours,
            workStartHour: workStartHour,
            focusDuration: focusDuration,
            highEnergyActivities: highEnergyActivities,
            dopamineProfile: dopamineProfile,
            userPreferences: userPreferences,
            count: seedCount,
            energyRequirements: energyRequirements,
            cachedEnergyScores: cachedEnergyScores  // ✅ ADD: Pass cached scores
        )
        
        for schedule in heuristicSchedules {
            population.append(encodeSchedule(schedule))
        }
        
        // Fill rest with random schedules
        while population.count < populationSize {
            let random = generateRandomSchedule(
                workHours: workHours,
                focusDuration: focusDuration,
                highEnergyActivities: highEnergyActivities,
                userPreferences: userPreferences,
                energyRequirements: energyRequirements,
                cachedEnergyScores: cachedEnergyScores  // ✅ ADD: Pass cached scores
            )
            population.append(random)
        }
        
        AppLogger.info("🧬 [GA_OPTIMIZER] Initialized population: \(seedCount) heuristic + \(populationSize - seedCount) random", category: .energy)
        
        return population
    }
    
    private func generateHeuristicSchedules(
        workHours: Set<Int>,
        workStartHour: Int,
        focusDuration: TimeInterval,
        highEnergyActivities: Set<String>,
        dopamineProfile: DopamineSensitivityProfile,
        userPreferences: UserPreferencesManager,
        count: Int,
        energyRequirements: [FocusBlockType: Double],
        cachedEnergyScores: [Int: Double]  // ✅ ADD: Pass cached scores
    ) -> [OptimizedWorkSchedule] {
        // Generate variations of heuristic strategies
        // For now, generate random variations as seeds (can be improved to use actual heuristic schedules)
        var schedules: [OptimizedWorkSchedule] = []
        
        for _ in 0..<count {
            // Generate a simple random schedule as seed
            let randomSchedule = generateRandomSchedule(
                workHours: workHours,
                focusDuration: focusDuration,
                highEnergyActivities: highEnergyActivities,
                userPreferences: userPreferences,
                energyRequirements: energyRequirements,
                cachedEnergyScores: cachedEnergyScores  // ✅ ADD: Pass cached scores
            )
            schedules.append(chromosomeToSchedule(randomSchedule))
        }
        
        return schedules
    }
    
    // ✅ OPTIMIZE: Helper function to find best matching hour using cached scores (much faster)
    private func findBestMatchingHour(
        workHours: [Int],
        requirement: Double,
        cachedScores: [Int: Double],
        excludeHours: Set<Int> = []
    ) -> Int? {
        // Only check hours that aren't excluded
        let candidateHours = workHours.filter { !excludeHours.contains($0) }
        
        // Score each hour by energy match
        let scoredHours = candidateHours.compactMap { hour -> (hour: Int, score: Double)? in
            guard let energyAtHour = cachedScores[hour] else { return nil }
            let difference = abs(energyAtHour - requirement)
            let match = 1.0 - (difference / 5.0)
            return (hour: hour, score: match)
        }
        
        // Sort by match score and take top 3
        let topMatches = scoredHours.sorted { $0.score > $1.score }.prefix(3)
        
        // Randomly select from top 3 (adds diversity)
        return topMatches.randomElement()?.hour
    }
    
    private func generateRandomSchedule(
        workHours: Set<Int>,
        focusDuration: TimeInterval,
        highEnergyActivities: Set<String>,
        userPreferences: UserPreferencesManager,
        energyRequirements: [FocusBlockType: Double],
        cachedEnergyScores: [Int: Double]  // ✅ ADD: Use cached scores instead of calculating each time
    ) -> ScheduleChromosome {
        var genes: [ScheduleChromosome.ActivityGene] = []
        let workHourArray = Array(workHours).sorted()
        
        guard !workHourArray.isEmpty else { return ScheduleChromosome(genes: []) }
        
        // ✅ UPDATE: Calculate target coverage (80-95% of work hours for full workday)
        let workHoursDuration = Double(workHourArray.count) * 60 * 60  // Total seconds
        let targetCoverage = Double.random(in: 0.80...0.95)  // 80-95% coverage
        let targetDuration = workHoursDuration * targetCoverage
        
        var exerciseCount = 0
        var focusCount = 0
        var recoveryCount = 0
        var highEnergyFocusCount = 0
        var scheduledDuration: TimeInterval = 0
        var scheduledHours = Set<Int>()  // Track scheduled hours to avoid overlaps
        
        // ✅ STEP 1: Ensure 2-3 high-energy focus blocks (if user has high-energy activities)
        if !highEnergyActivities.isEmpty {
            let highEnergyTypes = FocusBlockType.userSelectableTypes.filter { 
                highEnergyActivities.contains($0.rawValue) 
            }
            
            // Target 2-3 high-energy blocks
            let targetHighEnergyCount = Int.random(in: minHighEnergyFocusBlocks...maxHighEnergyFocusBlocks)
            
            for _ in 0..<targetHighEnergyCount {
                guard let highEnergyType = highEnergyTypes.randomElement() else { break }
                let duration = getActivityDuration(for: .focusBlock(highEnergyType), userPreferences: userPreferences)
                
                // Check if we can fit it
                if scheduledDuration + duration <= targetDuration {
                    let requirement = energyRequirements[highEnergyType] ?? 4.0
                    
                    // ✅ OPTIMIZE: Use cached scores instead of calculating each time
                    let targetHour = findBestMatchingHour(
                        workHours: workHourArray,
                        requirement: requirement,
                        cachedScores: cachedEnergyScores,
                        excludeHours: scheduledHours
                    ) ?? workHourArray.filter { $0 >= 9 && $0 <= 14 }.randomElement() ?? workHourArray.randomElement() ?? 9
                    let targetMinute = [0, 15, 30, 45].randomElement() ?? 0
                    
                    let highEnergyGene = ScheduleChromosome.ActivityGene(
                        activityType: .focusBlock(highEnergyType),
                        startHour: targetHour,
                        startMinute: targetMinute,
                        duration: duration
                    )
                    
                    // Check for overlap before adding
                    if !hasOverlap(newGene: highEnergyGene, existingGenes: genes) {
                        genes.append(highEnergyGene)
                        focusCount += 1
                        highEnergyFocusCount += 1
                        scheduledDuration += duration
                        scheduledHours.insert(targetHour)
                    }
                }
            }
        }
        
        // ✅ STEP 2: Ensure 1 exercise session (REQUIRED - add early to guarantee it fits)
        if exerciseCount < minExerciseSessions {
            let exerciseDuration = getActivityDuration(for: .exercise, userPreferences: userPreferences)
            
            // ✅ OPTIMIZE: Use cached scores
            let exerciseRequirement = 4.5
            var exerciseHour = findBestMatchingHour(
                workHours: workHourArray,
                requirement: exerciseRequirement,
                cachedScores: cachedEnergyScores,
                excludeHours: scheduledHours
            ) ?? workHourArray.randomElement() ?? workHourArray[0]
            var exerciseMinute = [0, 15, 30, 45].randomElement() ?? 0
            
            // Try to add exercise, if overlap, try different times
            var added = false
            var attempts = 0
            
            while !added && attempts < 20 {  // Try up to 20 different time slots
                let exerciseGene = ScheduleChromosome.ActivityGene(
                    activityType: .exercise,
                    startHour: exerciseHour,
                    startMinute: exerciseMinute,
                    duration: exerciseDuration
                )
                
                if !hasOverlap(newGene: exerciseGene, existingGenes: genes) {
                    genes.append(exerciseGene)
                    exerciseCount += 1
                    scheduledDuration += exerciseDuration
                    scheduledHours.insert(exerciseHour)
                    added = true
                } else {
                    // Try next available time slot
                    attempts += 1
                    if let nextHour = workHourArray.first(where: { $0 > exerciseHour || ($0 == exerciseHour && exerciseMinute < 45) }) {
                        exerciseHour = nextHour
                        exerciseMinute = [0, 15, 30, 45].randomElement() ?? 0
                    } else {
                        // Wrap around to beginning
                        exerciseHour = workHourArray[0]
                        exerciseMinute = [0, 15, 30, 45].randomElement() ?? 0
                    }
                }
            }
            
            // If still couldn't add after 20 attempts, force add
            if !added {
                AppLogger.warning("🧬 [GA_OPTIMIZER] Could not find non-overlapping slot for exercise, forcing addition", category: .energy)
                // Force add at the first available hour
                let forcedHour = workHourArray.first ?? 9
                let forcedMinute = 0
                let forcedGene = ScheduleChromosome.ActivityGene(
                    activityType: .exercise,
                    startHour: forcedHour,
                    startMinute: forcedMinute,
                    duration: exerciseDuration
                )
                genes.append(forcedGene)
                exerciseCount += 1
                scheduledDuration += exerciseDuration
                scheduledHours.insert(forcedHour)
            }
        }
        
        // ✅ STEP 3: Add minimum focus blocks (ensure we have at least minFocusBlocks total)
        while focusCount < minFocusBlocks && scheduledDuration + 60 * 60 <= targetDuration {
            let focusTypes = FocusBlockType.userSelectableTypes
            if let focusType = focusTypes.randomElement() {
                let duration = getActivityDuration(for: .focusBlock(focusType), userPreferences: userPreferences)
                
                if scheduledDuration + duration <= targetDuration {
                    // ✅ OPTIMIZE: Use cached scores
                    let requirement = energyRequirements[focusType] ?? 3.0
                    let focusHour = findBestMatchingHour(
                        workHours: workHourArray,
                        requirement: requirement,
                        cachedScores: cachedEnergyScores,
                        excludeHours: scheduledHours
                    ) ?? workHourArray.randomElement() ?? workHourArray[0]
                    let focusMinute = [0, 15, 30, 45].randomElement() ?? 0
                    
                    let focusGene = ScheduleChromosome.ActivityGene(
                        activityType: .focusBlock(focusType),
                        startHour: focusHour,
                        startMinute: focusMinute,
                        duration: duration
                    )
                    
                    if !hasOverlap(newGene: focusGene, existingGenes: genes) {
                        genes.append(focusGene)
                        focusCount += 1
                        scheduledDuration += duration
                        scheduledHours.insert(focusHour)
                    }
                } else {
                    break
                }
            } else {
                break
            }
        }
        
        // ✅ STEP 4: Ensure at least 1 recovery session (REQUIRED - similar to exercise)
        if recoveryCount < minRecoverySessions {
            let recoveryDuration = getActivityDuration(for: .recovery(.music), userPreferences: userPreferences)
            
            // ✅ OPTIMIZE: Use cached scores
            let recoveryRequirement = 2.5
            var recoveryHour = findBestMatchingHour(
                workHours: workHourArray,
                requirement: recoveryRequirement,
                cachedScores: cachedEnergyScores,
                excludeHours: scheduledHours
            ) ?? workHourArray.randomElement() ?? workHourArray[0]
            var recoveryMinute = [0, 15, 30, 45].randomElement() ?? 0
            
            // Try to add recovery, if overlap, try different times
            var added = false
            var attempts = 0
            
            while !added && attempts < 20 {  // Try up to 20 different time slots
                let recoveryGene = ScheduleChromosome.ActivityGene(
                    activityType: .recovery(.music),
                    startHour: recoveryHour,
                    startMinute: recoveryMinute,
                    duration: recoveryDuration
                )
                
                if !hasOverlap(newGene: recoveryGene, existingGenes: genes) {
                    genes.append(recoveryGene)
                    recoveryCount += 1
                    scheduledDuration += recoveryDuration
                    scheduledHours.insert(recoveryHour)
                    added = true
                } else {
                    // Try next available time slot
                    attempts += 1
                    if let nextHour = workHourArray.first(where: { $0 > recoveryHour || ($0 == recoveryHour && recoveryMinute < 45) }) {
                        recoveryHour = nextHour
                        recoveryMinute = [0, 15, 30, 45].randomElement() ?? 0
                    } else {
                        // Wrap around to beginning
                        recoveryHour = workHourArray[0]
                        recoveryMinute = [0, 15, 30, 45].randomElement() ?? 0
                    }
                }
            }
            
            // If still couldn't add after 20 attempts, force add
            if !added {
                AppLogger.warning("🧬 [GA_OPTIMIZER] Could not find non-overlapping slot for recovery, forcing addition", category: .energy)
                // Force add at the first available hour
                let forcedHour = workHourArray.first ?? 9
                let forcedMinute = 0
                let forcedGene = ScheduleChromosome.ActivityGene(
                    activityType: .recovery(.music),
                    startHour: forcedHour,
                    startMinute: forcedMinute,
                    duration: recoveryDuration
                )
                genes.append(forcedGene)
                recoveryCount += 1
                scheduledDuration += recoveryDuration
                scheduledHours.insert(forcedHour)
            }
        }
        
        // ✅ STEP 4b: Add additional recovery session if space allows (1-2 total)
        let recoveryCountTarget = Int.random(in: 1...2)
        while recoveryCount < recoveryCountTarget && scheduledDuration + 30 * 60 <= targetDuration {
            let recoveryDuration = getActivityDuration(for: .recovery(.music), userPreferences: userPreferences)
            if scheduledDuration + recoveryDuration <= targetDuration {
                // ✅ OPTIMIZE: Use cached scores
                let recoveryRequirement = 2.5
                let recoveryHour = findBestMatchingHour(
                    workHours: workHourArray,
                    requirement: recoveryRequirement,
                    cachedScores: cachedEnergyScores,
                    excludeHours: scheduledHours
                ) ?? workHourArray.randomElement() ?? workHourArray[0]
                let recoveryMinute = [0, 15, 30, 45].randomElement() ?? 0
                
                let recoveryGene = ScheduleChromosome.ActivityGene(
                    activityType: .recovery(.music),
                    startHour: recoveryHour,
                    startMinute: recoveryMinute,
                    duration: recoveryDuration
                )
                
                if !hasOverlap(newGene: recoveryGene, existingGenes: genes) {
                    genes.append(recoveryGene)
                    recoveryCount += 1
                    scheduledDuration += recoveryDuration
                    scheduledHours.insert(recoveryHour)
                }
            } else {
                break
            }
        }
        
        // ✅ STEP 5: Fill remaining time with additional focus blocks until we reach >80% coverage
        // Keep adding activities until we reach target coverage
        while scheduledDuration < targetDuration {
            let remainingDuration = targetDuration - scheduledDuration
            let needsMoreFocus = focusCount < 5  // Allow up to 5 total focus blocks
            
            if needsMoreFocus && remainingDuration >= 45 * 60 {
                // Add more focus blocks
                let focusTypes = FocusBlockType.userSelectableTypes
                if let focusType = focusTypes.randomElement() {
                    let duration = getActivityDuration(for: .focusBlock(focusType), userPreferences: userPreferences)
                    if duration <= remainingDuration {
                        // ✅ OPTIMIZE: Use cached scores
                        let requirement = energyRequirements[focusType] ?? 3.0
                        let focusHour = findBestMatchingHour(
                            workHours: workHourArray,
                            requirement: requirement,
                            cachedScores: cachedEnergyScores,
                            excludeHours: scheduledHours
                        ) ?? workHourArray.randomElement() ?? workHourArray[0]
                        let focusMinute = [0, 15, 30, 45].randomElement() ?? 0
                        
                        let focusGene = ScheduleChromosome.ActivityGene(
                            activityType: .focusBlock(focusType),
                            startHour: focusHour,
                            startMinute: focusMinute,
                            duration: duration
                        )
                        
                        if !hasOverlap(newGene: focusGene, existingGenes: genes) {
                            genes.append(focusGene)
                            focusCount += 1
                            scheduledDuration += duration
                            scheduledHours.insert(focusHour)
                            continue
                        }
                    }
                }
            } else if recoveryCount < 2 && remainingDuration >= 20 * 60 {
                // Add recovery if we have space
                let recoveryDuration = getActivityDuration(for: .recovery(.music), userPreferences: userPreferences)
                if recoveryDuration <= remainingDuration {
                    // ✅ OPTIMIZE: Use cached scores
                    let recoveryRequirement = 2.5
                    let recoveryHour = findBestMatchingHour(
                        workHours: workHourArray,
                        requirement: recoveryRequirement,
                        cachedScores: cachedEnergyScores,
                        excludeHours: scheduledHours
                    ) ?? workHourArray.randomElement() ?? workHourArray[0]
                    let recoveryMinute = [0, 15, 30, 45].randomElement() ?? 0
                    
                    let recoveryGene = ScheduleChromosome.ActivityGene(
                        activityType: .recovery(.music),
                        startHour: recoveryHour,
                        startMinute: recoveryMinute,
                        duration: recoveryDuration
                    )
                    
                    if !hasOverlap(newGene: recoveryGene, existingGenes: genes) {
                        genes.append(recoveryGene)
                        recoveryCount += 1
                        scheduledDuration += recoveryDuration
                        continue
                    }
                }
            }
            
            // If we can't add more, break
            break
        }
        
        // ✅ STEP 6: Sort genes by start time and adjust to fill gaps (back-to-back scheduling)
        genes.sort { gene1, gene2 in
            if gene1.startHour != gene2.startHour {
                return gene1.startHour < gene2.startHour
            }
            return gene1.startMinute < gene2.startMinute
        }
        
        // Adjust times to fill work hours more densely (with 15-min gaps)
        var currentStartHour = workHourArray[0]
        var currentStartMinute = 0
        
        for i in 0..<genes.count {
            // Set start time to current position
            genes[i] = ScheduleChromosome.ActivityGene(
                activityType: genes[i].activityType,
                startHour: currentStartHour,
                startMinute: currentStartMinute,
                duration: genes[i].duration
            )
            
            // Calculate next start time (activity duration + 15 min gap)
            let activityEndMinutes = currentStartMinute + Int(genes[i].duration / 60)
            let nextStartMinutes = activityEndMinutes + 15  // 15 min gap
            currentStartHour = currentStartHour + (nextStartMinutes / 60)
            currentStartMinute = nextStartMinutes % 60
            
            // Ensure we stay within work hours
            if !workHours.contains(currentStartHour) {
                // Find next work hour
                if let nextWorkHour = workHourArray.first(where: { $0 > currentStartHour }) {
                    currentStartHour = nextWorkHour
                    currentStartMinute = 0
                } else {
                    break  // No more work hours
                }
            }
        }
        
        return ScheduleChromosome(genes: genes)
    }
    
    // MARK: - Fitness Evaluation
    
    // ✅ OPTIMIZE: Pre-calculate energy scores for all work hours (calculate once, reuse)
    private func precalculateEnergyScores(workHours: Set<Int>) -> [Int: Double] {
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        var scores: [Int: Double] = [:]
        for hour in workHours {
            if let hourTime = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) {
                scores[hour] = energyScoringEngine.getUserEnergyScore(at: hourTime)
            }
        }
        return scores
    }
    
    private func evaluatePopulation(
        population: [ScheduleChromosome],
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        dopamineProfile: DopamineSensitivityProfile,
        userHabits: OnboardingHealthData,
        highEnergyActivities: Set<String>,
        generation: Int,  // ✅ ADD: Track generation for conditional energy matching
        cachedEnergyScores: [Int: Double],  // ✅ ADD: Use cached scores
        onboardingReport: OnboardingHealthReport?  // ✅ ADD: Pass report for sleep/light data
    ) -> [Double] {
        return population.map { chromosome in
            let penalty = calculatePenalty(
                chromosome: chromosome,
                workHours: workHours,
                highEnergyActivities: highEnergyActivities
            )
            
            // Convert to schedule and simulate
            let schedule = chromosomeToSchedule(chromosome)
            let workEnergy = WorkEnergyOptimizer.shared.simulateWorkEnergy(
                schedule: schedule,
                baselineProfile: baselineProfile,
                workHours: workHours,
                energyRequirements: energyRequirements,
                dopamineProfile: dopamineProfile,
                userHabits: userHabits,
                onboardingReport: onboardingReport  // ✅ ADD: Pass report
            )
            
            // ✅ OPTIMIZE: Only calculate energy matching for top candidates or every other generation
            // This reduces calculations by ~50%
            let energyMatchBonus: Double
            if generation % 2 == 0 || workEnergy > 3.0 {  // Every other generation OR high work energy
                let energyMatchScore = calculateEnergyMatchingScore(
                    chromosome: chromosome,
                    cachedEnergyScores: cachedEnergyScores,  // ✅ Use cached scores
                    energyRequirements: energyRequirements
                )
                energyMatchBonus = energyMatchScore / 5.0
            } else {
                energyMatchBonus = 0.0  // Skip calculation for low-fitness candidates
            }
            
            // Combine work energy + energy matching bonus - penalties
            return workEnergy + energyMatchBonus - penalty
        }
    }
    
    private func calculatePenalty(
        chromosome: ScheduleChromosome,
        workHours: Set<Int>,
        highEnergyActivities: Set<String>  // ✅ ADD: Pass highEnergyActivities
    ) -> Double {
        var penalty: Double = 0.0
        
        // Check overlaps
        for i in 0..<chromosome.genes.count {
            for j in (i+1)..<chromosome.genes.count {
                if hasOverlap(
                    gene1: chromosome.genes[i],
                    gene2: chromosome.genes[j]
                ) {
                    penalty += 100.0  // Very heavy penalty for overlaps - this should prevent overlapping activities
                }
            }
        }
        
        // Check work hours
        for gene in chromosome.genes {
            if !workHours.contains(gene.startHour) {
                penalty += 5.0  // Penalty for outside work hours
            }
        }
        
        // ✅ ADD: Count activity types
        let exerciseGenes = chromosome.genes.filter {
            if case .exercise = $0.activityType { return true }
            return false
        }
        let focusGenes = chromosome.genes.filter {
            if case .focusBlock = $0.activityType { return true }
            return false
        }
        let recoveryGenes = chromosome.genes.filter {
            if case .recovery = $0.activityType { return true }
            return false
        }
        
        // ✅ ADD: Check for high-energy focus blocks
        let highEnergyFocusGenes = focusGenes.filter { gene in
            if case .focusBlock(let focusType) = gene.activityType {
                return highEnergyActivities.contains(focusType.rawValue)
            }
            return false
        }
        
        // ✅ ADD: Heavy penalty for missing exercise sessions
        if exerciseGenes.count < minExerciseSessions {
            let deficit = minExerciseSessions - exerciseGenes.count
            penalty += Double(deficit) * 20.0  // Heavy penalty: 20 points per missing exercise
            AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: \(exerciseGenes.count) exercise sessions (min: \(minExerciseSessions)) → +\(String(format: "%.1f", Double(deficit) * 20.0)) penalty", category: .energy)
        }
        
        // ✅ ADD: Heavy penalty for missing recovery sessions
        if recoveryGenes.count < minRecoverySessions {
            let deficit = minRecoverySessions - recoveryGenes.count
            penalty += Double(deficit) * 15.0  // Heavy penalty: 15 points per missing recovery
            AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: \(recoveryGenes.count) recovery sessions (min: \(minRecoverySessions)) → +\(String(format: "%.1f", Double(deficit) * 15.0)) penalty", category: .energy)
        }
        
        // ✅ ADD: Heavy penalty for too many exercise sessions (white-collar constraint)
        if exerciseGenes.count > maxExerciseSessions {
            let excess = exerciseGenes.count - maxExerciseSessions
            penalty += Double(excess) * 50.0  // ✅ INCREASED: Heavy penalty: 50 points per excess exercise
            AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: \(exerciseGenes.count) exercise sessions (max: \(maxExerciseSessions)) → +\(String(format: "%.1f", Double(excess) * 50.0)) penalty", category: .energy)
        }
        
        // ✅ ADD: Penalty for too much total exercise duration
        let totalExerciseDuration = exerciseGenes.reduce(0.0) { $0 + $1.duration }
        if totalExerciseDuration > maxExerciseDurationPerDay {
            let excessMinutes = (totalExerciseDuration - maxExerciseDurationPerDay) / 60.0
            penalty += excessMinutes * 2.0  // ✅ INCREASED: 2.0 penalty per excess minute
            AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: \(Int(totalExerciseDuration/60))min total exercise (max: \(Int(maxExerciseDurationPerDay/60))min) → +\(String(format: "%.1f", excessMinutes * 2.0)) penalty", category: .energy)
        }
        
        // ✅ ADD: Penalty for too few focus blocks (white-collar workers need focus time)
        if focusGenes.count < minFocusBlocks {
            let deficit = minFocusBlocks - focusGenes.count
            penalty += Double(deficit) * 10.0  // ✅ INCREASED: 10 points per missing focus block
            AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: \(focusGenes.count) focus blocks (min: \(minFocusBlocks)) → +\(String(format: "%.1f", Double(deficit) * 10.0)) penalty", category: .energy)
        }
        
        // ✅ UPDATE: Heavy penalty if not enough high-energy focus blocks (2-3 required)
        if !highEnergyActivities.isEmpty {
            if highEnergyFocusGenes.count < minHighEnergyFocusBlocks {
                let deficit = minHighEnergyFocusBlocks - highEnergyFocusGenes.count
                penalty += Double(deficit) * 15.0  // Heavy penalty: 15 points per missing high-energy block
                AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: \(highEnergyFocusGenes.count) high-energy focus blocks (min: \(minHighEnergyFocusBlocks)) → +\(String(format: "%.1f", Double(deficit) * 15.0)) penalty", category: .energy)
            } else if highEnergyFocusGenes.count > maxHighEnergyFocusBlocks {
                let excess = highEnergyFocusGenes.count - maxHighEnergyFocusBlocks
                penalty += Double(excess) * 10.0  // Penalty for too many (prefer 2-3, not more)
                AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: \(highEnergyFocusGenes.count) high-energy focus blocks (max: \(maxHighEnergyFocusBlocks)) → +\(String(format: "%.1f", Double(excess) * 10.0)) penalty", category: .energy)
            }
        }
        
        // ✅ UPDATE: Penalty for sparse schedules - now requires >80% coverage
        let workHoursArray = Array(workHours).sorted()
        let workHoursDuration = Double(workHoursArray.count) * 60 * 60  // Total work hours in seconds
        let scheduledDuration = chromosome.genes.reduce(0.0) { $0 + $1.duration }
        let coverageRatio = scheduledDuration / workHoursDuration
        
        // Penalize if less than 80% of work hours are filled with activities
        if coverageRatio < 0.8 {
            let deficit = 0.8 - coverageRatio
            penalty += deficit * 50.0  // Heavy penalty for sparse schedules (50 points per 1% deficit)
            AppLogger.debug("🧬 [GA_OPTIMIZER] Penalty: Schedule coverage = \(String(format: "%.1f", coverageRatio * 100))% (min: 80%) → +\(String(format: "%.1f", deficit * 50.0)) penalty", category: .energy)
        }
        
        // ✅ FIX: Add diversity penalty - penalize schedules with only one activity type
        let activityTypes = Set(chromosome.genes.map { $0.activityType })
        if activityTypes.count == 1 && chromosome.genes.count > 1 {
            penalty += 2.0
        }
        
        // ✅ FIX: Heavy penalty for exercise-only schedules
        if exerciseGenes.count == chromosome.genes.count && chromosome.genes.count > 2 {
            penalty += 5.0
        }
        
        return penalty
    }
    
    // ✅ OPTIMIZE: Calculate energy matching score using cached scores (much faster)
    private func calculateEnergyMatchingScore(
        chromosome: ScheduleChromosome,
        cachedEnergyScores: [Int: Double],  // ✅ Use cached scores instead of calculating each time
        energyRequirements: [FocusBlockType: Double]
    ) -> Double {
        var totalMatchScore: Double = 0.0
        var activityCount = 0
        
        for gene in chromosome.genes {
            // Use cached score for the hour (approximate, but much faster)
            guard let energyScore = cachedEnergyScores[gene.startHour] else { continue }
            
            // Calculate match score based on activity type
            let matchScore: Double
            switch gene.activityType {
            case .exercise:
                // Exercise requires moderate-high energy (around 4.0-5.0)
                let requirement = 4.5  // Moderate-high energy for exercise
                let difference = abs(energyScore - requirement)
                let maxDifference = 5.0
                matchScore = max(0.0, 1.0 - (difference / maxDifference)) * 100.0
                
            case .focusBlock(let focusType):
                // Use energy requirement from onboarding settings
                let requirement = energyRequirements[focusType] ?? 3.0
                let difference = abs(energyScore - requirement)
                let maxDifference = 5.0
                matchScore = max(0.0, 1.0 - (difference / maxDifference)) * 100.0
                
            case .recovery(let recoveryType):
                // Recovery can be done at lower energy (around 2.0-3.0)
                let requirement = 2.5  // Low-moderate energy for recovery
                let difference = abs(energyScore - requirement)
                let maxDifference = 5.0
                matchScore = max(0.0, 1.0 - (difference / maxDifference)) * 100.0
            }
            
            totalMatchScore += matchScore
            activityCount += 1
        }
        
        // Return average match score (0-100 scale)
        return activityCount > 0 ? totalMatchScore / Double(activityCount) : 0.0
    }
    
    // MARK: - Genetic Operators
    
    private func tournamentSelection(
        population: [ScheduleChromosome],
        fitness: [Double]
    ) -> ScheduleChromosome {
        var tournament: [(chromosome: ScheduleChromosome, fitness: Double)] = []
        
        for _ in 0..<tournamentSize {
            let index = Int.random(in: 0..<population.count)
            tournament.append((population[index], fitness[index]))
        }
        
        return tournament.max(by: { $0.fitness < $1.fitness })!.chromosome
    }
    
    private func crossover(
        parent1: ScheduleChromosome,
        parent2: ScheduleChromosome,
        workHours: Set<Int>
    ) -> ScheduleChromosome {
        // Uniform crossover: take genes from both parents
        var childGenes: [ScheduleChromosome.ActivityGene] = []
        
        // Take some from parent1
        for gene in parent1.genes {
            if Double.random(in: 0...1) < 0.5 {
                if !hasOverlap(newGene: gene, existingGenes: childGenes) {
                    childGenes.append(gene)
                }
            }
        }
        
        // Take some from parent2
        for gene in parent2.genes {
            if Double.random(in: 0...1) < 0.5 {
                if !hasOverlap(newGene: gene, existingGenes: childGenes) {
                    childGenes.append(gene)
                }
            }
        }
        
        return ScheduleChromosome(genes: childGenes)
    }
    
    private func mutate(
        chromosome: ScheduleChromosome,
        workHours: Set<Int>,
        focusDuration: TimeInterval,
        highEnergyActivities: Set<String>,
        userPreferences: UserPreferencesManager,
        energyRequirements: [FocusBlockType: Double],
        cachedEnergyScores: [Int: Double]  // ✅ ADD: Pass cached scores
    ) -> ScheduleChromosome {
        var mutated = chromosome
        let mutationType = Int.random(in: 0...3)
        
        switch mutationType {
        case 0:  // Change time
            if let index = mutated.genes.indices.randomElement() {
                let workHourArray = Array(workHours).sorted()
                let gene = mutated.genes[index]
                
                // ✅ OPTIMIZE: For focus blocks, prefer times with better energy matching using cached scores
                var candidateHours: [Int] = workHourArray
                
                if case .focusBlock(let focusType) = gene.activityType {
                    let requirement = energyRequirements[focusType] ?? 3.0
                    // Use cached scores instead of calculating
                    let bestHour = findBestMatchingHour(
                        workHours: workHourArray,
                        requirement: requirement,
                        cachedScores: cachedEnergyScores
                    )
                    if let best = bestHour {
                        candidateHours = [best]
                    }
                }
                
                if let newHour = candidateHours.randomElement() {
                    let newMinute = [0, 15, 30, 45].randomElement()!
                    mutated.genes[index] = ScheduleChromosome.ActivityGene(
                        activityType: mutated.genes[index].activityType,
                        startHour: newHour,
                        startMinute: newMinute,
                        duration: mutated.genes[index].duration
                    )
                }
            }
        case 1:  // Add activity
            if mutated.genes.count < maxActivities {
                let newGene = generateRandomGene(
                    workHours: workHours,
                    focusDuration: focusDuration,
                    highEnergyActivities: highEnergyActivities,
                    userPreferences: userPreferences,
                    existingGenes: mutated.genes  // ✅ ADD: Pass existing genes to respect limits
                )
                if !hasOverlap(newGene: newGene, existingGenes: mutated.genes) {
                    mutated.genes.append(newGene)
                }
            }
        case 2:  // Remove activity
            if mutated.genes.count > 1 {
                mutated.genes.remove(at: Int.random(in: 0..<mutated.genes.count))
            }
        case 3:  // Change type
            if let index = mutated.genes.indices.randomElement() {
                // ✅ FIX: Check existing exercise count before allowing change to exercise
                let existingExerciseCount = mutated.genes.filter {
                    if case .exercise = $0.activityType { return true }
                    return false
                }.count
                let canAddExercise = existingExerciseCount < maxExerciseSessions
                
                // ✅ FIX: Weighted probability, but respect exercise limit
                let newType: WorkActivityType
                let random = Double.random(in: 0...1)
                
                if random < 0.5 && !highEnergyActivities.isEmpty {
                    // 50% chance: Focus block
                    newType = .focusBlock(FocusBlockType.userSelectableTypes.randomElement()!)
                } else if random < 0.7 && canAddExercise {
                    // 20% chance: Exercise (only if under limit)
                    newType = .exercise
                } else {
                    // 30% chance: Recovery
                    newType = .recovery(.music)
                }
                
                // ✅ FIX: Update duration when changing type
                let newDuration = getActivityDuration(for: newType, userPreferences: userPreferences)
                
                mutated.genes[index] = ScheduleChromosome.ActivityGene(
                    activityType: newType,
                    startHour: mutated.genes[index].startHour,
                    startMinute: mutated.genes[index].startMinute,
                    duration: newDuration  // ✅ Use activity-specific duration
                )
            }
        default:
            break
        }
        
        return mutated
    }
    
    // MARK: - Helper Functions
    
    /// Get activity-specific duration from user preferences
    private func getActivityDuration(
        for activityType: WorkActivityType,
        userPreferences: UserPreferencesManager
    ) -> TimeInterval {
        switch activityType {
        case .exercise:
            // Get exercise duration from user preferences
            if let exerciseBaseline = userPreferences.getActivityFatigueBaseline(FocusBlockType.exercise.rawValue) {
                switch exerciseBaseline.maxBlocksBeforeFatigue {
                case "1-2": return 30 * 60  // 20-45 min
                case "3-4": return 60 * 60  // 45-90 min
                case "5+": return 90 * 60   // 90+ min
                default: return 30 * 60
                }
            }
            return FocusBlockConstants.DefaultDuration.exercise
            
        case .focusBlock(let focusType):
            // Get focus block duration from user preferences
            if let baseline = userPreferences.getActivityFatigueBaseline(focusType.rawValue) {
                switch baseline.maxBlocksBeforeFatigue {
                case "1-2":
                    // Short bursts: 30-60 min for deep work/learning, 45-90 for others
                    if focusType == .deepWork || focusType == .learning {
                        return 45 * 60
                    } else {
                        return 60 * 60
                    }
                case "3-4":
                    // Moderate: 1-2 hours
                    return 90 * 60
                case "5+":
                    // Extended: 2+ hours
                    return 120 * 60
                default: return 60 * 60
                }
            }
            return FocusBlockConstants.defaultDuration(for: focusType)
            
        case .recovery:
            // Get recovery duration from user preferences
            if let recoveryBaseline = userPreferences.getActivityFatigueBaseline(FocusBlockType.recovery.rawValue) {
                switch recoveryBaseline.maxBlocksBeforeFatigue {
                case "1-2": return 20 * 60  // 10-30 min
                case "3-4": return 45 * 60  // 30-60 min
                case "5+": return 60 * 60   // 60+ min
                default: return 30 * 60
                }
            }
            return FocusBlockConstants.DefaultDuration.recovery
        }
    }
    
    private func hasOverlap(
        newGene: ScheduleChromosome.ActivityGene,
        existingGenes: [ScheduleChromosome.ActivityGene]
    ) -> Bool {
        for existing in existingGenes {
            if hasOverlap(gene1: newGene, gene2: existing) {
                return true
            }
        }
        return false
    }
    
    private func hasOverlap(
        gene1: ScheduleChromosome.ActivityGene,
        gene2: ScheduleChromosome.ActivityGene
    ) -> Bool {
        return gene1.startTime < gene2.endTime && gene2.startTime < gene1.endTime
    }
    
    private func generateRandomGene(
        workHours: Set<Int>,
        focusDuration: TimeInterval,
        highEnergyActivities: Set<String>,
        userPreferences: UserPreferencesManager,
        existingGenes: [ScheduleChromosome.ActivityGene] = []  // ✅ ADD: Check existing genes
    ) -> ScheduleChromosome.ActivityGene {
        let workHourArray = Array(workHours).sorted()
        var randomHour = workHourArray.randomElement() ?? 9
        var minutes = [0, 15, 30, 45].randomElement() ?? 0
        
        // ✅ FIX: Check existing exercise count
        let existingExerciseCount = existingGenes.filter {
            if case .exercise = $0.activityType { return true }
            return false
        }.count
        
        // ✅ FIX: Weighted probability, but respect exercise limit
        let activityType: WorkActivityType
        let random = Double.random(in: 0...1)
        let canAddExercise = existingExerciseCount < maxExerciseSessions
        
        if random < 0.5 && !highEnergyActivities.isEmpty {
            // 50% chance: Focus block
            activityType = .focusBlock(FocusBlockType.userSelectableTypes.randomElement()!)
        } else if random < 0.7 && canAddExercise {
            // 20% chance: Exercise (only if under limit)
            activityType = .exercise
        } else {
            // 30% chance: Recovery
            activityType = .recovery(.music)
        }
        
        // ✅ FIX: Use activity-specific duration
        let duration = getActivityDuration(for: activityType, userPreferences: userPreferences)

        // ✅ FIX: Try multiple times to find non-overlapping time slot
        var attempts = 0
        let maxAttempts = 50

        while attempts < maxAttempts {
            let candidateGene = ScheduleChromosome.ActivityGene(
                activityType: activityType,
                startHour: randomHour,
                startMinute: minutes,
                duration: duration
            )

            // Check if this gene overlaps with any existing genes
            let hasOverlapWithExisting = existingGenes.contains { existingGene in
                hasOverlap(gene1: candidateGene, gene2: existingGene)
            }

            if !hasOverlapWithExisting {
                return candidateGene
            }

            // Try a different time slot
            let newRandomHour = workHourArray.randomElement() ?? 9
            let newMinutes = [0, 15, 30, 45].randomElement() ?? 0
            randomHour = newRandomHour
            minutes = newMinutes
            attempts += 1
        }

        // If we can't find a non-overlapping slot, return a gene anyway (penalty will handle it)
        return ScheduleChromosome.ActivityGene(
            activityType: activityType,
            startHour: randomHour,
            startMinute: minutes,
            duration: duration
        )
    }
    
    private func encodeSchedule(_ schedule: OptimizedWorkSchedule) -> ScheduleChromosome {
        let genes = schedule.activities.map { activity in
            let calendar = Calendar.current
            let hour = calendar.component(.hour, from: activity.startTime)
            let minute = calendar.component(.minute, from: activity.startTime)
            
            return ScheduleChromosome.ActivityGene(
                activityType: activity.type,
                startHour: hour,
                startMinute: minute,
                duration: activity.duration
            )
        }
        
        return ScheduleChromosome(genes: genes)
    }
    
    private func chromosomeToSchedule(_ chromosome: ScheduleChromosome) -> OptimizedWorkSchedule {
        let activities = chromosome.genes.map { gene in
            ScheduledActivity(
                type: gene.activityType,
                startTime: gene.startTime,
                endTime: gene.endTime,
                duration: gene.duration,
                intensity: gene.activityType == .exercise ? .moderate : nil
            )
        }
        
        // ✅ DEBUG: Log activity types before conversion
        let exerciseCount = activities.filter { 
            if case .exercise = $0.type { return true }
            return false 
        }.count
        let recoveryCount = activities.filter { 
            if case .recovery = $0.type { return true }
            return false 
        }.count
        let focusCount = activities.filter { 
            if case .focusBlock = $0.type { return true }
            return false 
        }.count
        
        AppLogger.info("🧬 [GA_OPTIMIZER] Chromosome to schedule: \(exerciseCount) exercise, \(recoveryCount) recovery, \(focusCount) focus", category: .energy)
        
        return OptimizedWorkSchedule(
            activities: activities,
            workEnergy: 0,
            strategy: "Genetic Algorithm"
        )
    }
    
    private func convertToSchedule(
        chromosome: ScheduleChromosome,
        baselineProfile: [Int: Double],
        workHours: Set<Int>,
        energyRequirements: [FocusBlockType: Double],
        dopamineProfile: DopamineSensitivityProfile,
        userHabits: OnboardingHealthData,
        onboardingReport: OnboardingHealthReport?  // ✅ ADD: Pass report for sleep/light data
    ) -> OptimizedWorkSchedule {
        let schedule = chromosomeToSchedule(chromosome)
        
        // ✅ DEBUG: Log activity types in final schedule
        let exerciseCount = schedule.activities.filter { 
            if case .exercise = $0.type { return true }
            return false 
        }.count
        let recoveryCount = schedule.activities.filter { 
            if case .recovery = $0.type { return true }
            return false 
        }.count
        let focusCount = schedule.activities.filter { 
            if case .focusBlock = $0.type { return true }
            return false 
        }.count
        
        AppLogger.info("🧬 [GA_OPTIMIZER] Final schedule breakdown: \(exerciseCount) exercise, \(recoveryCount) recovery, \(focusCount) focus blocks", category: .energy)
        
        if exerciseCount == 0 {
            AppLogger.warning("🧬 [GA_OPTIMIZER] ⚠️ WARNING: No exercise sessions in final schedule!", category: .energy)
        }
        if recoveryCount == 0 {
            AppLogger.warning("🧬 [GA_OPTIMIZER] ⚠️ WARNING: No recovery sessions in final schedule!", category: .energy)
        }
        
        // Re-evaluate to get accurate work energy
        let workEnergy = WorkEnergyOptimizer.shared.simulateWorkEnergy(
            schedule: schedule,
            baselineProfile: baselineProfile,
            workHours: workHours,
            energyRequirements: energyRequirements,
            dopamineProfile: dopamineProfile,
            userHabits: userHabits,
            onboardingReport: onboardingReport  // ✅ ADD: Pass report
        )
        
        return OptimizedWorkSchedule(
            activities: schedule.activities,
            workEnergy: workEnergy,
            strategy: "Genetic Algorithm"
        )
    }
}

