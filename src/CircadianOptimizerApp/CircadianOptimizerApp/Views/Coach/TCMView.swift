import Foundation
import SwiftUI

struct TCMView: View {
    @ObservedObject var locationManager: LocationManager
    @ObservedObject var focusBlockManager: FocusBlockManager
    @EnvironmentObject var energyProfileManager: EnergyDataManager
    @EnvironmentObject var energyScoringEngine: EnergyScoringEngine
    @ObservedObject var healthKitManager: HealthKitManager
    let energyDisplayMode: Bool // false = TCM, true = Smart
    @State private var currentTime = Date()
    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 8) {
                    Text("TCM Organ Clock")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("Traditional Chinese Medicine energy flow")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 20)

                // Location and Sun Information
                LocationSunInfoSection(
                    currentTime: currentTime,
                    locationManager: locationManager
                )

                // Current Phase - Simplified Style
                VStack(spacing: 16) {
                    HStack {
                        Text("Current Phase")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Spacer()

                        Text("ACTIVE")
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Color.primaryRed)
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 24)

                    // Main Phase Display
                    HStack(spacing: 20) {
                        // Chinese Character Circle
                        ZStack {
                            Circle()
                                .fill(getCurrentEnergyColor())
                                .frame(width: 80, height: 80)

                            Text(getCurrentChineseCharacter())
                                .font(.largeTitle)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(getCurrentOrganName())
                                .font(.title2)
                                .fontWeight(.bold)
                                .foregroundColor(.primary)

                            Text(getCurrentTimeRange())
                                .font(.subheadline)
                                .foregroundColor(.secondary)

                            Text(getPhaseDescription())
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }

                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .background(Color.primaryRed.opacity(0.05))
                    .cornerRadius(16)
                    .padding(.horizontal, 24)
                }


                // ✅ PHASE 2: TCM Energy Clock archived - replaced with Scientific energy system
                // Note: TCM clock components moved to ARCHIVED_TCM_COMPONENTS/
                // Users now see energy data through Scientific system in Home tab
                CardView {
                    VStack {
                        Text("🔬 Scientific Energy System Active")
                            .font(.headline)
                            .foregroundColor(.blue)

                        Text("TCM energy clock archived. View real-time energy data in the Home tab.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding()
                    }
                    .padding()
                }
                    .padding(.horizontal, 24)

                // Meal Timing Guide
                VStack(alignment: .leading, spacing: 16) {
                    Text("Meal Timing Guide")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 16) {
                            MealTimingView(
                                time: getPersonalizedBreakfastTime(),
                                title: "Substantial Breakfast",
                                calories: "30-40% daily calories",
                                description: "Peak digestive fire - largest meal",
                                tcmPhase: "1 hour after waking",
                                icon: "sun.and.horizon.fill",
                                isActive: MealTimingManager.shared.isInMealWindow(.breakfast, at: currentTime)
                            )

                            Divider()

                            MealTimingView(
                                time: getPersonalizedLunchTime(),
                                title: "Moderate Lunch",
                                calories: "20-30% daily calories",
                                description: "Social connection optimal",
                                tcmPhase: "4.5 hours after breakfast",
                                icon: "heart.fill",
                                isActive: MealTimingManager.shared.isInMealWindow(.lunch, at: currentTime)
                            )

                            Divider()

                            MealTimingView(
                                time: getPersonalizedDinnerTime(),
                                title: "Light Dinner",
                                calories: "20-25% daily calories",
                                description: "Early evening transition - lightest meal",
                                tcmPhase: "4 hours before sleep",
                                icon: "moon.fill",
                                isActive: MealTimingManager.shared.isInMealWindow(.dinner, at: currentTime)
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                }

                // Sleep Data
                VStack(alignment: .leading, spacing: 16) {
                    Text("Sleep Data")
                        .font(.headline)
                        .padding(.horizontal, 24)

                    CardView {
                        VStack(spacing: 12) {
                            HStack {
                                Image(systemName: "moon.fill")
                                    .font(.title3)
                                    .foregroundColor(.blue)
                                    .frame(width: 32)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Last Night")
                                        .font(.headline)
                                        .foregroundColor(.primary)

                                    Text(formatSleepDuration(healthKitManager.lastNightSleep))
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 4) {
                                    Text(healthKitManager.sleepQuality)
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(getSleepQualityColor(healthKitManager.sleepQuality))
                                        .cornerRadius(8)

                                    if healthKitManager.sleepDebt > 0 {
                                        Text("Sleep Debt: \(formatSleepDuration(healthKitManager.sleepDebt))")
                                            .font(.caption2)
                                            .foregroundColor(.orange)
                                    }
                                }
                            }

                            if !healthKitManager.isHealthKitAvailable {
                                HStack {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(.orange)
                                    Text("HealthKit not available")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                }
                                .padding(.top, 8)
                            } else if healthKitManager.authorizationStatus == .sharingDenied {
                                HStack {
                                    Image(systemName: "lock.fill")
                                        .foregroundColor(.red)
                                    Text("HealthKit access denied")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                }
                                .padding(.top, 8)
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.bottom, 100)
        }
        .onReceive(timer) { _ in
            currentTime = Date()
        }
    }

    private func getCurrentChineseCharacter() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "腸"
        case 7..<9: return "胃"
        case 9..<11: return "脾"
        case 11..<13: return "心"
        case 13..<15: return "腸"
        case 15..<17: return "膀"
        case 17..<19: return "腎"
        case 19..<21: return "包"
        case 21..<23: return "三"
        case 23, 0: return "膽"
        case 1..<3: return "肝"
        case 3..<5: return "肺"
        default: return "時"
        }
    }

    private func getCurrentOrganName() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Large Intestine"
        case 7..<9: return "Stomach"
        case 9..<11: return "Spleen"
        case 11..<13: return "Heart"
        case 13..<15: return "Small Intestine"
        case 15..<17: return "Bladder"
        case 17..<19: return "Kidney"
        case 19..<21: return "Pericardium"
        case 21..<23: return "Triple Burner"
        case 23, 0: return "Gallbladder"
        case 1..<3: return "Liver"
        case 3..<5: return "Lung"
        default: return "Transition"
        }
    }

    private func getCurrentTimeRange() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "5 AM - 7 AM"
        case 7..<9: return "7 AM - 9 AM"
        case 9..<11: return "9 AM - 11 AM"
        case 11..<13: return "11 AM - 1 PM"
        case 13..<15: return "1 PM - 3 PM"
        case 15..<17: return "3 PM - 5 PM"
        case 17..<19: return "5 PM - 7 PM"
        case 19..<21: return "7 PM - 9 PM"
        case 21..<23: return "9 PM - 11 PM"
        case 23, 0: return "11 PM - 1 AM"
        case 1..<3: return "1 AM - 3 AM"
        case 3..<5: return "3 AM - 5 AM"
        default: return "Transition"
        }
    }

    private func getCurrentOrganPhase() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Large Intestine (大腸)"
        case 7..<9: return "Stomach (胃)"
        case 9..<11: return "Spleen (脾)"
        case 11..<13: return "Heart (心)"
        case 13..<15: return "Small Intestine (小腸)"
        case 15..<17: return "Bladder (膀胱)"
        case 17..<19: return "Kidney (腎)"
        case 19..<21: return "Pericardium (心包)"
        case 21..<23: return "Triple Burner (三焦)"
        case 23, 0: return "Gallbladder (膽)"
        case 1..<3: return "Liver (肝)"
        case 3..<5: return "Lung (肺)"
        default: return "Transition Phase"
        }
    }

    private func getPhaseDescription() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Elimination and morning preparation"
        case 7..<9: return "Digestion and nutrient absorption"
        case 9..<11: return "Mental clarity and analytical thinking"
        case 11..<13: return "Peak heart energy and social connection"
        case 13..<15: return "Nutrient processing and light activity"
        case 15..<17: return "Kidney energy and deep focus"
        case 17..<19: return "Fluid regulation and evening transition"
        case 19..<21: return "Emotional processing and circulation"
        case 21..<23: return "Metabolic regulation and wind down"
        case 23, 0: return "Decision making and planning"
        case 1..<3: return "Liver detoxification and anger processing"
        case 3..<5: return "Lung restoration and grief processing"
        default: return "Energy transition period"
        }
    }

    private func getDetailedRecommendation() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return "Focus on elimination and gentle morning preparation. Your body is in detoxification mode. Drink warm water, practice gentle stretching, and establish morning routines. Avoid heavy foods and stimulating activities."
        case 7..<9: return "Optimal time for eating your largest meal. The stomach energy is at its peak for digestion. Focus on nutrient-dense breakfast, planning your day, and light physical activity to support metabolic function."
        case 9..<11: return "Peak mental clarity and cognitive performance. This is the ideal time for deep work, problem-solving, analytical tasks, and important decision-making. Your mind is sharp and focused."
        case 11..<13: return "Heart energy peaks - perfect for social activities and emotional connections. Schedule important meetings, collaborative work, cardiovascular exercise, and interpersonal communications."
        case 13..<15: return "Light activities and gentle processing. Your body is working on nutrient absorption. Take a proper lunch break, enjoy a short walk, or consider a brief power nap if needed."
        case 15..<17: return "Excellent for focused work and detailed tasks. Kidney energy supports concentration and willpower. This is optimal for studying, data analysis, and tasks requiring sustained attention."
        case 17..<19: return "Transition to evening activities. Good time for moderate exercise, creative pursuits, and preparing for the evening. Begin to shift your energy from work to personal time."
        case 19..<21: return "Heart circulation and emotional processing time. Ideal for family activities, light socializing, creative expression, and reflection. Avoid intense physical exertion."
        case 21..<23: return "Begin sleep preparation and wind down routines. Focus on metabolic regulation - avoid heavy meals, dim lights, practice meditation or gentle yoga, and prepare your environment for rest."
        case 23, 0, 1, 2: return "Sleep, rest, and recovery. Your body is in repair mode. Maintain a dark, cool environment and avoid stimulating activities. This is crucial recovery time."
        case 3..<5: return "Deep sleep, dream phase, and restoration. Your body is regenerating and restoring. Ensure uninterrupted sleep for optimal physical and emotional cleansing."
        default: return "Rest and gentle transition between phases. Allow your body to naturally adjust its energy patterns."
        }
    }

    private func getCurrentActivities() -> [String] {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ["Hydrate", "Stretch", "Bathroom"]
        case 7..<9: return ["Breakfast", "Planning", "Light exercise"]
        case 9..<11: return ["Deep work", "Study", "Analysis"]
        case 11..<13: return ["Meetings", "Social", "Cardio"]
        case 13..<15: return ["Lunch", "Rest", "Walking"]
        case 15..<17: return ["Focus work", "Problem solving"]
        case 17..<19: return ["Exercise", "Creativity", "Prep dinner"]
        case 19..<21: return ["Family time", "Reflection", "Art"]
        case 21..<23: return ["Wind down", "Reading", "Meditation"]
        case 23, 0, 1, 2: return ["Sleep", "Rest", "Recovery"]
        case 3..<5: return ["Deep sleep", "Restoration"]
        default: return ["Rest", "Transition"]
        }
    }

    private func getOrganTimeSlots() -> [OrganTimeSlot] {
        return [
            OrganTimeSlot(hour: 5, organ: "Large Intestine", element: "Metal", emoji: "🤍"),
            OrganTimeSlot(hour: 7, organ: "Stomach", element: "Earth", emoji: "🟤"),
            OrganTimeSlot(hour: 9, organ: "Spleen", element: "Earth", emoji: "🟡"),
            OrganTimeSlot(hour: 11, organ: "Heart", element: "Fire", emoji: "❤️"),
            OrganTimeSlot(hour: 13, organ: "Small Intestine", element: "Fire", emoji: "🧡"),
            OrganTimeSlot(hour: 15, organ: "Bladder", element: "Water", emoji: "💙"),
            OrganTimeSlot(hour: 17, organ: "Kidney", element: "Water", emoji: "🖤"),
            OrganTimeSlot(hour: 19, organ: "Pericardium", element: "Fire", emoji: "💖"),
            OrganTimeSlot(hour: 21, organ: "Triple Burner", element: "Fire", emoji: "🔥"),
            OrganTimeSlot(hour: 23, organ: "Gallbladder", element: "Wood", emoji: "💚"),
            OrganTimeSlot(hour: 1, organ: "Liver", element: "Wood", emoji: "💚"),
            OrganTimeSlot(hour: 3, organ: "Lung", element: "Metal", emoji: "🤍")
        ]
    }

    private func isCurrentTimeSlot(_ hour: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        return (hour <= currentHour && currentHour < hour + 2) ||
               (hour == 23 && (currentHour == 23 || currentHour == 0))
    }

    // Get energy color for current hour to match TCM clock
    private func getCurrentEnergyColor() -> Color {
        if energyDisplayMode {
            // Smart mode - use thermal color scale based on energy score with time-based calculation for consistency with Energy Profile
            let energyScore = energyScoringEngine.getUserEnergyScore(at: currentTime)
            return getSmartEnergyColor(for: energyScore)
        } else {
            let hour = Calendar.current.component(.hour, from: currentTime)
            // TCM mode - use traditional TCM energy colors
            let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour, energyProfileManager: nil)
            switch energyLevel {
            case "High": return .red                    // Peak Energy (75-100%)
            case "Medium-High": return .orange          // High Energy (50-75%)
            case "Medium": return .yellow               // Moderate Energy - Warm-neutral
            case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
            case "Low": return .blue                    // Low Energy (0-25%)
            case "Very Low": return .blue.opacity(0.7)  // Low Energy (0-25%)
            default: return .secondary
            }
        }
    }

    private func getSmartEnergyColor(for score: Double) -> Color {
        // Thermal color scale: Red (high) -> Orange -> Yellow -> Green -> Blue (low)
        switch score {
        case 5.5...6.0: return .red
        case 4.5..<5.5: return .orange
        case 3.5..<4.5: return .yellow
        case 2.5..<3.5: return .green
        case 1.5..<2.5: return .blue
        default: return .purple
        }
    }

    private func isCurrentMealTime(_ startHour: Int, _ startMinute: Int, _ endHour: Int, _ endMinute: Int) -> Bool {
        let currentHour = Calendar.current.component(.hour, from: currentTime)
        let currentMinute = Calendar.current.component(.minute, from: currentTime)

        let currentTotalMinutes = currentHour * 60 + currentMinute
        let startTotalMinutes = startHour * 60 + startMinute
        let endTotalMinutes = endHour * 60 + endMinute

        return currentTotalMinutes >= startTotalMinutes && currentTotalMinutes <= endTotalMinutes
    }

    private func formatSleepDuration(_ duration: TimeInterval) -> String {
        return FormattingHelpers.formatSleepDuration(duration)
    }

    private func getSleepQualityColor(_ quality: String) -> Color {
        switch quality.lowercased() {
        case "excellent", "good":
            return .green
        case "fair":
            return .orange
        case "poor", "bad":
            return .red
        default:
            return .secondary
        }
    }
    
    // MARK: - Personalized Meal Timing Helpers
    
    private func getPersonalizedBreakfastTime() -> String {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let calendar = Calendar.current
        
        // Breakfast: 1 hour after wake time
        let breakfastStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.breakfastHoursAfterWake), to: wakeTime) ?? wakeTime
        let breakfastEnd = calendar.date(byAdding: .hour, value: 1, to: breakfastStart) ?? breakfastStart
        
        return FormattingHelpers.formatTimeRange(start: breakfastStart, end: breakfastEnd)
    }
    
    private func getPersonalizedLunchTime() -> String {
        let wakeTime = UserPreferencesManager.shared.wakeTime
        let calendar = Calendar.current
        
        // Breakfast: 1 hour after wake time
        let breakfastStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.breakfastHoursAfterWake), to: wakeTime) ?? wakeTime
        
        // Lunch: 4.5 hours after breakfast
        let lunchStart = calendar.date(byAdding: .hour, value: Int(MealTimingManager.lunchHoursAfterBreakfast), to: breakfastStart) ?? breakfastStart
        let lunchEnd = calendar.date(byAdding: .hour, value: 1, to: lunchStart) ?? lunchStart
        
        return FormattingHelpers.formatTimeRange(start: lunchStart, end: lunchEnd)
    }
    
    private func getPersonalizedDinnerTime() -> String {
        let sleepTime = UserPreferencesManager.shared.sleepTime
        let calendar = Calendar.current
        
        // Dinner: 4 hours before sleep time
        let dinnerEnd = calendar.date(byAdding: .hour, value: -Int(MealTimingManager.dinnerHoursBeforeSleep), to: sleepTime) ?? sleepTime
        let dinnerStart = calendar.date(byAdding: .hour, value: -1, to: dinnerEnd) ?? dinnerEnd
        
        return FormattingHelpers.formatTimeRange(start: dinnerStart, end: dinnerEnd)
    }
    
}
