import Foundation

// MARK: - Pillar Score Calculator
func calculatePillarScores(healthData: HealthData, currentTime: Date) -> PillarScores {
    let metabolic = calculateMetabolicScore(healthData: healthData, currentTime: currentTime)
    let circadian = calculateCircadianScore(healthData: healthData, currentTime: currentTime)
    let neural = calculateNeuralScore(healthData: healthData, currentTime: currentTime)
    
    return PillarScores(metabolic: metabolic, circadian: circadian, neural: neural)
}

// MARK: - Metabolic Pillar
private func calculateMetabolicScore(healthData: HealthData, currentTime: Date) -> Double {
    var score = 0.0
    let hour = Calendar.current.component(.hour, from: currentTime)
    
    // Meal timing (40 points)
    let mealCount = healthData.meals.filter { $0 > 0 }.count
    let hasMorningMeal = healthData.meals[6...10].contains(where: { $0 > 0 })
    let hasLunchMeal = healthData.meals[11...14].contains(where: { $0 > 0 })
    let hasEveningMeal = healthData.meals[17...20].contains(where: { $0 > 0 })
    
    if hasMorningMeal { score += 15 }
    if hasLunchMeal { score += 15 }
    if hasEveningMeal { score += 10 }
    
    // Meal count penalty
    if mealCount < 2 && hour > 14 {
        score -= 20
    }
    
    // Hydration (30 points)
    let waterCount = healthData.water.reduce(0, +)
    let waterScore = min(Double(waterCount) / 8.0 * 30, 30)
    score += waterScore
    
    // Exercise (30 points)
    let exerciseCount = healthData.exercise.filter { $0 > 0 }.count
    let exerciseScore = min(Double(exerciseCount) * 15, 30)
    score += exerciseScore
    
    return max(0, min(100, score))
}

// MARK: - Circadian Pillar
private func calculateCircadianScore(healthData: HealthData, currentTime: Date) -> Double {
    var score = 0.0
    let hour = Calendar.current.component(.hour, from: currentTime)
    
    // Sleep quality (50 points)
    if let sleepDuration = healthData.sleepDuration {
        if sleepDuration >= 7 && sleepDuration <= 9 {
            score += 50
        } else if sleepDuration >= 6 && sleepDuration <= 10 {
            score += 35
        } else if sleepDuration >= 5 {
            score += 20
        }
    } else {
        // No sleep data yet
        if hour < 12 {
            score += 30 // Give benefit of doubt in morning
        }
    }
    
    // Light exposure (30 points)
    let morningLight = healthData.light[6...11].reduce(0, +)
    let afternoonLight = healthData.light[14...18].reduce(0, +)
    
    if morningLight > 0 {
        score += 20
    }
    if afternoonLight > 0 {
        score += 10
    }
    
    // Meal timing for circadian (20 points)
    let lateMeal = healthData.meals[21...23].reduce(0, +)
    if lateMeal == 0 {
        score += 20
    } else {
        score += 10
    }
    
    return max(0, min(100, score))
}

// MARK: - Neural Pillar
private func calculateNeuralScore(healthData: HealthData, currentTime: Date) -> Double {
    var score = 50.0 // Base score
    let hour = Calendar.current.component(.hour, from: currentTime)
    
    // Coffee timing (25 points)
    let morningCoffee = healthData.coffee[7...11].reduce(0, +)
    let afternoonCoffee = healthData.coffee[14...16].reduce(0, +)
    let lateCoffee = healthData.coffee[17...23].reduce(0, +)
    
    if morningCoffee > 0 && morningCoffee <= 2 {
        score += 15
    }
    if afternoonCoffee > 0 && afternoonCoffee <= 1 {
        score += 10
    }
    if lateCoffee > 0 {
        score -= 20 // Penalty for late coffee
    }
    
    // Recovery practices (25 points)
    let recoveryCount = healthData.recovery.filter { $0 > 0 }.count
    let recoveryScore = min(Double(recoveryCount) * 12.5, 25)
    score += recoveryScore
    
    // Water for brain function (bonus points)
    let waterCount = healthData.water.reduce(0, +)
    if waterCount >= 6 {
        score += 10
    }
    
    // Exercise for neuroplasticity (bonus points)
    let exerciseCount = healthData.exercise.filter { $0 > 0 }.count
    if exerciseCount > 0 {
        score += 15
    }
    
    return max(0, min(100, score))
}

// MARK: - Avatar Logic
func getAvatarMood(healthData: HealthData, currentTime: Date) -> AvatarMood {
    let hour = Calendar.current.component(.hour, from: currentTime)
    let waterToday = healthData.water.reduce(0, +)
    let mealsToday = healthData.meals.filter { $0 > 0 }.count
    
    if healthData.isSleeping {
        return .neutral
    }
    
    if waterToday < 4 && hour > 12 {
        return .thirsty
    }
    
    if mealsToday == 0 && hour > 12 {
        return .hungry
    }
    
    if waterToday >= 8 && mealsToday >= 3 {
        return .happy
    }
    
    if waterToday < 2 && mealsToday < 2 && hour > 15 {
        return .sad
    }
    
    return .neutral
}

func getAvatarMessage(healthData: HealthData, currentTime: Date, mood: AvatarMood) -> String {
    if healthData.isSleeping {
        return "Zzz... I'm sleeping peacefully! 😴"
    }
    
    switch mood {
    case .thirsty:
        return "I'm thirsty! I need more water! 💧"
    case .hungry:
        return "I'm hungry! When are we eating? 🍽️"
    case .happy:
        return "Feeling great! We're staying healthy! 💪"
    case .sad:
        return "I'm not feeling my best... Let's drink some water! 😢"
    case .neutral:
        let hour = Calendar.current.component(.hour, from: currentTime)
        if hour < 12 {
            return "Good morning! Let's start our healthy day! ☀️"
        } else if hour < 18 {
            return "Let's keep up with our healthy habits! 🌟"
        } else {
            return "Evening time! Don't forget to wind down! 🌙"
        }
    }
}
