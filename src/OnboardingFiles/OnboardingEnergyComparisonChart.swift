import SwiftUI
import Foundation

/// 24-hour energy profile comparison chart for onboarding
/// Shows baseline (user's current) vs optimal (with health actions) energy profiles
/// Uses waveform style matching EnergyEvolutionChart
struct OnboardingEnergyComparisonChart: View {
    let baselineScores: [Double] // 24-hour baseline scores (raw 0-6)
    let optimalScores: [Double] // 24-hour optimal scores (raw 0-6)
    let wakeHour: Int
    let onboardingData: OnboardingHealthData? // User's actual health habits for comparison
    let report: OnboardingHealthReport? // Health report for scenario analysis
    let baselineUsesHealthKitData: Bool // Whether baseline was generated with HealthKit data (true) or questionnaire (false)
    
    // Convert raw scores to percentages using box approach mapping for extended ranges
    private var baselinePercentages: [Int] {
        baselineScores.map { scoreToPercentage($0) }
    }

    private var optimalPercentages: [Int] {
        optimalScores.map { scoreToPercentage($0) }
    }

    // Map extended raw score ranges to chart percentages (matching EnergyEvolutionChart)
    private func scoreToPercentage(_ score: Double) -> Int {
        if score <= 0.0 {
            return 5  // Severe debt: bottom 5% of chart
        } else if score <= 1.0 {
            return Int(5 + (score / 1.0) * 15)  // Crisis: 5%-20%
        } else if score <= 5.0 {
            return Int(20 + ((score - 1.0) / 4.0) * 60)  // Normal: 20%-80%
        } else if score <= 7.0 {
            return Int(80 + ((score - 5.0) / 2.0) * 15)  // Superhuman: 80%-95%
        } else {
            return 95  // Peak performance: top 5% of chart
        }
    }
    
    private let minPercentage: Int = 0
    private let maxPercentage: Int = 100
    
    // Calculate total energy improvement
    /// ✅ FIX: Cumulative - sum ALL deltas (positive and negative) across all hours
    private var totalEnergyImprovement: Int {
        guard !baselinePercentages.isEmpty && !optimalPercentages.isEmpty else { return 0 }
        let totalImprovement = zip(baselinePercentages, optimalPercentages)
            .map { $1 - $0 }  // Calculate delta for each hour (can be positive or negative)
            .reduce(0, +)      // Sum all deltas
        return totalImprovement
    }
    
    // Calculate health action impacts by hour
    private var healthActionImpacts: [HealthActionImpact] {
        calculateHealthActionImpacts()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            VStack(alignment: .leading, spacing: 8) {
                Text("Your Energy Profile")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text("Current vs. Optimal with Health Actions")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            // Chart with Y-axis
            VStack(alignment: .leading, spacing: 8) {
                // Label
                Text("Energy Evolution")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                // Chart with Y-axis
                HStack(alignment: .top, spacing: 8) {
                    // Y-axis labels (0%, 25%, 50%, 75%, 100%)
                    VStack(alignment: .trailing, spacing: 0) {
                        ForEach([100, 75, 50, 25, 0], id: \.self) { percentage in
                            Text("\(percentage)%")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                                .frame(height: 200.0 / 4.0, alignment: .trailing)
                        }
                    }
                    .frame(width: 32)
                    
                    // Timeline bar with energy lines
                    VStack(spacing: 0) {
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                // Background
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.gray.opacity(0.15))
                                    .frame(height: 200)
                                
                                // Energy zone grids (semi-transparent)
                                energyZoneGrids(width: geometry.size.width, height: 200)
                                
                                // Baseline fill area (orange)
                                if !baselineScores.isEmpty {
                                    baselineFillArea(width: geometry.size.width, height: 200)
                                }
                                
                                // Optimal fill area (green)
                                if !optimalScores.isEmpty {
                                    optimalFillArea(width: geometry.size.width, height: 200)
                                }
                                
                                // Baseline energy line (orange)
                                if !baselineScores.isEmpty {
                                    baselineEnergyLine(width: geometry.size.width, height: 200)
                                }
                                
                                // Optimal energy line (green)
                                if !optimalScores.isEmpty {
                                    optimalEnergyLine(width: geometry.size.width, height: 200)
                                }
                            }
                        }
                        .frame(height: 200)
                        
                        // Hour labels positioned OUTSIDE the bar, below it
                        hourLabels
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.1))
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(.ultraThinMaterial)
                    )
            )
            
            // Legend
            HStack(spacing: 20) {
                if !baselineScores.isEmpty {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 8, height: 8)
                        Text("Current")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("Optimal")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Insights Section
            if !baselineScores.isEmpty {
                insightsSection
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .onAppear {
            // 🐛 DEBUG: Generate comprehensive comparison table when chart appears
            DispatchQueue.main.async {
                generateComprehensiveDebugTable()
            }
        }
    }
    
    // MARK: - Chart Drawing
    
    // Energy zone grids (high, medium, low)
    private func energyZoneGrids(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Low energy zone (0-40%): Red tint
            Rectangle()
                .fill(Color.red.opacity(0.05))
                .frame(width: width, height: height * 0.4)
                .offset(y: height * 0.6)
            
            // Medium energy zone (40-70%): Yellow/Orange tint
            Rectangle()
                .fill(Color.orange.opacity(0.05))
                .frame(width: width, height: height * 0.3)
                .offset(y: height * 0.3)
            
            // High energy zone (70-100%): Green tint
            Rectangle()
                .fill(Color.green.opacity(0.05))
                .frame(width: width, height: height * 0.3)
            
            // Grid lines at zone boundaries
            // 40% line (low/medium boundary)
            Path { path in
                let y = height * 0.6
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 1)
            
            // 70% line (medium/high boundary)
            Path { path in
                let y = height * 0.3
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 1)
        }
    }
    
    private func baselineFillArea(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard baselinePercentages.count >= 2 else { return }
            
            let points = baselinePercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                let normalizedPercentage = CGFloat(percentage) / 100.0
                let y = height - (height * normalizedPercentage)
                return CGPoint(x: x, y: y)
            }
            
            // Draw filled area
            path.move(to: CGPoint(x: 0, y: height))
            for point in points {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: width, y: height))
            path.closeSubpath()
        }
        .fill(Color.orange.opacity(0.2))
    }
    
    private func optimalFillArea(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard optimalPercentages.count >= 2 else { return }
            
            let points = optimalPercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                let normalizedPercentage = CGFloat(percentage) / 100.0
                let y = height - (height * normalizedPercentage)
                return CGPoint(x: x, y: y)
            }
            
            // Draw filled area
            path.move(to: CGPoint(x: 0, y: height))
            for point in points {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: width, y: height))
            path.closeSubpath()
        }
        .fill(Color.green.opacity(0.2))
    }
    
    private func baselineEnergyLine(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard baselinePercentages.count >= 2 else { return }
            
            let points = baselinePercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                let normalizedPercentage = CGFloat(percentage) / 100.0
                let y = height - (height * normalizedPercentage)
                return CGPoint(x: x, y: y)
            }
            
            // Draw smooth curve using Catmull-Rom spline
            drawCatmullRomSpline(path: &path, points: points, segments: 20)
        }
        .stroke(Color.orange, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
    }
    
    private func optimalEnergyLine(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard optimalPercentages.count >= 2 else { return }
            
            let points = optimalPercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                let normalizedPercentage = CGFloat(percentage) / 100.0
                let y = height - (height * normalizedPercentage)
                return CGPoint(x: x, y: y)
            }
            
            // Draw smooth curve using Catmull-Rom spline
            drawCatmullRomSpline(path: &path, points: points, segments: 20)
        }
        .stroke(Color.green, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
    }
    
    // MARK: - Catmull-Rom Spline Interpolation
    private func drawCatmullRomSpline(path: inout Path, points: [CGPoint], segments: Int) {
        guard points.count >= 2 else { return }
        
        path.move(to: points[0])
        
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
            for j in 0..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                let point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)
                
                if j == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
    
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
    
    // MARK: - Hour Labels
    private var hourLabels: some View {
        GeometryReader { geometry in
            let labelHours = [0, 6, 12, 18]
            ForEach(labelHours, id: \.self) { hour in
                Text(formatHourLabel(hour))
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .offset(x: geometry.size.width * CGFloat(hour) / 24 - 8, y: 0)
            }
        }
        .frame(height: 16)
    }
    
    private func formatHourLabel(_ hour: Int) -> String {
        let period = hour >= 12 ? "p" : "a"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour)\(period)"
    }
    
    private func formatHourForSuggestion(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour):00 \(period)"
    }
    
    // MARK: - Insights Section
    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Total Energy Improvement
            VStack(alignment: .leading, spacing: 8) {
                Text("Your Energy Potential")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundColor(.green)
                        .font(.title3)
                    
                    Text("You could boost your daily energy by \(totalEnergyImprovement)% with simple habit tweaks")
                        .font(.body)
                        .foregroundColor(.primary)
                }
            }
            
            // ✅ NEW: Scenario Analysis Section (horizontal scrollable carousel)
            VStack(alignment: .leading, spacing: 12) {
                Text("Explore Your Energy Potential")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                let scenarios = generateEnergyScenarios()
                
                if scenarios.isEmpty {
                    Text("Great news! Your current habits are already pretty close to optimal. Keep it up! 🎉")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(scenarios, id: \.id) { scenario in
                                EnergyScenarioCard(
                                    scenario: scenario,
                                    baselineScores: baselineScores,
                                    wakeHour: wakeHour
                                )
                                .frame(width: 320) // Fixed width for cards
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }
            }
        }
        .padding(.top, 8)
    }
    
    // MARK: - Health Action Impact Calculation
    /// Compare user's actual habits vs optimal, only showing differences
    private func calculateHealthActionImpacts() -> [HealthActionImpact] {
        guard !baselineScores.isEmpty && !optimalScores.isEmpty else { return [] }
        
        guard let userHabits = onboardingData else {
            // No user habits data - return empty (can't compare)
            return []
        }
        
        let calendar = Calendar.current
        var impacts: [HealthActionImpact] = []
        
        // Determine what user currently does vs what's optimal
        let userMorningCoffeeHour = userHabits.firstCoffeeTime != nil ? 
            calendar.component(.hour, from: userHabits.firstCoffeeTime!) : nil
        let optimalMorningCoffeeHour = (wakeHour + 2) % 24
        let userHasMorningCoffeeAtOptimalTime = userMorningCoffeeHour == optimalMorningCoffeeHour
        // ✅ UPDATED: Check if user has afternoon coffee (numberOfCups > 1 and lastCoffeeTime is in afternoon)
        let userHasAfternoonCoffee = userHabits.numberOfCups > 1 && 
            (userHabits.lastCoffeeTime != nil && calendar.component(.hour, from: userHabits.lastCoffeeTime!) >= 12)
        let optimalHasAfternoonCoffee = true // Optimal includes afternoon coffee
        
        let userHasPostMealMovement = userHabits.postMealMovement
        let optimalHasPostMealMovement = true // Optimal includes post-meal movement
        
        // ✅ UPDATED: Use hasGoodHydrationHabits
        let userHasRegularHydration = userHabits.hasGoodHydrationHabits
        let optimalHasRegularHydration = true // Optimal includes regular hydration
        
        // Check if user exercises regularly (4+ times per week is considered regular)
        let userExercisesRegularly = userHabits.weeklyExerciseFrequency >= 4
        let optimalHasMorningExercise = true
        let optimalHasAfternoonExercise = true
        
        for hour in 0..<24 {
            let baseline = baselinePercentages[hour]
            let optimal = optimalPercentages[hour]
            let improvement = optimal - baseline
            
            if improvement > 10 { // Only show significant improvements (10%+)
                var actions: [String] = []
                
                // 1. Check for morning coffee (if user doesn't have it or has it at wrong time)
                let morningCoffeeHour = optimalMorningCoffeeHour
                if !userHasMorningCoffeeAtOptimalTime {
                    // Coffee effect peaks 30-60min, lasts ~10 hours with decay
                    if hour >= morningCoffeeHour && hour <= (morningCoffeeHour + 3) {
                        if userMorningCoffeeHour == nil {
                            actions.append("Try your first coffee around \(formatHourForSuggestion(morningCoffeeHour)) for better energy timing")
                        } else {
                            actions.append("Moving your coffee to \(formatHourForSuggestion(morningCoffeeHour)) could boost your morning energy")
                        }
                    }
                }
                
                // 2. Check for afternoon coffee (if user doesn't have it)
                let afternoonCoffeeHour = 14
                if !userHasAfternoonCoffee && optimalHasAfternoonCoffee {
                    if hour >= afternoonCoffeeHour && hour <= (afternoonCoffeeHour + 3) {
                        actions.append("Try an afternoon coffee around 2 PM to beat the afternoon slump")
                    }
                }
                
                // 3. Check for post-meal movement (if user doesn't do it)
                if !userHasPostMealMovement && optimalHasPostMealMovement {
                    // ✅ UPDATED: Use separate meal times
                    let mealHours = [
                        calendar.component(.hour, from: userHabits.breakfastTime),
                        calendar.component(.hour, from: userHabits.lunchTime),
                        calendar.component(.hour, from: userHabits.dinnerTime)
                    ]
                    for mealHour in mealHours {
                        // Post-meal movement helps 30min-2h after meal
                        if hour > mealHour && hour <= (mealHour + 2) {
                            actions.append("Take a 10-minute walk after meals to boost energy")
                            break // Only add once per hour
                        }
                    }
                }
                
                // 4. Check for afternoon exercise (if user doesn't exercise regularly)
                let afternoonExerciseHour = 15
                if !userExercisesRegularly && optimalHasAfternoonExercise {
                    // Afternoon exercise boost occurs 2-5 hours after
                    if hour >= (afternoonExerciseHour + 2) && hour <= (afternoonExerciseHour + 5) {
                        actions.append("A 30-minute walk or workout at 3 PM can boost your afternoon energy")
                    }
                }
                
                // 5. Check for hydration (if user doesn't hydrate regularly)
                if !userHasRegularHydration && optimalHasRegularHydration {
                    let hydrationHours = (0..<8).map { (wakeHour + $0 * 2) % 24 }
                    if hydrationHours.contains(hour) {
                        actions.append("Drinking water regularly helps maintain steady energy")
                    }
                }
                
                // 6. Check for morning exercise (if user doesn't exercise regularly)
                let morningExerciseHour = (wakeHour + 1) % 24
                if !userExercisesRegularly && optimalHasMorningExercise {
                    // Morning exercise boost occurs 2-5 hours after
                    if hour >= (morningExerciseHour + 2) && hour <= (morningExerciseHour + 5) {
                        actions.append("Morning movement (even 10 minutes) can boost your day")
                    }
                }
                
                // Only add if there are actual differences to show
                if !actions.isEmpty {
                    impacts.append(HealthActionImpact(
                        hour: hour,
                        improvement: improvement,
                        actions: actions
                    ))
                }
            }
        }
        
        return impacts.sorted { $0.improvement > $1.improvement }
    }
    
    // MARK: - Scenario Generation
    /// Generate fun scenario analyses based on gaps between user historical data vs optimal
    private func generateEnergyScenarios() -> [EnergyScenario] {
        guard !baselineScores.isEmpty && !optimalScores.isEmpty,
              let userHabits = onboardingData else {
            return []
        }
        
        var scenarios: [EnergyScenario] = []
        
        // 1. Sleep Quality Scenario
        if let report = report, report.sleepAnalysis.quality != "excellent" {
            let avgSleepHours = report.sleepAnalysis.averageHours
            let optimalSleepHours = 8.0
            let sleepGap = optimalSleepHours - avgSleepHours
            
            if sleepGap > 0.5 { // Only show if significant gap
                let scenarioScores = calculateScenarioScores(factor: "sleep", userHabits: userHabits)
                let improvement = calculateAverageImprovement(baseline: baselineScores, scenario: scenarioScores)
                
                scenarios.append(EnergyScenario(
                    id: "sleep",
                    title: "If you could sleep a bit more each day",
                    icon: "bed.double.fill",
                    iconColor: .blue,
                    description: "Getting \(String(format: "%.1f", optimalSleepHours)) hours of quality sleep instead of \(String(format: "%.1f", avgSleepHours)) hours",
                    scenarioScores: scenarioScores,
                    estimatedImprovement: improvement,
                    personifiedTip: "Your body is asking for just a little more rest. Even 30 minutes earlier can make a world of difference in how you feel throughout the day."
                ))
            }
        }
        
        // 2. Hydration Scenario
        if !userHabits.hasGoodHydrationHabits {
            let scenarioScores = calculateScenarioScores(factor: "hydration", userHabits: userHabits)
            let improvement = calculateAverageImprovement(baseline: baselineScores, scenario: scenarioScores)
            
            scenarios.append(EnergyScenario(
                id: "hydration",
                title: "If you drank water more regularly",
                icon: "drop.fill",
                iconColor: .cyan,
                description: "Staying hydrated throughout your day",
                scenarioScores: scenarioScores,
                estimatedImprovement: improvement,
                personifiedTip: "Think of water as your body's gentle energy booster. A glass every 2 hours keeps your energy steady, like a friend reminding you to take care of yourself."
            ))
        }
        
        // 3. Exercise Scenario
        if userHabits.weeklyExerciseFrequency < 4 {
            let currentFreq = userHabits.weeklyExerciseFrequency
            let optimalFreq = 5
            let scenarioScores = calculateScenarioScores(factor: "exercise", userHabits: userHabits)
            let improvement = calculateAverageImprovement(baseline: baselineScores, scenario: scenarioScores)
            
            scenarios.append(EnergyScenario(
                id: "exercise",
                title: "If you moved your body more often",
                icon: "figure.run",
                iconColor: .green,
                description: "Increasing from \(currentFreq) to \(optimalFreq) workouts per week",
                scenarioScores: scenarioScores,
                estimatedImprovement: improvement,
                personifiedTip: "Your body loves to move! Even a 20-minute walk after lunch can wake up your energy. It's like giving yourself a natural energy drink, but better."
            ))
        }
        
        // 4. Combined Meal Quality + Post-Meal Movement Scenario
        if userHabits.mealQuality < 5 || !userHabits.postMealMovement {
            let scenarioScores = calculateScenarioScores(factor: "mealQualityAndMovement", userHabits: userHabits)
            let improvement = calculateAverageImprovement(baseline: baselineScores, scenario: scenarioScores)
            
            let qualityDescription: String
            switch userHabits.mealQuality {
            case 1: qualityDescription = "ultra-processed"
            case 2: qualityDescription = "processed"
            case 3: qualityDescription = "minimally processed"
            case 4: qualityDescription = "whole foods"
            default: qualityDescription = "current"
            }
            
            var descriptionParts: [String] = []
            if userHabits.mealQuality < 5 {
                descriptionParts.append("upgrading from \(qualityDescription) to nutrient-dense whole foods")
            }
            if !userHabits.postMealMovement {
                descriptionParts.append("taking a 15-minute walk after meals")
            }
            let combinedDescription = descriptionParts.joined(separator: " and ")
            
            scenarios.append(EnergyScenario(
                id: "mealQualityAndMovement",
                title: "If you improved your meals and movement",
                icon: "leaf.fill",
                iconColor: .green,
                description: combinedDescription.isEmpty ? "Better meal quality and post-meal movement" : combinedDescription,
                scenarioScores: scenarioScores,
                estimatedImprovement: improvement,
                personifiedTip: "Think of your meals as fuel for your energy engine. Nutrient-dense foods are like premium fuel, and a gentle walk after eating helps your body process that fuel more efficiently - giving you steady, long-lasting energy instead of quick spikes and crashes."
            ))
        }
        
        // 5. Coffee Timing Scenario (only if user drinks coffee but at wrong time)
        if let firstCoffee = userHabits.firstCoffeeTime {
            let calendar = Calendar.current
            let userCoffeeHour = calendar.component(.hour, from: firstCoffee)
            let optimalCoffeeHour = (wakeHour + 2) % 24
            let hourDiff = abs(userCoffeeHour - optimalCoffeeHour)
            
            if hourDiff > 1 { // More than 1 hour difference
                let scenarioScores = calculateScenarioScores(factor: "coffeeTiming", userHabits: userHabits)
                let improvement = calculateAverageImprovement(baseline: baselineScores, scenario: scenarioScores)
                
                scenarios.append(EnergyScenario(
                    id: "coffeeTiming",
                    title: "If you timed your coffee just right",
                    icon: "cup.and.saucer.fill",
                    iconColor: .brown,
                    description: "Having your first coffee around \(formatHourForSuggestion(optimalCoffeeHour))",
                    scenarioScores: scenarioScores,
                    estimatedImprovement: improvement,
                    personifiedTip: "Your morning coffee is like a friend who knows exactly when you need them most. Waiting 2 hours after waking lets your natural energy wake up first, then coffee gives you that perfect boost."
                ))
            }
        }
        
        // 6. Light Exposure Scenario (only if current light exposure is suboptimal)
        if let report = report {
            let currentMorningMinutes = report.lightExposureAnalysis.averageMorningMinutes
            let optimalMorningMinutes = 30.0 // Target: 30 minutes
            
            if currentMorningMinutes < 20.0 { // Show if below good threshold
                let scenarioScores = calculateScenarioScores(factor: "lightExposure", userHabits: userHabits)
                let improvement = calculateAverageImprovement(baseline: baselineScores, scenario: scenarioScores)
                
                scenarios.append(EnergyScenario(
                    id: "lightExposure",
                    title: "If you got more morning sunlight",
                    icon: "sun.max.fill",
                    iconColor: .yellow,
                    description: "Getting 30 minutes of natural light within an hour of waking",
                    scenarioScores: scenarioScores,
                    estimatedImprovement: improvement,
                    personifiedTip: "Your body's internal clock loves the morning sun. Just 30 minutes outside after waking is like pressing the reset button on your energy - it tells your body 'it's time to be awake and alert!'"
                ))
            }
        }
        
        
        return scenarios.sorted { $0.estimatedImprovement > $1.estimatedImprovement }
    }
    
    /// Calculate energy scores for a specific scenario using the actual energy scoring engine
    private func calculateScenarioScores(factor: String, userHabits: OnboardingHealthData) -> [Double] {
        guard let report = report else { return baselineScores }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // 🐛 DEBUG: Log scenario calculation start
        AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [SCENARIO_DEBUG] SCENARIO CALCULATION - \(factor.uppercased())", category: .energy)
        AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)

        // Get energy scoring engine
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )

        // Generate baseline temporary data from user's actual habits (same as baseline generation)
        let baselineTemporaryData = generateBaselineTemporaryData(
            from: userHabits,
            report: report,
            date: today
        )

        // Create scenario-specific temporary data by modifying baseline data
        let scenarioTemporaryData = createScenarioTemporaryData(
            factor: factor,
            baselineData: baselineTemporaryData,
            userHabits: userHabits,
            report: report,
            date: today
        )

        // 🐛 DEBUG: Log health actions input data for this scenario
        AppLogger.info("🐛 [SCENARIO_DEBUG] Scenario Health Actions Input Data:", category: .energy)
        
        // ✅ NEW: Log sleep data from HealthKitManager (same as baseline would use)
        let healthKitManager = HealthKitManager.shared
        AppLogger.info("🐛 [SCENARIO_DEBUG] • Sleep: \(String(format: "%.1f", healthKitManager.lastNightSleep/3600))h, Sleep Debt: \(String(format: "%.1f", healthKitManager.sleepDebt/3600))h", category: .energy)
        
        if let scenarioData = scenarioTemporaryData {
            AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Meals: \(scenarioData.meals?.count ?? 0)", category: .energy)
            if let meals = scenarioData.meals {
                for (index, meal) in meals.enumerated() {
                    let hour = Calendar.current.component(.hour, from: meal.timestamp)
                    AppLogger.info("🐛 [SCENARIO_DEBUG]   - Meal \(index+1): \(hour):00, Quality: \(meal.mealQuality), Size: \(meal.estimatedSize), Movement: \(meal.postMealMovement)", category: .energy)
                }
            }
            AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Coffee: \(scenarioData.coffeeLogs?.count ?? 0)", category: .energy)
            if let coffees = scenarioData.coffeeLogs {
                for (index, coffee) in coffees.enumerated() {
                    let hour = Calendar.current.component(.hour, from: coffee.timestamp)
                    AppLogger.info("🐛 [SCENARIO_DEBUG]   - Coffee \(index+1): \(hour):00", category: .energy)
                }
            }
            let hydrationTotal = scenarioData.hydrationLogs?.reduce(0) { $0 + $1.amount } ?? 0
            AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Hydration: \(scenarioData.hydrationLogs?.count ?? 0) logs, Total: \(hydrationTotal)ml", category: .energy)
            AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Exercise: \(scenarioData.exerciseSessions?.count ?? 0) sessions", category: .energy)
            // ✅ NEW: Log focus blocks
            AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Focus Blocks: \(scenarioData.focusBlocks?.count ?? 0) blocks", category: .energy)
            if let focusBlocks = scenarioData.focusBlocks {
                for (index, block) in focusBlocks.enumerated() {
                    let startHour = calendar.component(.hour, from: block.startTime)
                    let endHour = calendar.component(.hour, from: block.endTime)
                    let duration = Int(block.duration / 60)
                    AppLogger.info("🐛 [SCENARIO_DEBUG]   - Block \(index+1): \(startHour):00-\(endHour):00 (\(duration)min), Type: \(block.type.rawValue)", category: .energy)
                }
            }
            // ✅ NEW: Log light exposure
            if let lightExposure = scenarioData.lightExposure {
                AppLogger.info("🐛 [SCENARIO_DEBUG] • Morning Light: \(lightExposure.morningLightMinutes)min, Natural Light: \(lightExposure.naturalLightHours)h", category: .energy)
            }
        } else {
            AppLogger.info("🐛 [SCENARIO_DEBUG] • Using HealthKit data (no temporary data injection)", category: .energy)
        }
        
        // ✅ For sleep scenario, set perfect 8-hour sleep (0 debt) to match optimal profile
        // ✅ For all other scenarios, use median sleep from report (not lastNightSleep)
        let originalSleepDebt = healthKitManager.sleepDebt
        let originalLastNightSleep = healthKitManager.lastNightSleep
        
        if factor == "sleep" {
            // ✅ CRITICAL FIX: Sleep scenario should show improvement from median baseline to perfect 8h sleep
            // NOT just set perfect sleep directly - that doesn't show the user's improvement potential
            let medianSleepHours = report.sleepAnalysis.averageHours // Use same median as baseline
            let targetSleep = AppConstants.Sleep.targetHours // 8 hours

            // 🐛 DEBUG: Log sleep data sources and values BEFORE setting
            AppLogger.info("🐛 [SLEEP_DEBUG] ═══════════════════════════════════════", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] SLEEP SCENARIO - Data Sources and Values:", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Original HealthKit lastNightSleep: \(originalLastNightSleep/3600)h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Original HealthKit sleepDebt: \(originalSleepDebt/3600)h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Report sleepAnalysis.averageHours (MEDIAN): \(medianSleepHours)h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Optimizing from median (\(medianSleepHours)h) to perfect (\(targetSleep/3600)h)", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Setting sleep debt: 0h (perfect sleep scenario)", category: .energy)

            // ✅ FIX: Use perfect 8h sleep with 0 debt (optimization scenario)
            healthKitManager.lastNightSleep = targetSleep
            healthKitManager.sleepDebt = 0

            AppLogger.info("🐛 [SLEEP_DEBUG] Set optimized sleep for sleep scenario: \(targetSleep/3600)h, sleep debt: 0h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] This shows improvement from median \(medianSleepHours)h baseline to perfect 8h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] ═══════════════════════════════════════", category: .energy)
        } else {
            // ✅ FIX: For all other scenarios, use median sleep from report for baseline with 8h target
            // Note: report is already unwrapped at the start of the function
            let medianSleepHours = report.sleepAnalysis.averageHours // This is the median from last 7 days
            let targetSleep = AppConstants.Sleep.targetHours // 8 hours (match AppConstants)
            let medianSleepDebt = max(0, targetSleep - (medianSleepHours * 3600))

            // 🐛 DEBUG: Log sleep data sources and values for non-sleep scenarios
            AppLogger.info("🐛 [SLEEP_DEBUG] ═══════════════════════════════════════", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] NON-SLEEP SCENARIO (\(factor.uppercased())) - Data Sources and Values:", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Original HealthKit lastNightSleep: \(originalLastNightSleep/3600)h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Original HealthKit sleepDebt: \(originalSleepDebt/3600)h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Report sleepAnalysis.averageHours: \(medianSleepHours)h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Target sleep for debt calculation: \(targetSleep/3600)h", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] • Calculated sleep debt: \(medianSleepDebt/3600)h", category: .energy)

            // Temporarily set sleep debt based on median, not lastNightSleep
            healthKitManager.lastNightSleep = medianSleepHours * 3600
            healthKitManager.sleepDebt = medianSleepDebt

            AppLogger.info("🐛 [SLEEP_DEBUG] Set baseline sleep for \(factor) scenario: \(medianSleepHours)h, sleep debt: \(medianSleepDebt/3600)h (target: 8h)", category: .energy)
            AppLogger.info("🐛 [SLEEP_DEBUG] ═══════════════════════════════════════", category: .energy)
        }
        
        defer {
            // Restore original values after calculation
            healthKitManager.sleepDebt = originalSleepDebt
            healthKitManager.lastNightSleep = originalLastNightSleep
        }
        
        var scenarioScores: [Double] = []

        // 🐛 DEBUG: Log per-hour calculation
        AppLogger.info("🐛 [SCENARIO_DEBUG] Starting 24-hour scenario calculation...", category: .energy)

        // Calculate scores for all 24 hours using the energy scoring engine
        for hour in 0..<24 {
            guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                scenarioScores.append(baselineScores[hour])
                continue
            }

            // Create context with scenario-specific temporary data
            let context = EnergyCalculationContext.historical(
                at: hourDate,
                temporaryData: scenarioTemporaryData
            )

            // Calculate energy score using the scientific method
            let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
            scenarioScores.append(result.score)

            // 🐛 DEBUG: Log energy score for this hour
            AppLogger.info("🐛 [SCENARIO_DEBUG] Hour \(String(format: "%02d", hour)):00 → Energy Score: \(String(format: "%.2f", result.score))", category: .energy)
        }

        // 🐛 DEBUG: Log complete scenario curve and comparison
        AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [SCENARIO_DEBUG] \(factor.uppercased()) SCENARIO - Complete 24-Hour Profile (Raw Scores):", category: .energy)
        let scenarioScoreString = scenarioScores.map { String(format: "%.1f", $0) }.joined(separator: ", ")
        AppLogger.info("🐛 [SCENARIO_DEBUG] [Hours 00-23]: [\(scenarioScoreString)]", category: .energy)

        // 🐛 DEBUG: Calculate and log average improvement using raw scores
        let baselineAvg = baselineScores.reduce(0, +) / Double(baselineScores.count)
        let scenarioAvg = scenarioScores.reduce(0, +) / Double(scenarioScores.count)
        let avgImprovement = scenarioAvg - baselineAvg
        AppLogger.info("🐛 [SCENARIO_DEBUG] Average Energy Improvement: \(String(format: "%.1f", avgImprovement)) raw score points (Base: \(String(format: "%.2f", baselineAvg)), Scenario: \(String(format: "%.2f", scenarioAvg)))", category: .energy)
        AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)

        return scenarioScores
    }

    /// 🐛 DEBUG: Generate comprehensive debug table comparing all energy curves
    private func generateComprehensiveDebugTable() {
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] COMPLETE ENERGY CURVES COMPARISON TABLE", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)

        let scenarios = generateEnergyScenarios()
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] Generated \(scenarios.count) scenarios for comparison", category: .energy)

        // Create header
        var headerLine = "Hour | Baseline | Optimal"
        for scenario in scenarios.prefix(4) { // Limit to first 4 scenarios for readability
            headerLine += " | \(scenario.id.prefix(8))"
        }
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(headerLine)", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] " + String(repeating: "-", count: headerLine.count), category: .energy)

        // Generate table rows for each hour
        for hour in 0..<24 {
            let baselineScore = baselineScores.indices.contains(hour) ? baselineScores[hour] : 0.0
            let optimalScore = optimalScores.indices.contains(hour) ? optimalScores[hour] : 0.0

            var rowLine = String(format: " %02d  | %6.2f | %6.2f", hour, baselineScore, optimalScore)

            // Add scenario scores
            for scenario in scenarios.prefix(4) {
                let scenarioScore = scenario.scenarioScores.indices.contains(hour) ? scenario.scenarioScores[hour] : 0.0
                rowLine += String(format: " | %8.2f", scenarioScore)
            }
            AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(rowLine)", category: .energy)
        }

        // Add summary statistics
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] " + String(repeating: "-", count: headerLine.count), category: .energy)
        let baselineAvg = baselineScores.reduce(0, +) / Double(baselineScores.count)
        let optimalAvg = optimalScores.reduce(0, +) / Double(optimalScores.count)
        let optimalImprovement = ((optimalAvg - baselineAvg) / 6.0) * 100.0

        var avgLine = String(format: "Avg  | %6.2f | %6.2f", baselineAvg, optimalAvg)
        for scenario in scenarios.prefix(4) {
            let scenarioAvg = scenario.scenarioScores.reduce(0, +) / Double(scenario.scenarioScores.count)
            avgLine += String(format: " | %8.2f", scenarioAvg)
        }
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(avgLine)", category: .energy)

        var impLine = String(format: "Imp%% | %6@ | %6.1f", "---", optimalImprovement)
        for scenario in scenarios.prefix(4) {
            let scenarioAvg = scenario.scenarioScores.reduce(0, +) / Double(scenario.scenarioScores.count)
            let scenarioImprovement = ((scenarioAvg - baselineAvg) / 6.0) * 100.0
            impLine += String(format: " | %8.1f", scenarioImprovement)
        }
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(impLine)", category: .energy)

        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] Energy scores are on 0.5-6.0 scale (Raw)", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] Improvement percentages calculated as: ((avg - baseline) / 6.0) * 100", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)
    }

    /// Generate baseline temporary health data from user habits (same logic as OnboardingBaselineEnergyGenerator)
    /// ✅ FIX: Always generate baseline data for scenarios to ensure proper inheritance
    /// Scenarios need baseline data + optimization, not just optimization alone
    private func generateBaselineTemporaryData(
        from userHabits: OnboardingHealthData,
        report: OnboardingHealthReport,
        date: Date
    ) -> TemporaryHealthData? {
        // ✅ FIX: Use the exact same data generator methods as actual baseline generation
        // This ensures 100% consistency between baseline and scenario calculations
        AppLogger.info("🐛 [SCENARIO_BASELINE] Generating baseline data for scenario calculations", category: .energy)
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let dataGenerator = OnboardingHealthDataGenerator.shared
        
        // ✅ Use same methods as OnboardingBaselineEnergyGenerator.generateBaselineEnergyProfileTCM()
        // Generate meals using separate meal times
        let meals = dataGenerator.generateMealsUpToHour(23, date: today, from: userHabits)
        
        // Generate coffee logs using numberOfCups and first/last times
        let coffeeLogs = dataGenerator.generateCoffeeLogsUpToHour(23, date: today, from: userHabits)
        
        // Generate hydration logs using hasGoodHydrationHabits
        let hydrationLogs = dataGenerator.generateHydrationLogsUpToHour(23, date: today, from: userHabits)
        
        // Generate exercise sessions
        let exerciseSessions = dataGenerator.generateExerciseSessions(date: today, from: report)
        
        // Generate focus blocks (same as baseline)
        let focusBlocks = dataGenerator.generateOptimalFocusBlocks(date: today, from: userHabits)
        
        // ✅ Note: Baseline sets lightExposure to nil (handled by TCM base)
        // Sleep is handled via HealthKitManager.sleepDebt (not in temporary data)
        
        return TemporaryHealthData(
            meals: meals.isEmpty ? nil : meals,
            coffeeLogs: coffeeLogs.isEmpty ? nil : coffeeLogs,
            hydrationLogs: hydrationLogs.isEmpty ? nil : hydrationLogs,
            exerciseSessions: exerciseSessions.isEmpty ? nil : exerciseSessions,
            lightExposure: nil, // Same as baseline - handled by TCM base
            focusBlocks: focusBlocks.isEmpty ? nil : focusBlocks // ✅ NEW: Include focus blocks
        )
    }
    
    /// Create scenario-specific temporary health data by modifying baseline data
    private func createScenarioTemporaryData(
        factor: String,
        baselineData: TemporaryHealthData?,
        userHabits: OnboardingHealthData,
        report: OnboardingHealthReport,
        date: Date
    ) -> TemporaryHealthData? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let wakeHour = self.wakeHour
        
        // Start with baseline data
        var meals = baselineData?.meals ?? []
        var coffeeLogs = baselineData?.coffeeLogs ?? []
        var hydrationLogs = baselineData?.hydrationLogs ?? []
        var exerciseSessions = baselineData?.exerciseSessions ?? []
        var lightExposure = baselineData?.lightExposure
        var focusBlocks = baselineData?.focusBlocks ?? []
        
        switch factor {
        case "sleep":
            // ✅ Sleep is handled via HealthKitManager.sleepDebt (set to 0 in calculateScenarioScores)
            // Keep baseline data as-is
            break
            
        case "hydration":
            // ✅ Match optimal profile: 2000ml (8 glasses, 250ml each)
            let totalML = 2000 // Optimal hydration (8 glasses)
            let targetLogs = 8
            let mlPerLog = 250 // ✅ Match optimal: 250ml per glass
            hydrationLogs = (0..<targetLogs).compactMap { i in
                let logHour = (wakeHour + (i * 2)) % 24
                guard let logDate = calendar.date(bySettingHour: logHour, minute: 0, second: 0, of: today) else {
                    return nil
                }
                return HydrationLog(
                    id: UUID(),
                    timestamp: logDate,
                    amount: mlPerLog,
                    duringFocusBlock: false,
                    blockId: nil
                )
            }
            
        case "exercise":
            // ✅ Match optimal profile: Morning (wakeHour + 1, 30min moderate) + Afternoon (15:00, 30min moderate)
            exerciseSessions = []
            
            // Morning exercise: 1 hour after wake (circadian boost)
            if let morningExerciseDate = calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) {
                exerciseSessions.append(ExerciseSession(
                    id: UUID(),
                    startDate: morningExerciseDate,
                    duration: 30 * 60, // 30 minutes
                    intensity: .moderate,
                    averageHeartRate: nil,
                    activityType: "Running",
                    source: .manual,
                    healthKitWorkoutId: nil
                ))
            }
            
            // Afternoon exercise: 3 PM (combats afternoon dip)
            if let afternoonExerciseDate = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: today) {
                exerciseSessions.append(ExerciseSession(
                    id: UUID(),
                    startDate: afternoonExerciseDate,
                    duration: 30 * 60, // 30 minutes
                    intensity: .moderate,
                    averageHeartRate: nil,
                    activityType: "Running",
                    source: .manual,
                    healthKitWorkoutId: nil
                ))
            }
            
        case "coffeeTiming":
            // ✅ Match optimal profile: 2 cups (wakeHour + 2, and 14:00)
            let optimalCoffeeHour = (wakeHour + 2) % 24
            coffeeLogs = []
            
            if let optimalCoffeeDate = calendar.date(bySettingHour: optimalCoffeeHour, minute: 0, second: 0, of: today) {
                coffeeLogs.append(CoffeeLog(
                    id: UUID(),
                    timestamp: optimalCoffeeDate,
                    duringFocusBlock: false,
                    blockId: nil
                ))
            }
            
            // Add afternoon coffee (14:00)
            if let afternoonCoffeeDate = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: today) {
                coffeeLogs.append(CoffeeLog(
                    id: UUID(),
                    timestamp: afternoonCoffeeDate,
                    duringFocusBlock: false,
                    blockId: nil
                ))
            }
            
        case "lightExposure":
            // ✅ Match optimal profile: 30min natural, 2.0h natural light, eveningScreenTime: 0
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let morningLightTime = calendar.date(bySettingHour: wakeHour, minute: 15, second: 0, of: today) ?? wakeTime
            
            lightExposure = LightExposure(
                morningLightMinutes: 30, // ✅ Match optimal
                morningLightIntensity: .natural, // ✅ Match optimal
                morningLightTimestamp: morningLightTime,
                eveningLightCutoff: calendar.date(bySettingHour: (wakeHour + 14) % 24, minute: 0, second: 0, of: today), // ✅ Match optimal: 2 hours before bedtime
                eveningScreenTime: 0, // ✅ Match optimal: no evening screen time
                naturalLightHours: 2.0, // ✅ Match optimal
                artificialBrightLightMinutes: 0,
                dataSource: .inferred,
                confidence: 0.9,
                calculatedAt: Date()
            )
            
        case "mealQuality", "mealQualityAndMovement":
            // ✅ Match optimal profile: quality 5 (nutrient-dense) + post-meal movement: true, movementMinutes: 15
            meals = meals.map { meal in
                EnhancedMealEntry(
                    id: meal.id,
                    timestamp: meal.timestamp,
                    mealQuality: 5, // ✅ Match optimal: nutrient-dense
                    estimatedSize: meal.estimatedSize,
                    postMealMovement: true, // ✅ Match optimal: also enable post-meal movement
                    movementMinutes: 15, // ✅ Match optimal
                    qualityInputMethod: meal.qualityInputMethod,
                    photoURL: meal.photoURL
                )
            }
            
        default:
            break
        }
        
        return TemporaryHealthData(
            meals: meals.isEmpty ? nil : meals,
            coffeeLogs: coffeeLogs.isEmpty ? nil : coffeeLogs,
            hydrationLogs: hydrationLogs.isEmpty ? nil : hydrationLogs,
            exerciseSessions: exerciseSessions.isEmpty ? nil : exerciseSessions,
            lightExposure: lightExposure,
            focusBlocks: focusBlocks.isEmpty ? nil : focusBlocks // ✅ Include focus blocks
        )
    }
    
    /// Calculate cumulative improvement using raw scores with box approach mapping
    private func calculateAverageImprovement(baseline: [Double], scenario: [Double]) -> Int {
        guard baseline.count == scenario.count else { return 0 }

        var totalImprovement = 0.0

        for i in 0..<baseline.count {
            // Use box approach mapping instead of linear clamping
            let baselinePct = Double(scoreToPercentage(baseline[i]))
            let scenarioPct = Double(scoreToPercentage(scenario[i]))
            let improvement = scenarioPct - baselinePct

            // Sum all deltas (positive and negative)
            totalImprovement += improvement
        }

        // Return cumulative sum of all deltas as percentage points
        return Int(round(totalImprovement))
    }
}

// MARK: - Supporting Types
struct HealthActionImpact {
    let hour: Int
    let improvement: Int
    let actions: [String]
}

struct HealthActionImpactRow: View {
    let impact: HealthActionImpact
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "clock.fill")
                    .foregroundColor(.blue)
                    .font(.caption)
                
                Text("Around \(formatHour(impact.hour))")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("+\(impact.improvement)% energy")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
            }
            
            ForEach(impact.actions, id: \.self) { action in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(.orange)
                        .font(.caption)
                        .padding(.top, 2)
                    
                    Text(action)
                        .font(.body)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 4)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour):00 \(period)"
    }
}

// MARK: - Supporting Types for Scenarios
struct EnergyScenario: Identifiable {
    let id: String
    let title: String
    let icon: String
    let iconColor: Color
    let description: String
    let scenarioScores: [Double] // Energy profile for this scenario
    let estimatedImprovement: Int // Average percentage improvement
    let personifiedTip: String // Warm, personified tip
}

struct EnergyScenarioCard: View {
    let scenario: EnergyScenario
    let baselineScores: [Double]
    let wakeHour: Int
    
    // Convert scores to percentages using box approach mapping
    private var baselinePercentages: [Int] {
        baselineScores.map { scoreToPercentage($0) }
    }

    private var scenarioPercentages: [Int] {
        scenario.scenarioScores.map { scoreToPercentage($0) }
    }

    // Map extended raw score ranges to chart percentages (matching main chart)
    private func scoreToPercentage(_ score: Double) -> Int {
        if score <= 0.0 {
            return 5  // Severe debt: bottom 5% of chart
        } else if score <= 1.0 {
            return Int(5 + (score / 1.0) * 15)  // Crisis: 5%-20%
        } else if score <= 5.0 {
            return Int(20 + ((score - 1.0) / 4.0) * 60)  // Normal: 20%-80%
        } else if score <= 7.0 {
            return Int(80 + ((score - 5.0) / 2.0) * 15)  // Superhuman: 80%-95%
        } else {
            return 95  // Peak performance: top 5% of chart
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: scenario.icon)
                    .foregroundColor(scenario.iconColor)
                    .font(.title2)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(scenario.iconColor.opacity(0.15))
                    )
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(scenario.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Text(scenario.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            // Mini Energy Profile Chart (matching main chart style)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Energy Profile")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    HStack(spacing: 12) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.orange)
                                .frame(width: 6, height: 6)
                            Text("Current")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                        
                        HStack(spacing: 4) {
                            Circle()
                                .fill(scenario.iconColor)
                                .frame(width: 6, height: 6)
                            Text("With this change")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // Mini chart with Y-axis and grid (matching main chart)
                HStack(alignment: .top, spacing: 4) {
                    // Y-axis labels (0%, 50%, 100%)
                    VStack(alignment: .trailing, spacing: 0) {
                        ForEach([100, 50, 0], id: \.self) { percentage in
                            Text("\(percentage)%")
                                .font(.system(size: 7))
                                .foregroundColor(.secondary)
                                .frame(height: 80.0 / 2.0, alignment: .trailing)
                        }
                    }
                    .frame(width: 24)
                    
                    // Chart area
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            // Background
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.gray.opacity(0.1))
                            
                            // Energy zone grids (semi-transparent, matching main chart)
                            miniEnergyZoneGrids(width: geometry.size.width, height: geometry.size.height)
                            
                            // Baseline fill area (orange)
                            miniEnergyFillArea(
                                percentages: baselinePercentages,
                                color: .orange,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                            
                            // Scenario fill area (scenario color)
                            miniEnergyFillArea(
                                percentages: scenarioPercentages,
                                color: scenario.iconColor,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                            
                            // Baseline energy line (orange, waveform style)
                            miniEnergyLine(
                                percentages: baselinePercentages,
                                color: .orange,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                            
                            // Scenario energy line (scenario color, waveform style)
                            miniEnergyLine(
                                percentages: scenarioPercentages,
                                color: scenario.iconColor,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                        }
                    }
                    .frame(height: 80)
                }
            }
            
            // Improvement stat
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Average boost")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("+\(scenario.estimatedImprovement)%")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(scenario.iconColor)
                }
                
                Spacer()
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(scenario.iconColor.opacity(0.1))
            )
            
            // Personified tip
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "heart.fill")
                    .foregroundColor(.pink)
                    .font(.caption)
                    .padding(.top, 2)
                
                Text(scenario.personifiedTip)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
            )
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
    
    // Mini chart helpers (matching main chart style)
    private func miniEnergyZoneGrids(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Low energy zone (0-40%): Red tint
            Rectangle()
                .fill(Color.red.opacity(0.05))
                .frame(width: width, height: height * 0.4)
                .offset(y: height * 0.6)
            
            // Medium energy zone (40-70%): Yellow/Orange tint
            Rectangle()
                .fill(Color.orange.opacity(0.05))
                .frame(width: width, height: height * 0.3)
                .offset(y: height * 0.3)
            
            // High energy zone (70-100%): Green tint
            Rectangle()
                .fill(Color.green.opacity(0.05))
                .frame(width: width, height: height * 0.3)
            
            // Grid lines at zone boundaries
            // 40% line (low/medium boundary)
            Path { path in
                let y = height * 0.6
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 0.5)
            
            // 70% line (medium/high boundary)
            Path { path in
                let y = height * 0.3
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 0.5)
        }
    }
    
    // Fill area (matching main chart)
    private func miniEnergyFillArea(percentages: [Int], color: Color, width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard percentages.count >= 2 else { return }
            
            let points = percentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / CGFloat(percentages.count - 1)
                let normalizedPercentage = CGFloat(percentage) / 100.0
                let y = height - (height * normalizedPercentage)
                return CGPoint(x: x, y: y)
            }
            
            // Draw filled area
            path.move(to: CGPoint(x: 0, y: height))
            for point in points {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: width, y: height))
            path.closeSubpath()
        }
        .fill(color.opacity(0.2))
    }
    
    // Waveform line (matching main chart with Catmull-Rom spline)
    private func miniEnergyLine(percentages: [Int], color: Color, width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard percentages.count >= 2 else { return }
            
            let points = percentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / CGFloat(percentages.count - 1)
                let normalizedPercentage = CGFloat(percentage) / 100.0
                let y = height - (height * normalizedPercentage)
                return CGPoint(x: x, y: y)
            }
            
            // Draw smooth curve using Catmull-Rom spline (matching main chart)
            drawCatmullRomSpline(path: &path, points: points, segments: 10)
        }
        .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
    
    // Catmull-Rom spline interpolation (matching main chart)
    private func drawCatmullRomSpline(path: inout Path, points: [CGPoint], segments: Int) {
        guard points.count >= 2 else { return }
        
        path.move(to: points[0])
        
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
            for j in 0..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                let point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)
                
                if j == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
    
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
}
