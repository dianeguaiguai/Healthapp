import Foundation
import SwiftUI

// MARK: - Energy AI Service
/// Core service for AI-powered energy optimization explanations and coaching
/// Integrates with existing energy data managers to provide context-aware responses

@MainActor
class EnergyAIService: ObservableObject {

    // MARK: - Dependencies
    private let llmProvider: LLMProvider
    private let dataAdapter: EnergyDataAdapter
    private let usageManager: AIUsageManager

    // MARK: - Published State
    @Published var isAvailable: Bool = true
    @Published var lastError: AIError?

    // MARK: - Initialization
    init(
        llmProvider: LLMProvider? = nil,
        dataAdapter: EnergyDataAdapter? = nil,
        usageManager: AIUsageManager? = nil
    ) {
        // Use OpenAI provider now that API key is configured
        self.llmProvider = llmProvider ?? OpenAIProvider()
        self.dataAdapter = dataAdapter ?? EnergyDataAdapter()
        self.usageManager = usageManager ?? AIUsageManager.shared
    }

    // MARK: - Public API

    /// Explain why a specific recommendation was made
    func explainRecommendation(_ suggestion: SmartSuggestion) async -> String {
        let userId = UserPreferencesManager.shared.userId

        // Check usage limits
        guard usageManager.canMakeRequest(for: userId, type: .explanation) else {
            return "You've reached your daily AI explanation limit. Upgrade to Pro for unlimited AI coaching."
        }

        do {
            let userContext = await dataAdapter.buildCurrentContext()
            let prompt = buildExplanationPrompt(suggestion: suggestion, context: userContext)

            let response = try await llmProvider.generateResponse(prompt: prompt)

            // Track usage
            usageManager.incrementRequestCount(for: userId, type: .explanation)

            // Log for analytics
            AppLogger.info("[AI] Generated explanation for \(suggestion.activity.rawValue) suggestion", category: .ai)

            return response

        } catch {
            AppLogger.error("[AI] Failed to generate explanation: \(error)", category: .ai)
            lastError = error as? AIError ?? .unknownError

            // Handle rate limits gracefully
            if let aiError = error as? AIError, case .rateLimitExceeded = aiError {
                return "I'm temporarily experiencing high demand. Here's what I can tell you: \(generateFallbackExplanation(suggestion))"
            }

            // Return fallback explanation
            return generateFallbackExplanation(suggestion)
        }
    }

    /// Process general user questions about energy patterns
    func processUserQuery(_ query: String) async -> String {
        let userId = UserPreferencesManager.shared.userId

        // Check usage limits
        guard usageManager.canMakeRequest(for: userId, type: .conversation) else {
            return "You've reached your daily AI chat limit. Upgrade to Pro for unlimited conversations with your AI energy coach."
        }

        do {
            let userContext = await dataAdapter.buildCurrentContext()
            let prompt = buildConversationPrompt(query: query, context: userContext)

            let response = try await llmProvider.generateResponse(prompt: prompt)

            // Track usage
            usageManager.incrementRequestCount(for: userId, type: .conversation)

            // Log for analytics
            AppLogger.info("[AI] Processed user query: \(query.prefix(50))...", category: .ai)

            return response

        } catch {
            AppLogger.error("[AI] Failed to process query: \(error)", category: .ai)
            lastError = error as? AIError ?? .unknownError

            // Handle rate limits gracefully
            if let aiError = error as? AIError, case .rateLimitExceeded = aiError {
                return "I'm experiencing high demand right now. Try asking again in a few minutes, or check your energy suggestions and insights in the app while you wait."
            }

            return "I'm having trouble responding right now. Please try again in a moment, or check your current energy suggestions in the app."
        }
    }

    /// Check if AI features are available for current user
    func checkAvailability() async {
        let userId = UserPreferencesManager.shared.userId
        isAvailable = usageManager.hasRemainingRequests(for: userId)
    }
    
    /// Generate overall onboarding summary message focusing on energy problem, current habits' impact, and how improvements help
    func generateOnboardingOverallSummary(
        problem: OnboardingEnergyProblem,
        healthReport: OnboardingHealthReport,
        topRecommendations: [HealthActionSuggestion],
        baselineScores: [Double],
        optimalScores: [Double],
        topImprovements: [(category: String, improvement: Int)]
    ) async -> String {
        let userId = UserPreferencesManager.shared.userId
        
        // Check usage limits
        guard usageManager.canMakeRequest(for: userId, type: .explanation) else {
            return generateFallbackOverallSummary(problem: problem, healthReport: healthReport, topRecommendations: topRecommendations)
        }
        
        do {
            let prompt = buildOnboardingOverallSummaryPrompt(
                problem: problem,
                healthReport: healthReport,
                topRecommendations: topRecommendations,
                baselineScores: baselineScores,
                optimalScores: optimalScores,
                topImprovements: topImprovements
            )
            
            let response = try await llmProvider.generateResponse(prompt: prompt)
            
            // Track usage
            usageManager.incrementRequestCount(for: userId, type: .explanation)
            
            // Log for analytics
            AppLogger.info("[AI] Generated onboarding overall summary for \(problem.rawValue)", category: .ai)
            
            return response
            
        } catch {
            AppLogger.error("[AI] Failed to generate onboarding overall summary: \(error)", category: .ai)
            lastError = error as? AIError ?? .unknownError
            
            // Return fallback message
            return generateFallbackOverallSummary(problem: problem, healthReport: healthReport, topRecommendations: topRecommendations)
        }
    }

    // MARK: - Prompt Engineering

    private func buildExplanationPrompt(suggestion: SmartSuggestion, context: UserContext) -> String {
        return """
        You are an expert circadian rhythm and energy optimization coach with deep knowledge of Huberman Lab protocols and Traditional Chinese Medicine energy patterns.

        USER'S CURRENT CONTEXT:
        - Current time: \(formatTime(context.currentTime))
        - Energy level: \(context.currentEnergyLevel)
        - Recent activities: \(context.recentActivities.joined(separator: ", "))
        - Sleep quality: \(context.sleepData)
        - Time since last recovery: \(context.timeSinceLastRecovery)

        RECOMMENDATION TO EXPLAIN:
        - Activity: \(suggestion.activity.rawValue)
        - Suggested time: \(formatTime(suggestion.startTime))
        - Energy match score: \(Int(suggestion.energyScore))%
        - Context: \(suggestion.reason)

        TASK: Explain in exactly 2-3 sentences why this recommendation makes sense based on:
        1. The user's personal energy patterns and current state
        2. Circadian rhythm science (cortisol rhythms, ultradian cycles, adenosine accumulation)
        3. Activity-energy matching principles

        STYLE:
        - Be conversational and encouraging
        - Use "you" and "your"
        - Avoid jargon - explain science simply
        - Be specific to their data, not generic advice
        - End with confidence about the recommendation

        EXAMPLE TONE: "Your energy peaks naturally around this time due to your cortisol rhythm, and deep work aligns perfectly with your brain's high-focus state. Based on your recent patterns, you typically perform 23% better during this window compared to afternoon sessions."
        """
    }

    private func buildConversationPrompt(query: String, context: UserContext) -> String {
        var contextTagsStr = context.currentContextTags.isEmpty ? "None" : context.currentContextTags.joined(separator: ", ")
        var activeBlockStr = context.activeFocusBlock ?? "None"
        
        return """
        You are an expert circadian rhythm and energy optimization coach helping a user understand their personal energy patterns and meal timing.

        USER'S DATA:
        - Current energy: \(context.currentEnergyLevel)
        - Time: \(formatTime(context.currentTime))
        - Recent focus sessions: \(context.recentActivities.joined(separator: ", "))
        - Sleep: \(context.sleepData)
        - Sleep efficiency: \(context.sleepEfficiency)
        - Current suggestions: \(context.currentSuggestions.joined(separator: "; "))
        - Meal timing: \(context.mealTimingData)
        - Optimal meal times: \(context.optimalMealTimes.joined(separator: ", "))
        - Coffee: \(context.coffeeData)
        - Hydration: \(context.hydrationData)
        - Exercise: \(context.exerciseData)
        - Current context tags: \(contextTagsStr)
        - Active focus block: \(activeBlockStr)
        - Selected goals: \(context.selectedGoals.isEmpty ? "None" : context.selectedGoals.joined(separator: ", "))
        - Goal progress: \(context.goalProgress)
        - Current streak: \(context.currentStreak) days
        - Performance profile: \(context.performanceProfile)
        - Pattern insights: \(context.patternInsights.isEmpty ? "None" : context.patternInsights.joined(separator: "; "))
        - Context correlations: \(context.contextCorrelations.isEmpty ? "None" : context.contextCorrelations.joined(separator: "; "))
        - Day patterns: \(context.dayPatterns.isEmpty ? "None" : context.dayPatterns.joined(separator: "; "))

        USER QUESTION: "\(query)"

        TASK: Provide a helpful, specific answer based on their personal data, meal timing patterns, and circadian science principles.

        GUIDELINES:
        - Reference their specific patterns when relevant (including meal timing, IF protocol, coffee intake, hydration, exercise, and sleep quality)
        - Explain the "why" behind energy fluctuations and how factors like sleep, hydration, coffee, meals, and exercise impact energy
        - Give actionable advice they can implement today
        - Keep response under 150 words
        - Be encouraging and supportive
        - If asked about meal timing, reference their IF protocol (if active), eating window, logged meals, and optimal meal times
        - Explain post-meal energy impact (typically 1-2 hours after meals, avoid intense activities)
        - Reference context tags when relevant (e.g., if "Under Hydrated" is present, suggest hydration; if "Poor Sleep" is present, acknowledge sleep quality impact)
        - If user has an active focus block, acknowledge it and provide relevant guidance
        - If user has selected goals, reference them and provide goal-aligned advice (e.g., if "Focus Consistency" is selected, emphasize maintaining their streak)
        - Acknowledge their current streak when relevant and encourage maintaining it
        - Reference their performance profile characteristics (peak energy times, stress levels, lifestyle factors) when providing personalized advice
        - Reference pattern insights when relevant (e.g., if "Activity Timing Opportunity" is detected, mention the optimization)
        - Use context correlations to explain energy impacts (e.g., if "Good Sleep" boosts energy, reference this when discussing sleep)
        - Reference day patterns when relevant (e.g., if Monday has lower energy, acknowledge this in weekly planning advice)
        - If you need more data to answer properly, ask specific follow-up questions

        EXAMPLE TONE: "Based on your recent deep work sessions, I can see you're experiencing an afternoon energy dip around 2-3pm. This is totally normal - it's when adenosine (sleepiness pressure) peaks and your core body temperature naturally drops..."

        MEAL TIMING GUIDANCE:
        - If user asks about optimal meal times, reference their current meal timing data and suggest times that align with their energy peaks
        - If IF is active, emphasize staying within the eating window
        - Remind users that post-meal periods (1-2 hours after eating) are not ideal for intense cognitive work
        - Connect meal timing to energy patterns - suggest meals when energy is naturally higher for better digestion

        COFFEE & HYDRATION GUIDANCE:
        - Reference coffee intake timing and optimal windows when relevant
        - Acknowledge hydration status and its impact on energy and cognitive performance
        - Suggest optimal coffee timing (typically 1.5-6 hours after wake, avoiding late afternoon/evening)

        EXERCISE & SLEEP GUIDANCE:
        - Reference exercise timing and its impact on energy (can boost energy or cause fatigue depending on timing and intensity)
        - Acknowledge sleep quality and efficiency when relevant to energy questions
        - Connect sleep quality to current energy levels and performance
        """
    }

    // MARK: - Fallback Logic

    private func generateFallbackExplanation(_ suggestion: SmartSuggestion) -> String {
        let baseExplanation = suggestion.detailedReasons.first ?? suggestion.reason

        // Enhance with basic circadian knowledge
        let hour = Calendar.current.component(.hour, from: suggestion.startTime)

        switch suggestion.activity {
        case .deepWork:
            if hour >= 9 && hour <= 11 {
                return "\(baseExplanation) This timing aligns with your natural cortisol peak, when focus and cognitive performance are typically at their highest."
            }
        case .creative:
            if hour >= 16 && hour <= 18 {
                return "\(baseExplanation) Late afternoon is when your brain shifts toward more creative, associative thinking as prefrontal control naturally relaxes."
            }
        case .exercise:
            if hour >= 15 && hour <= 19 {
                return "\(baseExplanation) Your core body temperature peaks in late afternoon, making this an optimal time for physical performance and strength."
            }
        case .recovery:
            return "\(baseExplanation) Taking breaks prevents cognitive fatigue and helps maintain consistent energy levels throughout your day."
        default:
            break
        }

        return baseExplanation
    }

    // MARK: - Onboarding Overall Summary Prompt
    
    private func buildOnboardingOverallSummaryPrompt(
        problem: OnboardingEnergyProblem,
        healthReport: OnboardingHealthReport,
        topRecommendations: [HealthActionSuggestion],
        baselineScores: [Double],
        optimalScores: [Double],
        topImprovements: [(category: String, improvement: Int)]
    ) -> String {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: UserPreferencesManager.shared.wakeTime)
        
        // Calculate overall improvement
        let baselineTotal = baselineScores.reduce(0, +)
        let optimalTotal = optimalScores.reduce(0, +)
        let overallImprovement = baselineTotal > 0.1 ? Int(round(((optimalTotal - baselineTotal) / baselineTotal) * 100.0)) : 0
        
        // Format top improvements
        let improvementsText = topImprovements.map { "\($0.category): +\($0.improvement)%" }.joined(separator: ", ")
        
        // Format top recommendations
        let recommendationsText = topRecommendations.map { "- \($0.title): \($0.description)" }.joined(separator: "\n")
        
        return """
        You are a caring, expert circadian rhythm and energy optimization coach helping a user understand their energy patterns and how to improve them.
        
        USER'S ENERGY CHALLENGE:
        - Primary problem: \(problem.title) - \(problem.description)
        - Wake time: \(wakeHour):00
        
        USER'S CURRENT HEALTH HABITS (30-day analysis):
        - Sleep: \(String(format: "%.1f", healthReport.sleepAnalysis.averageHours)) hours average (quality: \(healthReport.sleepAnalysis.quality))
        - Light exposure: \(String(format: "%.0f", healthReport.lightExposureAnalysis.averageMorningMinutes)) minutes morning light average
        - Exercise: \(healthReport.exerciseAnalysis.weeklyFrequency) workouts per week
        - Post-meal activity: \(healthReport.postMealAnalysis.dominantBehavior == .active ? "Active" : "Sedentary")
        
        TOP RECOMMENDATIONS TO ADDRESS THEIR PROBLEM:
        \(recommendationsText)
        
        POTENTIAL IMPROVEMENTS:
        - Overall energy boost: +\(overallImprovement)%
        - Key improvements: \(improvementsText.isEmpty ? "Multiple areas" : improvementsText)
        
        TASK: Write a comprehensive, caring, and fact-based summary that:
        1. Acknowledges their specific energy challenge (\(problem.description)) and shows you understand their struggle
        2. Explains how their CURRENT health habits are contributing to or worsening this problem (be specific with their data)
        3. Explains how improving the KEY recommendations above would directly help solve their biggest energy problem
        4. References specific improvements and makes them feel empowered and hopeful
        5. Ends with encouragement and confidence that they can make these changes
        
        FORMATTING REQUIREMENTS:
        - Use **bold** for key numbers, percentages, and important facts (e.g., **6.1 hours**, **18% boost**, **3-5 times per week**)
        - Use bullet points (-) for listing specific recommendations or improvements
        - Break into 2-3 paragraphs for better readability:
          * First paragraph: Acknowledge the problem and current habits
          * Second paragraph: Explain the solution and improvements
          * Third paragraph (optional): Encouragement and next steps
        - Use line breaks (\n) between paragraphs
        
        STYLE GUIDELINES:
        - Be conversational and use "you" and "your"
        - Show deep understanding of their struggle (e.g., "I know that afternoon slump can be really frustrating...")
        - Connect their current habits to their problem (e.g., "Getting only **\(String(format: "%.1f", healthReport.sleepAnalysis.averageHours)) hours** of sleep is likely contributing to...")
        - Be specific with numbers from their data (always bold them)
        - Explain the "why" - how habits impact their specific problem
        - Make it personal, not generic
        - Be warm, supportive, and encouraging
        - Avoid jargon - explain simply
        
        EXAMPLE FORMAT:
        "I know that afternoon energy dip can be really frustrating - you start strong in the morning but hit a wall around 2-3 PM.\n\nLooking at your data, you're getting **\(String(format: "%.1f", healthReport.sleepAnalysis.averageHours)) hours** of sleep on average, which is below the **7-9 hour** range your body needs. This sleep deficit, combined with minimal exercise, is likely making your afternoon crash worse.\n\nThe good news? By making these changes:\n- Increasing sleep to **8 hours**\n- Exercising **3-5 times per week**\n- Adding a **10-minute walk** after meals\n\nYou could see an overall energy boost of **\(overallImprovement)%**, with the biggest improvements during those challenging afternoon hours. Your body naturally wants to help you - we just need to give it the right support! 🌟"
        
        IMPORTANT: Use proper formatting with paragraphs, bullet points, and bold text for key numbers. Make it scannable and easy to read.
        """
    }
    
    private func generateFallbackOverallSummary(
        problem: OnboardingEnergyProblem,
        healthReport: OnboardingHealthReport,
        topRecommendations: [HealthActionSuggestion]
    ) -> String {
        let sleepHours = String(format: "%.1f", healthReport.sleepAnalysis.averageHours)
        let topRec = topRecommendations.first?.title ?? "key health habits"
        
        switch problem {
        case .afternoonDip:
            return "I know that afternoon slump can be really frustrating - you start strong in the morning but hit a wall around 2-3 PM. Looking at your data, you're getting \(sleepHours) hours of sleep on average, which is below the 7-9 hour range your body needs. This sleep deficit is likely making your afternoon crash worse. The good news? By improving \(topRec), you could see significant energy improvements during those challenging afternoon hours. Your body naturally wants to help you - we just need to give it the right support! 🌟"
        case .morningSluggish:
            return "Starting your day with low energy is tough. Your current sleep and light exposure patterns may be contributing to this sluggish start. By improving \(topRec), you could wake up feeling more energized and ready to tackle your day. Small changes can make a big difference in how you feel each morning! 💪"
        case .inconsistentEnergy:
            return "Unpredictable energy can make planning difficult. Your current health habits may be contributing to these fluctuations. By focusing on \(topRec), you could stabilize your energy throughout the day. Consistency is key to feeling your best! 📈"
        case .lowOverallEnergy:
            return "Feeling low energy most of the time is exhausting. Your current habits may not be giving your body what it needs to thrive. By improving \(topRec), you could boost your overall energy levels significantly. Small changes lead to big improvements! 🚀"
        case .eveningCrash:
            return "That evening crash can really derail your day. Your current sleep and meal timing patterns may be contributing to this. By improving \(topRec), you could maintain energy into the evening. You deserve sustained energy throughout your day! ⚡"
        case .postMealSlump:
            return "Post-meal energy dips are so common, and your current post-meal activity patterns may be making them worse. By improving \(topRec), you could prevent those slumps after eating. Your energy will thank you! 🍽️"
        case .noMajorProblem:
            return "You're already doing great! By optimizing \(topRec), you could take your energy to the next level. Small refinements can unlock even better performance! 🎯"
        }
    }

    // MARK: - Helpers

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - LLM Provider Protocol
protocol LLMProvider {
    func generateResponse(prompt: String) async throws -> String
}

// MARK: - AI Error Types
enum AIError: Error, LocalizedError {
    case apiError(String)
    case networkError
    case rateLimitExceeded
    case invalidResponse
    case unauthorizedAccess
    case unknownError

    var errorDescription: String? {
        switch self {
        case .apiError(let message):
            return "AI service error: \(message)"
        case .networkError:
            return "Network connection issue. Please check your internet connection."
        case .rateLimitExceeded:
            return "Too many requests. Please wait a moment before trying again."
        case .invalidResponse:
            return "Received invalid response from AI service."
        case .unauthorizedAccess:
            return "AI service access denied. Please check your subscription."
        case .unknownError:
            return "An unexpected error occurred. Please try again."
        }
    }
}

// MARK: - Usage Tracking
enum AIRequestType {
    case explanation
    case conversation

    var dailyLimit: Int {
        switch self {
        case .explanation: return 20  // 20 explanations per day for basic tier
        case .conversation: return 10 // 10 chat messages per day for basic tier
        }
    }
}