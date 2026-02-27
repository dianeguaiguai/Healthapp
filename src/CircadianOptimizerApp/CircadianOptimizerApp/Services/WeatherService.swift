import Foundation
import CoreLocation
import WeatherKit

// MARK: - Weather Service
/// Provides weather data for light exposure estimation using Apple WeatherKit

@MainActor
class WeatherService {
    static let shared = WeatherService()
    
    private var cachedWeather: [String: CachedWeatherData] = [:]
    @available(iOS 16.0, *)
    private let weatherKitService = WeatherKit.WeatherService()
    
    /// Track the last error encountered (for diagnostic purposes)
    var lastWeatherError: WeatherServiceError?
    
    private struct CachedWeatherData {
        let weather: CachedWeatherSnapshot
        let timestamp: Date
        let location: CLLocation
        
        var isStale: Bool {
            // Cache expires after 4 hours
            Date().timeIntervalSince(timestamp) > 4 * 3600
        }
    }
    
    private init() {}
    
    /// Get weather condition for a location and date
    func getWeatherData(for location: CLLocation, date: Date = Date()) async throws -> WeatherData {
        let cacheKey = "\(location.coordinate.latitude),\(location.coordinate.longitude)"
        AppLogger.info("[WEATHER_SERVICE] 🌤️ Fetching weather for location: \(String(format: "%.4f", location.coordinate.latitude)), \(String(format: "%.4f", location.coordinate.longitude))", category: .location)
        
        // Check cache first
        if let cached = cachedWeather[cacheKey],
           !cached.isStale,
           Calendar.current.isDate(cached.timestamp, inSameDayAs: date) {
            AppLogger.info("[WEATHER_SERVICE] ✅ Using cached weather: \(cached.weather.condition.rawValue) (cloudCover: \(String(format: "%.2f", cached.weather.cloudCover)))", category: .location)
            return WeatherData(
                cloudCover: cached.weather.cloudCover,
                condition: cached.weather.condition,
                isDaytime: cached.weather.isDaytime,
                isSnowing: cached.weather.isSnowing
            )
        }
        
        AppLogger.info("[WEATHER_SERVICE] 🔄 Cache miss or stale, fetching new weather data", category: .location)
        
        do {
            let weatherData: WeatherData
            
            if #available(iOS 16.0, *) {
                let weather = try await weatherKitService.weather(for: location)
                let current = weather.currentWeather
                
                let (conditionType, isSnowing) = mapWeatherCondition(current.condition)
                weatherData = WeatherData(
                    cloudCover: current.cloudCover,
                    condition: conditionType,
                    isDaytime: current.isDaylight,
                    isSnowing: isSnowing
                )
                
                AppLogger.info("[WEATHER_SERVICE] ✅ WeatherKit fetched: \(conditionType.rawValue) (cloudCover: \(String(format: "%.2f", current.cloudCover)), isDaytime: \(current.isDaylight), isSnowing: \(isSnowing))", category: .location)
            } else {
                throw WeatherServiceError.apiUnavailable
            }
            
            cachedWeather[cacheKey] = CachedWeatherData(
                weather: CachedWeatherSnapshot(
                    cloudCover: weatherData.cloudCover,
                    condition: weatherData.condition,
                    isDaytime: weatherData.isDaytime,
                    isSnowing: weatherData.isSnowing
                ),
                timestamp: Date(),
                location: location
            )
            
            return weatherData
        } catch {
            // Detect specific JWT authentication errors for logging
            let weatherError: WeatherServiceError
            if isJWTAuthenticationError(error) {
                weatherError = .jwtAuthenticationFailed
                AppLogger.error("[WEATHER_SERVICE] 🔐 JWT Authentication failed: \(error.localizedDescription)", category: .location)
            } else if isConfigurationError(error) {
                weatherError = .configurationError
                AppLogger.error("[WEATHER_SERVICE] ⚙️ Configuration error: \(error.localizedDescription)", category: .location)
            } else {
                weatherError = .apiUnavailable
                AppLogger.error("[WEATHER_SERVICE] ❌ Failed to fetch weather: \(error.localizedDescription)", category: .location)
            }
            
            // Use enhanced fallback weather estimation
            let estimatedCondition = estimateWeatherCondition(for: location, date: date)
            let fallbackWeather = WeatherData(
                cloudCover: estimatedCondition.cloudCover,
                condition: estimatedCondition.condition,
                isDaytime: isDaytime(for: date, location: location),
                isSnowing: false  // Fallback doesn't detect snow
            )
            AppLogger.warning("[WEATHER_SERVICE] ⚠️ Using fallback weather: \(fallbackWeather.condition.rawValue) (Error: \(weatherError.localizedDescription))", category: .location)
            
            // Return fallback weather instead of throwing, so app continues to function
            // Callers can check lastWeatherError if they need to know about the issue
            lastWeatherError = weatherError
            return fallbackWeather
        }
    }
    
    /// Get sunrise and sunset times for a specific date and location using WeatherKit
    /// Returns accurate sunrise/sunset times from WeatherKit's daily forecast
    @available(iOS 16.0, *)
    func getSunriseSunset(for location: CLLocation, date: Date = Date()) async -> (sunrise: Date?, sunset: Date?) {
        do {
            let weather = try await weatherKitService.weather(for: location)
            let calendar = Calendar.current
            let targetDay = calendar.startOfDay(for: date)
            
            // Find the day in the daily forecast that matches our target date
            for dayWeather in weather.dailyForecast.forecast {
                let dayStart = calendar.startOfDay(for: dayWeather.date)
                if calendar.isDate(dayStart, inSameDayAs: targetDay) {
                    let sunrise = dayWeather.sun.sunrise
                    let sunset = dayWeather.sun.sunset
                    
                    AppLogger.info("[WEATHER_SERVICE] ☀️ WeatherKit sunrise/sunset for \(date): Sunrise=\(sunrise), Sunset=\(sunset)", category: .location)
                    return (sunrise, sunset)
                }
            }
            
            // If exact date not found, use today's forecast (first day)
            if let todayForecast = weather.dailyForecast.forecast.first {
                let sunrise = todayForecast.sun.sunrise
                let sunset = todayForecast.sun.sunset
                AppLogger.info("[WEATHER_SERVICE] ☀️ Using today's WeatherKit sunrise/sunset: Sunrise=\(sunrise), Sunset=\(sunset)", category: .location)
                return (sunrise, sunset)
            }
            
            AppLogger.warning("[WEATHER_SERVICE] ⚠️ No daily forecast available from WeatherKit", category: .location)
            return (nil, nil)
        } catch {
            AppLogger.warning("[WEATHER_SERVICE] ⚠️ Failed to get sunrise/sunset from WeatherKit: \(error.localizedDescription)", category: .location)
            return (nil, nil)
        }
    }
    
    /// Estimate weather condition using location-based heuristics
    /// This is used as a fallback when WeatherKit is unavailable or misconfigured
    private func estimateWeatherCondition(for location: CLLocation, date: Date) -> (cloudCover: Double, condition: WeatherConditionType) {
        let month = Calendar.current.component(.month, from: date)
        let hour = Calendar.current.component(.hour, from: date)
        let latitude = location.coordinate.latitude
        let longitude = location.coordinate.longitude
        
        // Determine season based on month and hemisphere
        let isNorthernHemisphere = latitude >= 0
        let isWinter: Bool
        if isNorthernHemisphere {
            isWinter = month >= 11 || month <= 2
        } else {
            isWinter = month >= 5 && month <= 8
        }
        
        // Climate zone estimation based on latitude
        let absLatitude = abs(latitude)
        let isTropical = absLatitude < 23.5 // Tropic of Cancer/Capricorn
        let isTemperate = absLatitude >= 23.5 && absLatitude < 66.5
        let isPolar = absLatitude >= 66.5
        
        // Base cloud cover by climate zone and season
        var baseCloudCover: Double
        if isTropical {
            // Tropical: generally more consistent, but rainy seasons vary
            baseCloudCover = isWinter ? 0.5 : 0.4
        } else if isTemperate {
            // Temperate: more variation by season
            baseCloudCover = isWinter ? 0.65 : 0.35
        } else {
            // Polar: generally overcast
            baseCloudCover = 0.75
        }
        
        // Adjust for time of day (clearer in morning, more clouds in afternoon)
        let timeOfDayAdjustment: Double
        if hour >= 6 && hour < 12 {
            timeOfDayAdjustment = -0.1 // Morning tends to be clearer
        } else if hour >= 12 && hour < 18 {
            timeOfDayAdjustment = 0.1 // Afternoon can have more clouds
        } else {
            timeOfDayAdjustment = 0.0 // Evening/night neutral
        }
        
        // Coastal vs inland estimation (rough heuristic: check if near major coastlines)
        // This is simplified - in production, you'd use a proper geographic database
        let isLikelyCoastal = abs(longitude) < 10 || abs(longitude) > 170 // Rough coastal indicator
        let coastalAdjustment = isLikelyCoastal ? 0.05 : 0.0 // Coastal areas slightly more cloudy
        
        // Calculate final cloud cover with small random variation
        let cloudCover = max(0.0, min(1.0, 
            baseCloudCover + timeOfDayAdjustment + coastalAdjustment + Double.random(in: -0.15...0.15)
        ))
        
        // Determine condition based on cloud cover
        let condition: WeatherConditionType
        if cloudCover < 0.25 {
            condition = .sunny
        } else if cloudCover < 0.5 {
            condition = .partlyCloudy
        } else if cloudCover < 0.75 {
            condition = .partlyCloudy // More clouds but still partly cloudy
        } else {
            condition = .overcast
        }
        
        return (cloudCover, condition)
    }
    
    /// Categorize weather condition based on cloud cover and precipitation
    private func categorizeWeatherCondition(cloudCover: Double, precipitation: Double?) -> WeatherConditionType {
        let hasPrecipitation = precipitation != nil && precipitation! > 0
        
        if hasPrecipitation {
            return .rainy
        } else if cloudCover < 0.25 {
            return .sunny
        } else if cloudCover < 0.75 {
            return .partlyCloudy
        } else {
            return .overcast
        }
    }
    
    /// Determine if it's daytime based on location and date
    private func isDaytime(for date: Date, location: CLLocation) -> Bool {
        // Use LocationManager's sunrise/sunset if available
        if let sunrise = LocationManager.shared.sunrise,
           let sunset = LocationManager.shared.sunset {
            return date >= sunrise && date <= sunset
        }
        
        // Fallback: estimate based on hour (6 AM - 8 PM)
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 6 && hour < 20
    }
    
    /// Clear stale cache entries
    func clearStaleCache() {
        cachedWeather = cachedWeather.filter { !$0.value.isStale }
    }
    
    // MARK: - Configuration Check
    
    /// Check if WeatherKit is properly configured and available
    /// Returns a configuration status that can be used to inform the user
    @available(iOS 16.0, *)
    func checkWeatherKitConfiguration() async -> WeatherKitConfigurationStatus {
        // Check if WeatherKit service can be initialized
        guard #available(iOS 16.0, *) else {
            return .unavailable(version: "iOS 16.0+ required")
        }
        
        // Try to make a test request to a known location (San Francisco)
        // This will reveal configuration issues without requiring user location
        let testLocation = CLLocation(latitude: 37.7749, longitude: -122.4194)
        
        do {
            // Attempt a minimal weather request
            let _ = try await weatherKitService.weather(for: testLocation)
            return .configured
        } catch {
            // Analyze the error to determine the issue
            if isJWTAuthenticationError(error) {
                return .misconfigured(reason: "JWT authentication failed. Please check WeatherKit configuration in Apple Developer Portal.")
            } else if isConfigurationError(error) {
                return .misconfigured(reason: "WeatherKit not properly configured. Enable WeatherKit in App ID and regenerate provisioning profiles.")
            } else {
                return .misconfigured(reason: "WeatherKit error: \(error.localizedDescription)")
            }
        }
    }
    
    /// Synchronous check for basic availability (doesn't test authentication)
    func isWeatherKitAvailable() -> Bool {
        if #available(iOS 16.0, *) {
            return true
        }
        return false
    }
    
    // MARK: - Error Detection
    
    /// Detect JWT authentication errors from WeatherKit
    private func isJWTAuthenticationError(_ error: Error) -> Bool {
        let errorString = String(describing: error)
        let errorDescription = error.localizedDescription
        
        // Check for JWT-specific error patterns
        if errorString.contains("jwt") || errorString.contains("JWT") {
            return true
        }
        
        if errorString.contains("WDSJWTAuthenticatorServiceListener") {
            return true
        }
        
        if errorString.contains("WeatherDaemon") && errorString.contains("Code=2") {
            return true
        }
        
        // Check error description for JWT-related messages
        if errorDescription.lowercased().contains("jwt") ||
           errorDescription.lowercased().contains("authentication") ||
           errorDescription.lowercased().contains("token") {
            return true
        }
        
        // Check NSError domain and code
        let nsError = error as NSError
        if nsError.domain.contains("WeatherDaemon") || nsError.domain.contains("WDSJWTAuthenticator") {
            return true
        }
        
        return false
    }
    
    /// Detect WeatherKit configuration errors
    private func isConfigurationError(_ error: Error) -> Bool {
        let errorString = String(describing: error)
        let errorDescription = error.localizedDescription
        
        // Check for configuration-related errors
        if errorString.contains("entitlement") || errorString.contains("Entitlement") {
            return true
        }
        
        if errorString.contains("provisioning") || errorString.contains("Provisioning") {
            return true
        }
        
        if errorDescription.lowercased().contains("entitlement") ||
           errorDescription.lowercased().contains("configuration") ||
           errorDescription.lowercased().contains("not configured") {
            return true
        }
        
        return false
    }

    @available(iOS 16.0, *)
    private func mapWeatherCondition(_ condition: WeatherKit.WeatherCondition) -> (condition: WeatherConditionType, isSnowing: Bool) {
        switch condition {
        case .clear, .mostlyClear, .hot, .frigid, .breezy, .windy:
            return (.sunny, false)
        case .partlyCloudy, .mostlyCloudy, .smoky, .haze:
            return (.partlyCloudy, false)
        case .cloudy, .foggy, .blowingDust:
            return (.overcast, false)
        case .snow, .flurries, .blowingSnow, .sleet, .blizzard, .hail:
            return (.overcast, true)  // Snow conditions - map to overcast but mark as snowing
        case .freezingRain:
            return (.rainy, false)  // Freezing rain is still rain, not snow
        case .drizzle, .rain, .heavyRain, .isolatedThunderstorms, .scatteredThunderstorms, .thunderstorms, .tropicalStorm, .hurricane:
            return (.rainy, false)
        @unknown default:
            return (.partlyCloudy, false)
        }
    }
}

// MARK: - Weather Data Models

struct WeatherData: Codable {
    let cloudCover: Double          // 0.0 - 1.0
    let condition: WeatherConditionType
    let isDaytime: Bool
    let isSnowing: Bool             // NEW: Track actual snow condition from WeatherKit
    
    /// Estimate lux based on weather condition
    var estimatedLux: Int {
        switch condition {
        case .sunny: return 100_000
        case .partlyCloudy: return 10_000
        case .overcast: return 1_000
        case .rainy: return 500
        }
    }
}

enum WeatherConditionType: String, Codable {
    case sunny
    case partlyCloudy
    case overcast
    case rainy
    
    var description: String {
        switch self {
        case .sunny: return "Sunny"
        case .partlyCloudy: return "Partly Cloudy"
        case .overcast: return "Overcast"
        case .rainy: return "Rainy"
        }
    }
    
    var icon: String {
        switch self {
        case .sunny: return "sun.max.fill"
        case .partlyCloudy: return "cloud.sun.fill"
        case .overcast: return "cloud.fill"
        case .rainy: return "cloud.rain.fill"
        }
    }
}

private struct CachedWeatherSnapshot {
    let cloudCover: Double
    let condition: WeatherConditionType
    let isDaytime: Bool
    let isSnowing: Bool
}

enum WeatherServiceError: Error, LocalizedError {
    case apiUnavailable
    case jwtAuthenticationFailed
    case configurationError
    
    var errorDescription: String? {
        switch self {
        case .apiUnavailable:
            return "WeatherKit is not available on this device"
        case .jwtAuthenticationFailed:
            return "WeatherKit authentication failed. Please check your app configuration in Apple Developer Portal."
        case .configurationError:
            return "WeatherKit is not properly configured. Please enable WeatherKit in your App ID and regenerate provisioning profiles."
        }
    }
}

// MARK: - Configuration Status

enum WeatherKitConfigurationStatus {
    case configured
    case unavailable(version: String)
    case misconfigured(reason: String)
    
    var isAvailable: Bool {
        if case .configured = self {
            return true
        }
        return false
    }
    
    var userMessage: String {
        switch self {
        case .configured:
            return "WeatherKit is properly configured"
        case .unavailable(let version):
            return "WeatherKit requires \(version)"
        case .misconfigured(let reason):
            return reason
        }
    }
}

