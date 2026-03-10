import Foundation
import HealthKit
import CoreLocation
import CoreMotion

// MARK: - Light Exposure Estimator

/// Estimates daily light exposure from activity patterns, location data, and workout information
/// Implements zero-input light tracking through inference from available health data
class LightExposureEstimator {

    // MARK: - Dependencies
    private let healthKitManager: HealthKitManager
    private let lightLocationManager: LightLocationManager?
    private let workoutAnalyzer: WorkoutAnalyzer
    private let userPreferencesManager: UserPreferencesManager
    private let weatherService: WeatherService
    private let brightnessMonitor: ScreenBrightnessMonitor

    // MARK: - Configuration
    private struct EstimationConstants {
        static let morningWindowMinutes: Int = 120  // 2 hours after wake
        static let stepsToLightMinutesRatio: Double = 0.004  // 1 minute per 250 steps (conservative: many steps are indoors)
        static let outdoorWorkoutLightMultiplier: Double = 1.0
        static let indoorWorkoutLightMultiplier: Double = 0.3
        static let baselineConfidence: Double = 0.4
        static let maxMorningLightMinutes: Int = 120
        static let defaultWakeHour: Int = 7
    }

    init(
        healthKitManager: HealthKitManager = HealthKitManager.shared,
        lightLocationManager: LightLocationManager? = nil,
        workoutAnalyzer: WorkoutAnalyzer? = nil,
        userPreferencesManager: UserPreferencesManager = UserPreferencesManager.shared,
        weatherService: WeatherService = WeatherService.shared,
        brightnessMonitor: ScreenBrightnessMonitor = ScreenBrightnessMonitor.shared
    ) {
        self.healthKitManager = healthKitManager
        self.lightLocationManager = lightLocationManager
        self.workoutAnalyzer = workoutAnalyzer ?? WorkoutAnalyzer(healthKitManager: healthKitManager)
        self.userPreferencesManager = userPreferencesManager
        self.weatherService = weatherService
        self.brightnessMonitor = brightnessMonitor
    }

    // MARK: - Main Estimation Interface

    /// Estimate light exposure for a specific date
    func estimateLightExposure(for date: Date) async throws -> LightExposure {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        let now = Date()
        
        // ✅ FIX: Defensive check - prevent future data estimation
        let isToday = calendar.isDate(date, inSameDayAs: now)
        if isToday {
            let currentHour = calendar.component(.hour, from: now)
            if currentHour < 6 {
                let dateKey = DateFormatterCache.dateKey.string(from: dayStart)
                AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ Attempted to estimate light exposure for today (\(dateKey)) when current time is \(currentHour):00 (before wake time). This should not happen - returning 0 minutes.", category: .health)
                // Return 0 minutes instead of fallback (which has 5 min)
                let defaultWakeTime = calendar.date(bySettingHour: EstimationConstants.defaultWakeHour, minute: 0, second: 0, of: dayStart) ?? dayStart
                return LightExposure(
                    morningLightMinutes: 0,
                    morningLightIntensity: .moderate,
                    morningLightTimestamp: nil,
                    eveningLightCutoff: nil,
                    eveningScreenTime: 0,
                    naturalLightHours: 0.0,
                    artificialBrightLightMinutes: 0,
                    dataSource: .inferred,
                    confidence: 0.0,
                    calculatedAt: now
                )
            }
        }

        // Get user's wake time for this date
        let wakeTime = getUserWakeTime(for: date)
        
        // ✅ FIX: Additional check - if wake time is in the future, don't estimate
        if wakeTime > now {
            let dateKey = DateFormatterCache.dateKey.string(from: dayStart)
            AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ Wake time (\(DateFormatterCache.shortTime.string(from: wakeTime))) is in the future for date \(dateKey). Returning 0 minutes.", category: .health)
            // Return 0 minutes instead of fallback (which has 5 min)
            return LightExposure(
                morningLightMinutes: 0,
                morningLightIntensity: .moderate,
                morningLightTimestamp: nil,
                eveningLightCutoff: nil,
                eveningScreenTime: 0,
                naturalLightHours: 0.0,
                artificialBrightLightMinutes: 0,
                dataSource: .inferred,
                confidence: 0.0,
                calculatedAt: now
            )
        }
        
        let morningWindowEnd = calendar.date(byAdding: .minute, value: EstimationConstants.morningWindowMinutes, to: wakeTime) ?? wakeTime

        // Gather input data for inference
        // Pass the actual date (not dayStart) to ensure sunrise/sunset are calculated for the correct date
        let inferenceInputs = try await gatherInferenceInputs(
            date: date, // Use actual date, not dayStart
            wakeTime: wakeTime,
            morningWindowEnd: morningWindowEnd
        )

        // Get Time in Daylight data (Apple Watch sensor data)
        let timeInDaylightData = await getTimeInDaylightData(for: date, wakeTime: wakeTime, morningWindowEnd: morningWindowEnd)

        // Create light exposure estimation with enhanced scoring
        let lightExposure = try await calculateLightExposure(
            wakeTime: wakeTime,
            inferenceInputs: inferenceInputs,
            timeInDaylightData: timeInDaylightData
        )

        // Store the daily record
        await storeDailyRecord(
            date: dayStart,
            wakeTime: wakeTime,
            exposure: lightExposure,
            inputs: inferenceInputs
        )

        return lightExposure
    }

    /// Get light exposure estimates for a date range
    func estimateLightExposureRange(from startDate: Date, to endDate: Date) async throws -> [DailyLightRecord] {
        var records: [DailyLightRecord] = []
        let calendar = Calendar.current

        var currentDate = calendar.startOfDay(for: startDate)
        let endDay = calendar.startOfDay(for: endDate)

        while currentDate <= endDay {
            do {
                let exposure = try await estimateLightExposure(for: currentDate)
                let wakeTime = getUserWakeTime(for: currentDate)

                let record = DailyLightRecord(
                    id: UUID(),
                    date: currentDate,
                    wakeTime: wakeTime,
                    exposure: exposure,
                    inferenceInputs: LightInferenceInputs(
                        morningStepCount: exposure.morningLightMinutes * 10, // Rough estimate
                        morningWorkoutDetected: exposure.morningLightIntensity == .natural,
                        morningWorkoutType: exposure.morningLightIntensity == .natural ? "outdoor" : nil,
                        outdoorLocationMinutes: Int(exposure.naturalLightHours * 60),
                        screenBrightnessData: nil,
                        weatherData: nil,
                        sunriseTime: LocationManager.shared.sunrise,
                        sunsetTime: LocationManager.shared.sunset,
                        timeOfDay: .daytime
                    )
                )

                records.append(record)
            } catch {
                // Create fallback record for missing data
                let fallbackExposure = LightExposure.fallback(
                    for: currentDate,
                    wakeTime: getUserWakeTime(for: currentDate)
                )

                let record = DailyLightRecord(
                    id: UUID(),
                    date: currentDate,
                    wakeTime: getUserWakeTime(for: currentDate),
                    exposure: fallbackExposure,
                    inferenceInputs: LightInferenceInputs(
                        morningStepCount: 0,
                        morningWorkoutDetected: false,
                        morningWorkoutType: nil,
                        outdoorLocationMinutes: 0,
                        screenBrightnessData: nil,
                        weatherData: nil,
                        sunriseTime: LocationManager.shared.sunrise,
                        sunsetTime: LocationManager.shared.sunset,
                        timeOfDay: .daytime
                    )
                )

                records.append(record)
            }

            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
        }

        return records
    }

    /// Get current week's light exposure summary
    func getCurrentWeekSummary() async throws -> WeeklyLightSummary {
        let calendar = Calendar.current
        let now = Date()

        guard let weekStart = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)) else {
            throw LightEstimationError.invalidDateRange
        }

        let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart

        let dailyRecords = try await estimateLightExposureRange(from: weekStart, to: weekEnd)

        return createWeeklySummary(from: dailyRecords, weekStart: weekStart)
    }

    // MARK: - Data Gathering

    /// Gather all available data for light exposure inference
    private func gatherInferenceInputs(
        date: Date,
        wakeTime: Date,
        morningWindowEnd: Date
    ) async throws -> LightInferenceInputs {
        let wakeTimeLocal = DateFormatterCache.shortTime.string(from: wakeTime)
        let windowEndLocal = DateFormatterCache.shortTime.string(from: morningWindowEnd)
        AppLogger.info("[LIGHT_ESTIMATOR] 🔍 Gathering inference inputs - Wake: \(wakeTimeLocal) local (\(wakeTime)), Window end: \(windowEndLocal) local (\(morningWindowEnd))", category: .health)

        // Get morning step count
        let morningSteps = try await getStepCount(from: wakeTime, to: morningWindowEnd)
        AppLogger.info("[LIGHT_ESTIMATOR] 👣 Morning steps: \(morningSteps)", category: .health)

        // Check for morning workout
        let morningWorkout = try await workoutAnalyzer.getMorningWorkout(
            date: date,
            wakeTime: wakeTime,
            windowEnd: morningWindowEnd
        )
        AppLogger.info("[LIGHT_ESTIMATOR] 💪 Morning workout: \(morningWorkout != nil ? "\(morningWorkout!.type)" : "none")", category: .health)

        // Estimate outdoor location time (if location services available)
        let outdoorMinutes = await estimateOutdoorTime(from: wakeTime, to: morningWindowEnd)
        AppLogger.info("[LIGHT_ESTIMATOR] 🏞️ Outdoor minutes: \(outdoorMinutes)", category: .health)

        // Get screen brightness data
        let screenData = await brightnessMonitor.getBrightnessRecords(from: wakeTime, to: morningWindowEnd)
        let brightnessAnalysis = await brightnessMonitor.analyzeBrightnessPattern(from: wakeTime, to: morningWindowEnd)
        AppLogger.info("[LIGHT_ESTIMATOR] 📱 Screen brightness records: \(screenData.count), analysis: \(brightnessAnalysis != nil ? "available" : "none")", category: .health)

        // Get weather data (if location available)
        var weatherData: WeatherData? = nil
        if let location = LocationManager.shared.location {
            do {
                weatherData = try await weatherService.getWeatherData(for: location, date: date)
                AppLogger.info("[LIGHT_ESTIMATOR] 🌤️ Weather: \(weatherData?.condition.rawValue ?? "none") (cloudCover: \(String(format: "%.2f", weatherData?.cloudCover ?? 0)))", category: .health)
            } catch {
                AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ Failed to get weather data: \(error.localizedDescription)", category: .location)
            }
        } else {
            AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ No location available for weather data", category: .health)
        }

        // Get sunrise/sunset times for the specific date
        // Use the actual date (not dayStart at midnight) to ensure correct date is used
        let (sunriseTime, sunsetTime): (Date?, Date?)
        if let location = LocationManager.shared.location {
            // Pass the actual date to getSunriseSunset (not dayStart at midnight)
            let calculated = await LocationManager.shared.getSunriseSunset(for: date)
            sunriseTime = calculated.sunrise
            sunsetTime = calculated.sunset
            // Note: LocationManager.getSunriseSunset already updates @Published properties on main actor if date is today
            AppLogger.info("[LIGHT_ESTIMATOR] ☀️ Sunrise for \(date): \(sunriseTime?.description ?? "none"), Sunset: \(sunsetTime?.description ?? "none")", category: .health)
        } else {
            LocationManager.shared.forceLocationUpdate()
            sunriseTime = nil
            sunsetTime = nil
            AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ No location available - sunrise/sunset will use hour-based fallback", category: .health)
        }

        // Determine time of day category
        let timeOfDay = determineTimeOfDayCategory(
            currentTime: wakeTime,
            sunrise: sunriseTime,
            sunset: sunsetTime
        )
        AppLogger.info("[LIGHT_ESTIMATOR] 🕐 Time of day category: \(timeOfDay.rawValue)", category: .health)

        let inputs = LightInferenceInputs(
            morningStepCount: morningSteps,
            morningWorkoutDetected: morningWorkout != nil,
            morningWorkoutType: morningWorkout?.type,
            outdoorLocationMinutes: outdoorMinutes,
            screenBrightnessData: screenData.isEmpty ? nil : screenData,
            weatherData: weatherData,
            sunriseTime: sunriseTime,
            sunsetTime: sunsetTime,
            timeOfDay: timeOfDay
        )
        
        AppLogger.info("[LIGHT_ESTIMATOR] ✅ Inference inputs gathered - confidence: \(String(format: "%.2f", inputs.inferenceConfidence))", category: .health)
        
        return inputs
    }
    
    /// Determine time of day category for light exposure
    private func determineTimeOfDayCategory(
        currentTime: Date,
        sunrise: Date?,
        sunset: Date?
    ) -> TimeOfDayCategory {
        guard let sunrise = sunrise, let sunset = sunset else {
            // Fallback: use hour of day
            let hour = Calendar.current.component(.hour, from: currentTime)
            if hour >= 6 && hour < 10 {
                return .morningOptimal
            } else if hour >= 10 && hour < 18 {
                return .daytime
            } else if hour >= 18 && hour < 21 {
                return .eveningAvoid
            } else {
                return .night
            }
        }
        
        let hoursAfterSunrise = currentTime.timeIntervalSince(sunrise) / 3600
        let hoursBeforeSunset = sunset.timeIntervalSince(currentTime) / 3600
        
        // Allow up to 90 minutes before sunrise to count as morning optimal
        // This accounts for the 2-hour morning window extending into daylight
        if hoursAfterSunrise >= -1.5 && hoursAfterSunrise <= 2 {
            return .morningOptimal
        } else if hoursBeforeSunset >= 0 && hoursBeforeSunset <= 3 {
            return .eveningAvoid
        } else if currentTime < sunrise || currentTime > sunset {
            return .night
        } else {
            return .daytime
        }
    }

    /// Calculate solar position multiplier based on time relative to sunrise/sunset
    /// Returns a multiplier (0.0-1.0) that adjusts light intensity based on solar position
    private func calculateSolarIntensityMultiplier(
        currentTime: Date,
        sunrise: Date?,
        sunset: Date?
    ) -> Double {
        guard let sunrise = sunrise, let sunset = sunset else {
            // Fallback: use hour-based approximation
            let hour = Calendar.current.component(.hour, from: currentTime)
            if hour >= 6 && hour < 10 {
                return 0.3 // Early morning
            } else if hour >= 10 && hour < 16 {
                return 1.0 // Peak hours (solar noon typically around 12-1 PM)
            } else if hour >= 16 && hour < 19 {
                return 0.5 // Late afternoon
            } else {
                return 0.1 // Evening/night
            }
        }
        
        // Check if current time is outside daylight hours
        if currentTime < sunrise || currentTime > sunset {
            // Special handling for morning window: if within 90 mins of sunrise,
            // treat as sunrise ambient light (0.2) instead of night (0.1)
            // since the activity window likely extends into daylight
            if currentTime < sunrise && sunrise.timeIntervalSince(currentTime) < 5400 {
                return 0.2
            }
            return 0.1 // Very low after sunset or before sunrise
        }
        
        // Calculate solar noon (midpoint between sunrise and sunset)
        let solarNoon = sunrise.addingTimeInterval(sunset.timeIntervalSince(sunrise) / 2)
        let hoursFromNoon = abs(currentTime.timeIntervalSince(solarNoon)) / 3600
        
        // Calculate total daylight hours
        let totalDaylightHours = sunset.timeIntervalSince(sunrise) / 3600
        
        // Normalize distance from solar noon (0.0 = at noon, 1.0 = at sunrise/sunset)
        let normalizedDistance = min(hoursFromNoon / (totalDaylightHours / 2), 1.0)
        
        // Use a cosine curve for smooth transition: peak at noon (1.0), decreases toward sunrise/sunset
        // Cosine from 0 to π gives us 1.0 at 0 and 0.0 at π
        let multiplier = cos(normalizedDistance * .pi / 2)
        
        // Ensure minimum multiplier during daylight hours (at least 20% even at sunrise/sunset)
        // This accounts for ambient daylight even when sun is low
        return max(multiplier, 0.2)
    }

    /// Get Time in Daylight data from HealthKit (Apple Watch sensor data)
    /// Uses windowed query when possible (accurate); falls back to conservative estimate from daily totals.
    private func getTimeInDaylightData(
        for date: Date,
        wakeTime: Date,
        morningWindowEnd: Date
    ) async -> TimeInDaylightData? {
        // Check if Time in Daylight is available (iOS 17+)
        guard #available(iOS 17.0, *) else {
            AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ Time in Daylight requires iOS 17+ - falling back to inference", category: .health)
            return nil
        }

        let calendar = Calendar.current

        // PRIORITY 1: Query actual minutes in the morning window (aligns with PermissionDataAnalyzer)
        let windowedSeconds = await healthKitManager.queryTimeInDaylightForWindow(from: wakeTime, to: morningWindowEnd)
        if windowedSeconds > 0 {
            let totalSeconds: TimeInterval
            if calendar.isDateInToday(date), healthKitManager.timeInDaylightToday > 0 {
                totalSeconds = healthKitManager.timeInDaylightToday
            } else if let dailyRecord = healthKitManager.timeInDaylightThisWeek.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
                totalSeconds = dailyRecord.timeInDaylight
            } else if let dailyRecord = OnboardingDataPreloader.shared.getTimeInDaylightData().first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
                totalSeconds = dailyRecord.timeInDaylight
            } else {
                totalSeconds = windowedSeconds
            }
            AppLogger.info("[LIGHT_ESTIMATOR] ☀️ Using windowed Time in Daylight query: \(Int(windowedSeconds/60)) min in morning window", category: .health)
            return TimeInDaylightData(
                totalSeconds: totalSeconds,
                morningWindowSeconds: windowedSeconds,
                dataAvailable: true
            )
        }

        // FALLBACK: Daily aggregates only - use conservative estimate (don't assume all daylight was in morning)
        // Assume ~35% of total was in morning window, cap at 45 min to avoid over-counting
        let dailyTotal: TimeInterval?
        if calendar.isDateInToday(date), healthKitManager.timeInDaylightToday > 0 {
            dailyTotal = healthKitManager.timeInDaylightToday
        } else if let dailyRecord = healthKitManager.timeInDaylightThisWeek.first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            dailyTotal = dailyRecord.timeInDaylight
        } else if let dailyRecord = OnboardingDataPreloader.shared.getTimeInDaylightData().first(where: { calendar.isDate($0.date, inSameDayAs: date) }) {
            dailyTotal = dailyRecord.timeInDaylight
        } else {
            dailyTotal = nil
        }

        if let totalSeconds = dailyTotal, totalSeconds > 0 {
            let conservativeMorningSeconds = min(totalSeconds * 0.35, 45 * 60)  // 35% or 45 min cap
            AppLogger.info("[LIGHT_ESTIMATOR] ☀️ Using conservative estimate from daily total: \(Int(totalSeconds/60)) min total → \(Int(conservativeMorningSeconds/60)) min morning (35% or 45min cap)", category: .health)
            return TimeInDaylightData(
                totalSeconds: totalSeconds,
                morningWindowSeconds: conservativeMorningSeconds,
                dataAvailable: true
            )
        }

        AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ No Time in Daylight data found for date - falling back to inference", category: .health)
        return nil
    }

    /// Calculate light exposure with enhanced scoring using all data sources
    private func calculateLightExposure(
        wakeTime: Date,
        inferenceInputs: LightInferenceInputs,
        timeInDaylightData: TimeInDaylightData?
    ) async throws -> LightExposure {
        // PRIORITY 1: Use Apple Watch Time in Daylight data if available (highest confidence)
        if let timeInDaylight = timeInDaylightData, timeInDaylight.dataAvailable && timeInDaylight.morningWindowSeconds > 0 {
            let morningMinutes = Int(timeInDaylight.morningWindowSeconds / 60.0)
            let totalHours = timeInDaylight.totalSeconds / 3600.0
            
            AppLogger.info("[LIGHT_ESTIMATOR] ☀️ Using Apple Watch Time in Daylight data: \(morningMinutes) min in morning window, \(String(format: "%.1f", totalHours)) hours total", category: .health)
            
            // Determine intensity - Time in Daylight is always natural outdoor light
            let intensity: LightIntensity = .natural
            
            // Estimate first exposure time (assume it occurred early in the morning window)
            let firstExposureTime = wakeTime.addingTimeInterval(10 * 60) // 10 min after wake (conservative estimate)
            
            let exposure = LightExposure(
                morningLightMinutes: morningMinutes,
                morningLightIntensity: intensity,
                morningLightTimestamp: firstExposureTime,
                eveningLightCutoff: nil,
                eveningScreenTime: 0,
                naturalLightHours: totalHours,
                artificialBrightLightMinutes: 0,
                dataSource: .appleWatchSensor,
                confidence: 0.95, // High confidence for real sensor data
                calculatedAt: Date()
            )
            
            AppLogger.info("[LIGHT_ESTIMATOR] ✅ Final light exposure from Apple Watch: \(exposure.morningLightMinutes) min, intensity: \(intensity.rawValue), quality: \(exposure.qualityRating.rawValue), confidence: \(String(format: "%.2f", exposure.confidence))", category: .health)
            
            return exposure
        }
        
        // PRIORITY 2: Combine Time in Daylight with inference data (if partial data available)
        // Only proceed if we have some Time in Daylight data but not enough in morning window
        if let timeInDaylight = timeInDaylightData, timeInDaylight.dataAvailable {
            // We have total Time in Daylight but maybe not in morning window, or it's low
            // Combine with inference for better accuracy
            AppLogger.info("[LIGHT_ESTIMATOR] 🔄 Combining Time in Daylight (\(String(format: "%.1f", timeInDaylight.totalSeconds/3600.0)) hours) with inference data", category: .health)
        } else {
            // No Time in Daylight data available - use inference only
            AppLogger.info("[LIGHT_ESTIMATOR] 🔄 Using inference-based calculation (no Time in Daylight data available)", category: .health)
        }
        
        // PRIORITY 3: Fall back to inference-based calculation
        
        // Use the enhanced scoring algorithm from the implementation doc
        // Pass wakeTime as currentTime so step-based estimation can check if wake time is in morning hours
        let result = calculateCombinedLightExposure(
            outdoorActivity: inferenceInputs.morningWorkoutDetected,
            workoutDuration: inferenceInputs.morningWorkoutType != nil ? 30 : 0, // Estimate if workout detected
            brightness: inferenceInputs.screenBrightnessData?.last?.brightnessLevel ?? 0.0,
            weather: inferenceInputs.weatherData,
            timeOfDay: inferenceInputs.timeOfDay,
            steps: inferenceInputs.morningStepCount,
            outdoorMinutes: inferenceInputs.outdoorLocationMinutes,
            sunrise: inferenceInputs.sunriseTime,
            sunset: inferenceInputs.sunsetTime,
            currentTime: wakeTime // Use wake time as the reference time for morning window
        )
        
        // If we have partial Time in Daylight data, enhance the result
        var finalDuration = result.duration
        var finalNaturalHours = Double(result.duration) / 60.0
        var dataSource: LightDataSource = result.confidence == .high ? .hybrid : .inferred
        var confidence = result.confidenceScore
        
        if let timeInDaylight = timeInDaylightData, timeInDaylight.dataAvailable {
            // Enhance with Time in Daylight data
            let totalHours = timeInDaylight.totalSeconds / 3600.0
            finalNaturalHours = totalHours // Use real total hours
            
            // If morning window has Time in Daylight, use it
            if timeInDaylight.morningWindowSeconds > 0 {
                let morningMinutes = Int(timeInDaylight.morningWindowSeconds / 60.0)
                finalDuration = max(finalDuration, morningMinutes) // Use the higher value
            }
            
            dataSource = .hybrid // Combined sensor + inference
            confidence = min(0.9, confidence + 0.15) // Boost confidence when combining
            AppLogger.info("[LIGHT_ESTIMATOR] 🔄 Enhanced with Time in Daylight: duration \(finalDuration) min, total hours \(String(format: "%.1f", finalNaturalHours))", category: .health)
        }
        
        // Determine intensity based on weather and activity
        let intensity: LightIntensity
        if result.quality == .excellent || result.quality == .good {
            intensity = .natural
        } else if result.quality == .moderate {
            intensity = result.luxEstimate > 5000 ? .bright : .moderate
        } else {
            intensity = .moderate
        }
        
        // Calculate first exposure time
        let firstExposureTime: Date?
        if inferenceInputs.morningWorkoutDetected {
            firstExposureTime = wakeTime.addingTimeInterval(15 * 60) // 15 min after wake
        } else if inferenceInputs.morningStepCount > 500 {
            firstExposureTime = wakeTime.addingTimeInterval(20 * 60) // 20 min after wake
        } else {
            firstExposureTime = nil
        }
        
        let exposure = LightExposure(
            morningLightMinutes: finalDuration,
            morningLightIntensity: intensity,
            morningLightTimestamp: firstExposureTime,
            eveningLightCutoff: nil, // Would be calculated separately for evening
            eveningScreenTime: 0, // Would be calculated separately
            naturalLightHours: finalNaturalHours,
            artificialBrightLightMinutes: result.luxEstimate < 1000 ? finalDuration : 0,
            dataSource: dataSource,
            confidence: confidence,
            calculatedAt: Date()
        )
        
        AppLogger.info("[LIGHT_ESTIMATOR] ✅ Final light exposure calculated: \(exposure.morningLightMinutes) min, intensity: \(intensity.rawValue), quality: \(exposure.qualityRating.rawValue), confidence: \(String(format: "%.2f", exposure.confidence)), source: \(exposure.dataSource.rawValue)", category: .health)
        
        return exposure
    }
    
    /// Calculate combined light exposure using all data sources (from implementation doc)
    private func calculateCombinedLightExposure(
        outdoorActivity: Bool,
        workoutDuration: Int,
        brightness: Double,
        weather: WeatherData?,
        timeOfDay: TimeOfDayCategory,
        steps: Int,
        outdoorMinutes: Int,
        sunrise: Date? = nil,
        sunset: Date? = nil,
        currentTime: Date = Date()
    ) -> LightExposureResult {
        AppLogger.info("[LIGHT_ESTIMATOR] 🧮 ========== CALCULATING LIGHT EXPOSURE ==========", category: .health)
        AppLogger.info("[LIGHT_ESTIMATOR] 📊 Input Parameters:", category: .health)
        AppLogger.info("[LIGHT_ESTIMATOR]    • Outdoor Activity: \(outdoorActivity)", category: .health)
        AppLogger.info("[LIGHT_ESTIMATOR]    • Workout Duration: \(workoutDuration) min", category: .health)
        AppLogger.info("[LIGHT_ESTIMATOR]    • Screen Brightness: \(String(format: "%.2f", brightness))", category: .health)
        AppLogger.info("[LIGHT_ESTIMATOR]    • Time of Day: \(timeOfDay.rawValue)", category: .health)
        AppLogger.info("[LIGHT_ESTIMATOR]    • Steps: \(steps)", category: .health)
        AppLogger.info("[LIGHT_ESTIMATOR]    • Outdoor Minutes: \(outdoorMinutes)", category: .health)
        
        if let weather = weather {
            AppLogger.info("[LIGHT_ESTIMATOR] 🌤️ Weather Data:", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Condition: \(weather.condition.rawValue)", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Cloud Cover: \(String(format: "%.2f", weather.cloudCover))", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Estimated Lux: \(weather.estimatedLux)", category: .health)
        } else {
            AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ No weather data available", category: .health)
        }
        
        // Calculate step-based light estimate
        let stepBasedMinutes = Int(Double(steps) * EstimationConstants.stepsToLightMinutesRatio)
        AppLogger.info("[LIGHT_ESTIMATOR] 👣 Step-based estimate: \(steps) steps → \(stepBasedMinutes) min light", category: .health)
        
        // HIGH CONFIDENCE: Outdoor activity detected + daytime
        if outdoorActivity && (timeOfDay == .morningOptimal || timeOfDay == .daytime) {
            AppLogger.info("[LIGHT_ESTIMATOR] ✅ HIGH CONFIDENCE PATH: Outdoor activity detected during daytime", category: .health)
            let duration = workoutDuration > 0 ? workoutDuration : min(steps / 100, 30)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Calculated duration: \(duration) min (from workout: \(workoutDuration) min or steps: \(steps))", category: .health)
            
            if let weather = weather {
                let result: LightExposureResult
                switch weather.condition {
                case .sunny:
                    let finalDuration = max(duration, 5)
                    let baseLux = 100_000
                    let solarMultiplier = calculateSolarIntensityMultiplier(
                        currentTime: currentTime,
                        sunrise: sunrise,
                        sunset: sunset
                    )
                    let adjustedLux = Int(Double(baseLux) * solarMultiplier)
                    result = LightExposureResult(
                        occurred: true,
                        quality: .excellent,
                        confidence: .high,
                        duration: finalDuration, // Minimum 5 min
                        luxEstimate: adjustedLux,
                        circadianBenefit: finalDuration >= 5 ? .optimal : .good
                    )
                    AppLogger.info("[LIGHT_ESTIMATOR] ☀️ WEATHER FACTOR: Sunny", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Quality: excellent (weather-adjusted)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Duration: \(finalDuration) min (base: \(duration), min: 5)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Lux Estimate: \(adjustedLux) (base: \(baseLux), adjusted for solar position)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Circadian Benefit: \(result.circadianBenefit)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR] ✅ FINAL RESULT: \(result.duration) min, quality: \(result.quality.rawValue)", category: .health)
                    return result
                case .partlyCloudy:
                    let finalDuration = max(duration, 10)
                    let baseLux = 10_000
                    let solarMultiplier = calculateSolarIntensityMultiplier(
                        currentTime: currentTime,
                        sunrise: sunrise,
                        sunset: sunset
                    )
                    let adjustedLux = Int(Double(baseLux) * solarMultiplier)
                    result = LightExposureResult(
                        occurred: true,
                        quality: .good,
                        confidence: .high,
                        duration: finalDuration, // Need more time on cloudy days
                        luxEstimate: adjustedLux,
                        circadianBenefit: finalDuration >= 20 ? .optimal : .good
                    )
                    AppLogger.info("[LIGHT_ESTIMATOR] ⛅ WEATHER FACTOR: Partly Cloudy", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Quality: good (weather-adjusted, reduced lux)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Duration: \(finalDuration) min (base: \(duration), min: 10)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Lux Estimate: \(adjustedLux) (base: \(baseLux), adjusted for solar position)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR] ✅ FINAL RESULT: \(result.duration) min, quality: \(result.quality.rawValue)", category: .health)
                    return result
                case .overcast:
                    let finalDuration = max(duration, 20)
                    let baseLux = 1_000
                    let solarMultiplier = calculateSolarIntensityMultiplier(
                        currentTime: currentTime,
                        sunrise: sunrise,
                        sunset: sunset
                    )
                    let adjustedLux = Int(Double(baseLux) * solarMultiplier)
                    result = LightExposureResult(
                        occurred: true,
                        quality: .good,
                        confidence: .high,
                        duration: finalDuration, // Need even more time on overcast days
                        luxEstimate: adjustedLux,
                        circadianBenefit: finalDuration >= 20 ? .optimal : .good
                    )
                    AppLogger.info("[LIGHT_ESTIMATOR] ☁️ WEATHER FACTOR: Overcast", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Quality: good (weather-adjusted, low lux)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Duration: \(finalDuration) min (base: \(duration), min: 20)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Lux Estimate: \(adjustedLux) (base: \(baseLux), adjusted for solar position)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR] ✅ FINAL RESULT: \(result.duration) min, quality: \(result.quality.rawValue)", category: .health)
                    return result
                case .rainy:
                    let finalDuration = max(duration, 15)
                    let baseLux = 500
                    let solarMultiplier = calculateSolarIntensityMultiplier(
                        currentTime: currentTime,
                        sunrise: sunrise,
                        sunset: sunset
                    )
                    let adjustedLux = Int(Double(baseLux) * solarMultiplier)
                    result = LightExposureResult(
                        occurred: true,
                        quality: .moderate,
                        confidence: .high,
                        duration: finalDuration,
                        luxEstimate: adjustedLux,
                        circadianBenefit: .good
                    )
                    AppLogger.info("[LIGHT_ESTIMATOR] 🌧️ WEATHER FACTOR: Rainy", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Quality: moderate (weather-adjusted, very low lux)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Duration: \(finalDuration) min (base: \(duration), min: 15)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR]    • Lux Estimate: \(adjustedLux) (base: \(baseLux), adjusted for solar position)", category: .health)
                    AppLogger.info("[LIGHT_ESTIMATOR] ✅ FINAL RESULT: \(result.duration) min, quality: \(result.quality.rawValue)", category: .health)
                    return result
                }
            } else {
                // No weather data, assume moderate conditions
                let baseLux = 10_000
                let solarMultiplier = calculateSolarIntensityMultiplier(
                    currentTime: currentTime,
                    sunrise: sunrise,
                    sunset: sunset
                )
                let adjustedLux = Int(Double(baseLux) * solarMultiplier)
                let result = LightExposureResult(
                    occurred: true,
                    quality: .good,
                    confidence: .high,
                    duration: max(duration, 10),
                    luxEstimate: adjustedLux,
                    circadianBenefit: duration >= 15 ? .optimal : .good
                )
                AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ No weather data - using default: quality: good, duration: \(result.duration) min", category: .health)
                AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
                AppLogger.info("[LIGHT_ESTIMATOR]    • Lux Estimate: \(adjustedLux) (base: \(baseLux), adjusted for solar position)", category: .health)
                return result
            }
        }
        
        // MEDIUM CONFIDENCE: High brightness + daytime (no outdoor activity data)
        if brightness > 0.7 && (timeOfDay == .morningOptimal || timeOfDay == .daytime) {
            let baseLux = 5_000
            let solarMultiplier = calculateSolarIntensityMultiplier(
                currentTime: currentTime,
                sunrise: sunrise,
                sunset: sunset
            )
            let adjustedLux = Int(Double(baseLux) * solarMultiplier)
            let result = LightExposureResult(
                occurred: true,
                quality: .moderate,
                confidence: .medium,
                duration: 10, // Estimated
                luxEstimate: adjustedLux,
                circadianBenefit: .good
            )
            AppLogger.info("[LIGHT_ESTIMATOR] 📱 MEDIUM CONFIDENCE: High brightness detected - quality: moderate, duration: \(result.duration) min", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Lux Estimate: \(adjustedLux) (base: \(baseLux), adjusted for solar position)", category: .health)
            return result
        }
        
        // LOW CONFIDENCE: Moderate brightness
        if brightness > 0.5 && (timeOfDay == .morningOptimal || timeOfDay == .daytime) {
            let baseLux = 1_000
            let solarMultiplier = calculateSolarIntensityMultiplier(
                currentTime: currentTime,
                sunrise: sunrise,
                sunset: sunset
            )
            let adjustedLux = Int(Double(baseLux) * solarMultiplier)
            let result = LightExposureResult(
                occurred: true,
                quality: .moderate,
                confidence: .low,
                duration: 5, // Estimated
                luxEstimate: adjustedLux,
                circadianBenefit: .minimal
            )
            AppLogger.info("[LIGHT_ESTIMATOR] 📱 LOW CONFIDENCE: Moderate brightness - quality: moderate, duration: \(result.duration) min", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Lux Estimate: \(adjustedLux) (base: \(baseLux), adjusted for solar position)", category: .health)
            return result
        }
        
        // STEP-BASED ESTIMATION: Use step count to infer light exposure
        // Allow step-based estimation if:
        // 1. Steps > 0 AND (timeOfDay is morning/daytime OR wake time is in morning hours 6-10 AM)
        // This handles cases where timeOfDay might be incorrectly calculated for historical dates
        let wakeHour = Calendar.current.component(.hour, from: currentTime)
        let isMorningWakeTime = wakeHour >= 6 && wakeHour < 10
        let canUseStepEstimation = steps > 0 && (timeOfDay == .morningOptimal || timeOfDay == .daytime || isMorningWakeTime)
        
        if canUseStepEstimation {
            if isMorningWakeTime && timeOfDay != .morningOptimal && timeOfDay != .daytime {
                AppLogger.info("[LIGHT_ESTIMATOR] 👣 STEP-BASED PATH: Using step count (wake time is morning hours 6-10 AM, even though timeOfDay is \(timeOfDay.rawValue))", category: .health)
            } else {
            AppLogger.info("[LIGHT_ESTIMATOR] 👣 STEP-BASED PATH: Using step count to estimate light exposure", category: .health)
            }
            let calculatedStepMinutes = Int(Double(steps) * EstimationConstants.stepsToLightMinutesRatio)
            let stepBasedMinutes = min(calculatedStepMinutes, EstimationConstants.maxMorningLightMinutes)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Step-based minutes: \(stepBasedMinutes) (from \(steps) steps)", category: .health)
            
            // Adjust quality and lux based on weather and solar position
            let baseWeatherLux = weather?.estimatedLux ?? 10_000
            let solarMultiplier = calculateSolarIntensityMultiplier(
                currentTime: currentTime,
                sunrise: sunrise,
                sunset: sunset
            )
            let weatherLux = Int(Double(baseWeatherLux) * solarMultiplier)
            let quality: LightExposureQuality
            if let weather = weather {
                switch weather.condition {
                case .sunny:
                    quality = stepBasedMinutes >= 15 ? .excellent : (stepBasedMinutes >= 10 ? .good : .moderate)
                case .partlyCloudy:
                    quality = stepBasedMinutes >= 20 ? .good : (stepBasedMinutes >= 15 ? .moderate : .poor)
                case .overcast:
                    quality = stepBasedMinutes >= 30 ? .good : (stepBasedMinutes >= 20 ? .moderate : .poor)
                case .rainy:
                    quality = stepBasedMinutes >= 30 ? .moderate : .poor
                }
            } else {
                quality = stepBasedMinutes >= 15 ? .good : (stepBasedMinutes >= 10 ? .moderate : .poor)
            }
            
            let result = LightExposureResult(
                occurred: stepBasedMinutes > 0,
                quality: quality,
                confidence: .medium,
                duration: stepBasedMinutes,
                luxEstimate: weatherLux,
                circadianBenefit: stepBasedMinutes >= 20 ? .optimal : (stepBasedMinutes >= 10 ? .good : .minimal)
            )
            
            AppLogger.info("[LIGHT_ESTIMATOR]    • Weather-adjusted quality: \(quality.rawValue)", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Weather-adjusted lux: \(weatherLux) (base: \(baseWeatherLux), from weather: \(weather?.condition.rawValue ?? "none"), adjusted for solar position)", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Duration: \(result.duration) min (from steps)", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Circadian Benefit: \(result.circadianBenefit)", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR] ✅ FINAL RESULT: \(result.duration) min, quality: \(result.quality.rawValue)", category: .health)
            return result
        }
        
        // Add outdoor minutes if available
        if outdoorMinutes > 0 && (timeOfDay == .morningOptimal || timeOfDay == .daytime) {
            AppLogger.info("[LIGHT_ESTIMATOR] 🏞️ LOCATION FACTOR: Outdoor minutes detected", category: .health)
            let baseWeatherLux = weather?.estimatedLux ?? 10_000
            let solarMultiplier = calculateSolarIntensityMultiplier(
                currentTime: currentTime,
                sunrise: sunrise,
                sunset: sunset
            )
            let weatherLux = Int(Double(baseWeatherLux) * solarMultiplier)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Solar multiplier: \(String(format: "%.2f", solarMultiplier))", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Weather-adjusted lux: \(weatherLux) (base: \(baseWeatherLux), from weather: \(weather?.condition.rawValue ?? "none"), adjusted for solar position)", category: .health)
            let quality: LightExposureQuality = outdoorMinutes >= 20 ? .excellent : (outdoorMinutes >= 15 ? .good : .moderate)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Quality: \(quality.rawValue) (based on \(outdoorMinutes) min outdoor time)", category: .health)
            let result = LightExposureResult(
                occurred: true,
                quality: quality,
                confidence: .high,
                duration: outdoorMinutes,
                luxEstimate: weatherLux,
                circadianBenefit: outdoorMinutes >= 20 ? .optimal : (outdoorMinutes >= 10 ? .good : .minimal)
            )
            AppLogger.info("[LIGHT_ESTIMATOR]    • Duration: \(result.duration) min (from location data)", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR]    • Circadian Benefit: \(result.circadianBenefit)", category: .health)
            AppLogger.info("[LIGHT_ESTIMATOR] ✅ FINAL RESULT: \(result.duration) min, quality: \(result.quality.rawValue)", category: .health)
            return result
        }
        
        // Fallback: minimal exposure
        AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ FALLBACK: No light exposure detected - insufficient data", category: .health)
        return LightExposureResult(
            occurred: false,
            quality: .insufficient,
            confidence: .low,
            duration: 0,
            luxEstimate: 0,
            circadianBenefit: .minimal
        )
    }
    
    /// Estimate outdoor time from location data (if available)
    private func estimateOutdoorTime(from startTime: Date, to endTime: Date) async -> Int {
        guard let lightLocationManager = lightLocationManager else {
            return 0
        }

        // This would implement location-based outdoor time estimation
        // For now, return 0 as location services are optional
        return await lightLocationManager.getOutdoorTime(from: startTime, to: endTime)
    }

    /// Create workout data from inference inputs
    private func createWorkoutData(from inputs: LightInferenceInputs) -> WorkoutData? {
        guard inputs.morningWorkoutDetected,
              let workoutType = inputs.morningWorkoutType else {
            return nil
        }

        // Estimate workout duration from step count and type
        let estimatedDuration: TimeInterval
        switch workoutType.lowercased() {
        case "walking":
            estimatedDuration = min(Double(inputs.morningStepCount) * 0.6, 3600) // 0.6 seconds per step, max 1 hour
        case "running":
            estimatedDuration = min(Double(inputs.morningStepCount) * 0.3, 3600) // 0.3 seconds per step
        case "cycling":
            estimatedDuration = min(Double(inputs.outdoorLocationMinutes) * 60, 3600) // Based on outdoor time
        default:
            estimatedDuration = 1800 // 30 minutes default
        }

        return WorkoutData(
            startTime: Date().addingTimeInterval(-estimatedDuration), // Estimate start time
            duration: estimatedDuration,
            type: workoutType,
            isOutdoor: inputs.outdoorLocationMinutes > 0
        )
    }

    // MARK: - Helper Methods

    /// Get step count for a time period with priority chain:
    /// Priority 1: HealthKit step count (primary source)
    /// Priority 2: CoreMotion activity detection (walking/running)
    /// Priority 3: CMPedometer step count (iPhone native fallback)
    func getStepCount(from startTime: Date, to endTime: Date) async throws -> Int {
        // PRIORITY 1: Try HealthKit step count first (primary source)
        var healthKitSteps: Int = 0
        var healthKitError: Error?
        do {
            healthKitSteps = try await getStepCountFromHealthKit(from: startTime, to: endTime)
            if healthKitSteps > 0 {
                AppLogger.info("[LIGHT_ESTIMATOR] ✅ Using HealthKit step count: \(healthKitSteps) steps", category: .health)
                return healthKitSteps
            } else {
                AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ HealthKit returned 0 steps (no data) - trying fallbacks", category: .health)
            }
        } catch {
            healthKitError = error
            AppLogger.warning("[LIGHT_ESTIMATOR] HealthKit step count failed: \(error.localizedDescription) - trying fallback", category: .health)
        }
        
        // PRIORITY 2: Try CoreMotion activity detection (iPhone native, no HealthKit needed)
        AppLogger.info("[LIGHT_ESTIMATOR] 🔄 Attempting CoreMotion step count detection...", category: .health)
        if let coreMotionSteps = await getStepCountFromCoreMotion(from: startTime, to: endTime) {
            if coreMotionSteps > 0 {
                AppLogger.info("[LIGHT_ESTIMATOR] ✅ Using CoreMotion step count: \(coreMotionSteps) steps", category: .health)
                return coreMotionSteps
            } else {
                AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ CoreMotion returned 0 steps - trying next fallback", category: .health)
            }
        } else {
            AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ CoreMotion not available or returned nil - trying next fallback", category: .health)
        }
        
        // PRIORITY 3: Fall back to CMPedometer (iPhone native, no HealthKit needed)
        AppLogger.info("[LIGHT_ESTIMATOR] 🔄 Attempting CMPedometer step count detection...", category: .health)
        if let pedometerSteps = await getStepCountFromPedometer(from: startTime, to: endTime) {
            if pedometerSteps > 0 {
                AppLogger.info("[LIGHT_ESTIMATOR] ✅ Using CMPedometer step count: \(pedometerSteps) steps", category: .health)
                return pedometerSteps
            } else {
                AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ CMPedometer returned 0 steps", category: .health)
            }
        } else {
            AppLogger.info("[LIGHT_ESTIMATOR] ⚠️ CMPedometer not available or returned nil", category: .health)
        }
        
        // Final fallback: minimal estimate
        AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ All step count sources failed or returned 0 - using minimal estimate", category: .health)
        let duration = endTime.timeIntervalSince(startTime) / 3600 // hours
        let fallbackSteps = Int(duration * 100) // Conservative fallback: 100 steps per hour
        AppLogger.info("[LIGHT_ESTIMATOR] 📊 Fallback estimate: \(fallbackSteps) steps for \(String(format: "%.2f", duration)) hours", category: .health)
        return fallbackSteps
    }

    /// Get step count using CoreMotion activity detection
    /// Detects walking/running activity and estimates steps
    private func getStepCountFromCoreMotion(from startTime: Date, to endTime: Date) async -> Int? {
        guard CMMotionActivityManager.isActivityAvailable() else {
            AppLogger.info("[LIGHT_ESTIMATOR] CoreMotion activity not available", category: .health)
            return nil
        }
        
        let activityManager = CMMotionActivityManager()
        
        return await withCheckedContinuation { continuation in
            // Query activity data for the time range
            activityManager.queryActivityStarting(from: startTime, to: endTime, to: .main) { activities, error in
                if let error = error {
                    AppLogger.warning("[LIGHT_ESTIMATOR] CoreMotion query error: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let activities = activities, !activities.isEmpty else {
                    AppLogger.info("[LIGHT_ESTIMATOR] No CoreMotion activity data found", category: .health)
                    continuation.resume(returning: nil)
                    return
                }
                
                // Calculate total duration of walking/running activities
                var totalWalkingRunningDuration: TimeInterval = 0
                var totalConfidence: Double = 0
                var activityCount = 0
                
                // Activities are returned in chronological order
                // Each activity has a startDate, and we can calculate duration between consecutive activities
                for (index, activity) in activities.enumerated() {
                    if activity.walking || activity.running {
                        activityCount += 1
                        totalConfidence += Double(activity.confidence.rawValue)
                        
                        // Calculate duration: from this activity's start to the next activity's start (or endTime)
                        let activityStart = activity.startDate
                        let activityEnd: Date
                        
                        if index < activities.count - 1 {
                            // Next activity starts when this one ends
                            activityEnd = activities[index + 1].startDate
                        } else {
                            // Last activity: use the query end time
                            activityEnd = endTime
                        }
                        
                        let duration = activityEnd.timeIntervalSince(activityStart)
                        totalWalkingRunningDuration += max(0, duration) // Ensure non-negative
                    }
                }
                
                if activityCount > 0 && totalWalkingRunningDuration > 0 {
                    // Convert duration to minutes
                    let walkingRunningMinutes = totalWalkingRunningDuration / 60.0
                    
                    // Estimate steps: ~100 steps per minute walking, ~150 steps per minute running
                    let averageConfidence = totalConfidence / Double(activityCount)
                    let averageStepsPerMinute = averageConfidence > 0.7 ? 120 : 100
                    let estimatedSteps = Int(walkingRunningMinutes * Double(averageStepsPerMinute))
                    
                    AppLogger.info("[LIGHT_ESTIMATOR] CoreMotion detected \(activityCount) walking/running activities (\(String(format: "%.1f", walkingRunningMinutes)) min) → estimated \(estimatedSteps) steps", category: .health)
                    continuation.resume(returning: estimatedSteps)
                } else {
                    AppLogger.info("[LIGHT_ESTIMATOR] CoreMotion found activities but no walking/running detected", category: .health)
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Get step count using CMPedometer (iPhone native)
    private func getStepCountFromPedometer(from startTime: Date, to endTime: Date) async -> Int? {
        guard CMPedometer.isStepCountingAvailable() else {
            AppLogger.info("[LIGHT_ESTIMATOR] CMPedometer not available", category: .health)
            return nil
        }
        
        // Check authorization status (iOS 11+)
        if #available(iOS 11.0, *) {
            let authStatus = CMPedometer.authorizationStatus()
            if authStatus == .denied || authStatus == .restricted {
                AppLogger.info("[LIGHT_ESTIMATOR] CMPedometer authorization denied or restricted", category: .health)
                return nil
            }
        }
        
        let pedometer = CMPedometer()
        
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(from: startTime, to: endTime) { data, error in
                if let error = error {
                    AppLogger.warning("[LIGHT_ESTIMATOR] CMPedometer query error: \(error.localizedDescription)", category: .health)
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let data = data, let steps = data.numberOfSteps as? Int else {
                    AppLogger.info("[LIGHT_ESTIMATOR] No CMPedometer data found", category: .health)
                    continuation.resume(returning: nil)
                    return
                }
                
                AppLogger.info("[LIGHT_ESTIMATOR] CMPedometer found \(steps) steps", category: .health)
                continuation.resume(returning: steps)
            }
        }
    }

    /// Get step count from HealthKit (fallback)
    private func getStepCountFromHealthKit(from startTime: Date, to endTime: Date) async throws -> Int {
        guard let stepCountType = HKQuantityType.quantityType(forIdentifier: .stepCount) else {
            AppLogger.warning("[LIGHT_ESTIMATOR] Step count type not available", category: .health)
            // Fallback to minimal estimate
            let duration = endTime.timeIntervalSince(startTime) / 3600 // hours
            return Int(duration * 100) // Conservative fallback: 100 steps per hour
        }
        
        // Note: HealthKit authorization status is unreliable for read-only data
        // Similar to sleep data, we attempt the query regardless of status
        // and handle errors gracefully
        let authStatus = healthKitManager.authorizationStatus(for: stepCountType)
        AppLogger.info("[LIGHT_ESTIMATOR] HealthKit step count authorization status: \(authStatus.rawValue), attempting query anyway", category: .health)
        
        return await withCheckedContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(
                withStart: startTime,
                end: endTime,
                options: .strictStartDate
            )
            
            let startLocal = DateFormatterCache.shortTime.string(from: startTime)
            let endLocal = DateFormatterCache.shortTime.string(from: endTime)
            AppLogger.info("[LIGHT_ESTIMATOR] Querying HealthKit step count from \(startLocal) to \(endLocal) local time", category: .health)
            
            let query = HKStatisticsQuery(
                quantityType: stepCountType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error = error {
                    AppLogger.error("[LIGHT_ESTIMATOR] ❌ Error querying HealthKit step count: \(error.localizedDescription)", category: .health)
                    // Fallback on error
                    let duration = endTime.timeIntervalSince(startTime) / 3600
                    let fallbackSteps = Int(duration * 100)
                    AppLogger.info("[LIGHT_ESTIMATOR] Using fallback: \(fallbackSteps) steps", category: .health)
                    continuation.resume(returning: fallbackSteps)
                    return
                }
                
                guard let result = result else {
                    AppLogger.warning("[LIGHT_ESTIMATOR] HealthKit step count query returned nil result", category: .health)
                    let duration = endTime.timeIntervalSince(startTime) / 3600
                    continuation.resume(returning: Int(duration * 100))
                    return
                }
                
                guard let sumQuantity = result.sumQuantity() else {
                    let startLocal = DateFormatterCache.shortTime.string(from: startTime)
                    let endLocal = DateFormatterCache.shortTime.string(from: endTime)
                    AppLogger.info("[LIGHT_ESTIMATOR] No HealthKit step count data found for time range (\(startLocal) to \(endLocal)) - this may indicate data not synced yet or no steps recorded", category: .health)
                    continuation.resume(returning: 0)
                    return
                }
                
                let steps = sumQuantity.doubleValue(for: HKUnit.count())
                let stepCount = Int(steps)
                
                let startLocal = DateFormatterCache.shortTime.string(from: startTime)
                let endLocal = DateFormatterCache.shortTime.string(from: endTime)
                AppLogger.info("[LIGHT_ESTIMATOR] ✅ Found \(stepCount) steps from HealthKit between \(startLocal) and \(endLocal) local time", category: .health)
                continuation.resume(returning: stepCount)
            }
            
            healthKitManager.executeQuery(query)
        }
    }

    /// Get user's wake time for a specific date
    private func getUserWakeTime(for date: Date) -> Date {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        
        // Format date key for lookup
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = calendar.timeZone
        let dateKey = formatter.string(from: dayStart)
        
        // Priority 0: Check onboarding wake time map first (if available)
        // This ensures onboarding light exposure analysis uses actual wake times from HealthKit
        let preloader = OnboardingDataPreloader.shared
        let onboardingWakeTimeMap = preloader.getWakeTimeMap()
        if let wakeTime = onboardingWakeTimeMap[dateKey] {
            let wakeHour = calendar.component(.hour, from: wakeTime)
            let wakeMinute = calendar.component(.minute, from: wakeTime)
            AppLogger.info("[LIGHT_ESTIMATOR] ⏰ Using onboarding wake time for \(dateKey): \(String(format: "%02d:%02d", wakeHour, wakeMinute)) (from HealthKit sleep data)", category: .health)
            return wakeTime
        } else if !onboardingWakeTimeMap.isEmpty {
            // Wake time map exists but doesn't have this date - log for debugging
            AppLogger.debug("[LIGHT_ESTIMATOR] ⚠️ Wake time map has \(onboardingWakeTimeMap.count) entries but no entry for \(dateKey) - will use fallback", category: .health)
        }
        
        // ✅ FIX: Use HealthKitManager's getWakeTimeForDate which has proper priority logic
        // This ensures we use actual HealthKit wake time when available, not template times
        // Priority order (from getWakeTimeForDate):
        // 1. todayWakeTime (actual HealthKit data)
        // 2. dailySleepData (HealthKit data from last 7 days)
        // 3. Manual sleep entry
        // 4. User preferences (fallback)
        let wakeTime = healthKitManager.getWakeTimeForDate(date)
        
        // Log which source was used (check in priority order)
        if calendar.isDateInToday(date) {
            // Check if it's from todayWakeTime (highest priority - actual HealthKit)
            if healthKitManager.hasTodaysWakeTime, 
               let healthKitWakeTime = healthKitManager.todayWakeTime,
               calendar.isDate(healthKitWakeTime, inSameDayAs: date),
               abs(wakeTime.timeIntervalSince(healthKitWakeTime)) < 60 {
                AppLogger.info("[LIGHT_ESTIMATOR] ⏰ Using HealthKit wake time: \(DateFormatterCache.shortTime.string(from: wakeTime))", category: .health)
            } else {
                // Check if it's from dailySleepData
                let today = calendar.startOfDay(for: Date())
                if let todayRecord = healthKitManager.dailySleepData.first(where: { calendar.isDate($0.date, inSameDayAs: today) }),
                   let recordWakeTime = todayRecord.wakeTime,
                   abs(wakeTime.timeIntervalSince(recordWakeTime)) < 60 {
                    AppLogger.info("[LIGHT_ESTIMATOR] ⏰ Using HealthKit daily sleep data wake time: \(DateFormatterCache.shortTime.string(from: wakeTime))", category: .health)
                } else {
                    // Must be from user preferences or manual entry
                    AppLogger.info("[LIGHT_ESTIMATOR] ⏰ Using user preference/manual wake time: \(DateFormatterCache.shortTime.string(from: wakeTime))", category: .health)
                }
            }
        } else {
            AppLogger.info("[LIGHT_ESTIMATOR] ⏰ Using wake time for date: \(DateFormatterCache.shortTime.string(from: wakeTime))", category: .health)
        }
        
        return wakeTime
    }

    /// Store daily light record for future analysis
    private func storeDailyRecord(
        date: Date,
        wakeTime: Date,
        exposure: LightExposure,
        inputs: LightInferenceInputs
    ) async {
        let record = DailyLightRecord(
            id: UUID(),
            date: date,
            wakeTime: wakeTime,
            exposure: exposure,
            inferenceInputs: inputs
        )

        // Store to LightExposureStorageManager
        do {
            try await LightExposureStorageManager.shared.storeRecord(record)
            AppLogger.debug("[LIGHT_ESTIMATOR] 💾 Stored light exposure record for \(date)", category: .health)
        } catch {
            AppLogger.warning("[LIGHT_ESTIMATOR] ⚠️ Failed to store light exposure record: \(error.localizedDescription)", category: .health)
        }
    }

    /// Create weekly summary from daily records
    private func createWeeklySummary(
        from dailyRecords: [DailyLightRecord],
        weekStart: Date
    ) -> WeeklyLightSummary {

        let validRecords = dailyRecords.filter { $0.exposure.confidence >= 0.3 }

        // Median is more robust than mean when one outlier day (e.g. a long weekend walk) would
        // otherwise dominate a week of near-zero weekday readings.
        let averageMorningMinutes: Double
        if validRecords.isEmpty {
            averageMorningMinutes = 0.0
        } else {
            let sorted = validRecords.map { $0.exposure.morningLightMinutes }.sorted()
            let mid = sorted.count / 2
            averageMorningMinutes = sorted.count % 2 == 0
                ? Double(sorted[mid - 1] + sorted[mid]) / 2.0
                : Double(sorted[mid])
        }

        let averageNaturalHours = validRecords.isEmpty ? 0.0 :
            validRecords.reduce(0) { $0 + $1.exposure.naturalLightHours } / Double(validRecords.count)

        let trend = validRecords.calculateTrend()

        let bestDay = validRecords.max { $0.exposure.morningLightMinutes < $1.exposure.morningLightMinutes }?.date
        let worstDay = validRecords.min { $0.exposure.morningLightMinutes < $1.exposure.morningLightMinutes }?.date

        let daysWithGoodExposure = validRecords.filter { $0.exposure.morningLightMinutes >= 15 }.count

        return WeeklyLightSummary(
            weekStartDate: weekStart,
            dailyRecords: dailyRecords,
            averageMorningMinutes: averageMorningMinutes,
            averageNaturalLightHours: averageNaturalHours,
            trend: trend,
            bestDay: bestDay,
            worstDay: worstDay,
            daysWithGoodExposure: daysWithGoodExposure
        )
    }
}

// MARK: - Extensions

extension LightExposureEstimator {
    /// Generate light exposure insights for the current week
    func generateWeeklyInsights() async throws -> [LightExposureInsight] {
        let weeklySummary = try await getCurrentWeekSummary()
        var insights: [LightExposureInsight] = []

        // Positive insights for good performance
        if weeklySummary.averageMorningMinutes >= 20 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Excellent Light Exposure!",
                description: "You're averaging \(String(format: "%.0f", weeklySummary.averageMorningMinutes)) minutes of morning light this week.",
                actionText: nil,
                priority: 5
            ))
        }

        // Improvement opportunities
        if weeklySummary.averageMorningMinutes < 10 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Boost Your Morning Light",
                description: "You're only getting \(String(format: "%.0f", weeklySummary.averageMorningMinutes)) minutes of morning light. Aim for 20+ minutes daily.",
                actionText: "Try a 15-minute morning walk",
                priority: 1
            ))
        }

        // Trend-based insights
        switch weeklySummary.trend {
        case .improving:
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Light Exposure Improving!",
                description: "Your morning light exposure is trending upward. Keep it up!",
                actionText: nil,
                priority: 4
            ))
        case .declining:
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .warning,
                title: "Light Exposure Declining",
                description: "Your morning light exposure has been decreasing this week.",
                actionText: "Get back to your morning light routine",
                priority: 2
            ))
        case .insufficient:
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Light Exposure Too Low",
                description: "Consistent morning light exposure is crucial for energy and sleep.",
                actionText: "Start with just 10 minutes outside each morning",
                priority: 1
            ))
        case .stable:
            if weeklySummary.averageMorningMinutes >= 15 {
                insights.append(LightExposureInsight(
                    id: UUID(),
                    type: .positive,
                    title: "Consistent Light Habits!",
                    description: "You're maintaining steady morning light exposure.",
                    actionText: nil,
                    priority: 4
                ))
            }
        }

        // Consistency insights
        if weeklySummary.daysWithGoodExposure == weeklySummary.dailyRecords.count {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .positive,
                title: "Perfect Light Consistency!",
                description: "You got 15+ minutes of morning light every day this week!",
                actionText: nil,
                priority: 5
            ))
        } else if weeklySummary.daysWithGoodExposure == 0 {
            insights.append(LightExposureInsight(
                id: UUID(),
                type: .improvement,
                title: "Build Morning Light Habit",
                description: "No days this week met the 15+ minute morning light target.",
                actionText: "Start tomorrow with a 10-minute outdoor routine",
                priority: 1
            ))
        }

        return insights.sorted { $0.priority < $1.priority }
    }
}

// MARK: - Supporting Services

/// Analyzes workout data for light exposure inference
class WorkoutAnalyzer {
    private let healthKitManager: HealthKitManager
    
    init(healthKitManager: HealthKitManager = HealthKitManager.shared) {
        self.healthKitManager = healthKitManager
    }
    
    func getMorningWorkout(date: Date, wakeTime: Date, windowEnd: Date) async throws -> WorkoutData? {
        guard let workoutType = HKObjectType.workoutType() as? HKSampleType else {
            AppLogger.warning("[WORKOUT_ANALYZER] Workout type not available", category: .health)
            return nil
        }
        
        // Check authorization
        let authStatus = healthKitManager.authorizationStatus(for: workoutType)
        guard authStatus == .sharingAuthorized else {
            AppLogger.info("[WORKOUT_ANALYZER] Workout data not authorized (status: \(authStatus.rawValue))", category: .health)
            return nil
        }
        
        return await withCheckedContinuation { continuation in
            let predicate = HKQuery.predicateForSamples(
                withStart: wakeTime,
                end: windowEnd,
                options: .strictStartDate
            )
            
            let sortDescriptor = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
            
            let query = HKSampleQuery(
                sampleType: workoutType,
                predicate: predicate,
                limit: 1, // Only need the first workout in the window
                sortDescriptors: [sortDescriptor]
            ) { _, samples, error in
                if let error = error {
                    AppLogger.error("[WORKOUT_ANALYZER] Error querying workouts: \(error)", category: .health)
                    continuation.resume(returning: nil)
                    return
                }
                
                guard let workout = samples?.first as? HKWorkout else {
                    // No workout found in the window
                    continuation.resume(returning: nil)
                    return
                }
                
                // Convert workout activity type to string
                let workoutTypeName = self.getWorkoutTypeName(workout.workoutActivityType)
                
                // Determine if workout is likely outdoor
                let outdoorActivityTypes: [HKWorkoutActivityType] = [.running, .walking, .cycling, .hiking]
                let isLikelyOutdoor = outdoorActivityTypes.contains(workout.workoutActivityType)
                
                let workoutData = WorkoutData(
                    startTime: workout.startDate,
                    duration: workout.duration,
                    type: workoutTypeName,
                    isOutdoor: isLikelyOutdoor
                )
                
                AppLogger.info("[WORKOUT_ANALYZER] Found morning workout: \(workoutTypeName) at \(workout.startDate)", category: .health)
                continuation.resume(returning: workoutData)
            }
            
            healthKitManager.executeQuery(query)
        }
    }
    
    /// Convert HKWorkoutActivityType to string name
    private func getWorkoutTypeName(_ activityType: HKWorkoutActivityType) -> String {
        switch activityType {
        case .running: return "Running"
        case .walking: return "Walking"
        case .cycling: return "Cycling"
        case .swimming: return "Swimming"
        case .hiking: return "Hiking"
        case .yoga: return "Yoga"
        case .functionalStrengthTraining: return "Strength Training"
        case .coreTraining: return "Core Training"
        case .flexibility: return "Stretching"
        case .mindAndBody: return "Mind & Body"
        case .dance: return "Dance"
        case .other: return "Workout"
        default: return "Exercise"
        }
    }
}

/// Location manager for outdoor time estimation (optional)
protocol LightLocationManager {
    func getOutdoorTime(from startTime: Date, to endTime: Date) async -> Int
}

// MARK: - Light Exposure Calculation Result

private struct LightExposureResult {
    let occurred: Bool
    let quality: LightExposureQuality
    let confidence: LightExposureConfidence
    let duration: Int
    let luxEstimate: Int
    let circadianBenefit: CircadianBenefit
    
    var confidenceScore: Double {
        switch confidence {
        case .high: return 0.9
        case .medium: return 0.6
        case .low: return 0.4
        }
    }
}

private enum LightExposureConfidence {
    case high
    case medium
    case low
}

private enum CircadianBenefit {
    case optimal
    case good
    case minimal
    case negative
}

// MARK: - Time in Daylight Data Structure

/// Time in Daylight data from Apple Watch sensor
private struct TimeInDaylightData {
    let totalSeconds: TimeInterval      // Total seconds spent in daylight today
    let morningWindowSeconds: TimeInterval // Seconds in the morning window (wake to morningWindowEnd)
    let dataAvailable: Bool              // Whether data is available
    
    var totalMinutes: Int {
        return Int(totalSeconds / 60.0)
    }
    
    var morningWindowMinutes: Int {
        return Int(morningWindowSeconds / 60.0)
    }
}

// MARK: - Error Types

enum LightEstimationError: Error {
    case invalidDateRange
    case healthKitUnavailable
    case insufficientData

    var localizedDescription: String {
        switch self {
        case .invalidDateRange:
            return "Invalid date range provided"
        case .healthKitUnavailable:
            return "HealthKit data unavailable"
        case .insufficientData:
            return "Insufficient data for light exposure estimation"
        }
    }
}