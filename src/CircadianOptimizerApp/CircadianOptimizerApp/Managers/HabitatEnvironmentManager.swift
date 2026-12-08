import Foundation
import Combine
import CoreLocation

// MARK: - Habitat Environment Manager
/// Provides a single source of truth for the avatar habitat scene.
/// Combines location, weather, and time-of-day state so UI layers stay lightweight.
@MainActor
final class HabitatEnvironmentManager: ObservableObject {
    @Published private(set) var snapshot: HabitatEnvironmentSnapshot

    private let locationManager: LocationManager
    private let weatherService: WeatherService
    private let timeUpdateService: TimeUpdateService

    private var cancellables: Set<AnyCancellable> = []
    private var isFetchingWeather = false
    private var lastWeatherFetchDate: Date?
    private var lastWeatherLocation: CLLocation?

    private let minimumWeatherFetchInterval: TimeInterval = 30 * 60 // 30 minutes
    private let minimumLocationDelta: CLLocationDistance = 1_000 // 1 km

    init(
        locationManager: LocationManager = .shared,
        weatherService: WeatherService = .shared,
        timeUpdateService: TimeUpdateService = .shared
    ) {
        self.locationManager = locationManager
        self.weatherService = weatherService
        self.timeUpdateService = timeUpdateService

        let now = Date()
        self.snapshot = HabitatEnvironmentSnapshot(
            currentTime: now,
            timeOfDay: HabitatTimeOfDay(date: now),
            weather: nil,
            locationSummary: locationManager.locationString,
            sunrise: locationManager.sunrise,
            sunset: locationManager.sunset
        )

        bind()
        requestInitialLocationIfNeeded()

        if let existingLocation = locationManager.location {
            Task {
                await fetchWeather(for: existingLocation, force: true)
            }
        }
    }

    // MARK: - Public API

    func refreshWeather() {
        guard let currentLocation = locationManager.location else {
            locationManager.requestLocation()
            return
        }

        Task {
            await fetchWeather(for: currentLocation, force: true)
        }
    }

    // MARK: - Bindings

    private func bind() {
        timeUpdateService.minutePublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] date in
                guard let self else { return }
                snapshot.currentTime = date
                // Recalculate timeOfDay with actual sunrise/sunset
                snapshot.timeOfDay = HabitatTimeOfDay(
                    date: date,
                    sunrise: snapshot.sunrise,
                    sunset: snapshot.sunset
                )
            }
            .store(in: &cancellables)

        locationManager.$locationString
            .receive(on: RunLoop.main)
            .sink { [weak self] summary in
                self?.snapshot.locationSummary = summary
            }
            .store(in: &cancellables)

        // Add binding for sunrise/sunset changes
        locationManager.$sunrise
            .combineLatest(locationManager.$sunset)
            .receive(on: RunLoop.main)
            .sink { [weak self] sunrise, sunset in
                guard let self else { return }
                snapshot.sunrise = sunrise
                snapshot.sunset = sunset
                // Recalculate timeOfDay when sunrise/sunset update
                snapshot.timeOfDay = HabitatTimeOfDay(
                    date: snapshot.currentTime,
                    sunrise: sunrise,
                    sunset: sunset
                )
            }
            .store(in: &cancellables)

        locationManager.$location
            .compactMap { $0 }
            .receive(on: RunLoop.main)
            .sink { [weak self] location in
                Task {
                    await self?.fetchWeather(for: location, force: false)
                }
            }
            .store(in: &cancellables)

        locationManager.$authorizationStatus
            .receive(on: RunLoop.main)
            .sink { [weak self] status in
                guard let self else { return }

                switch status {
                case .authorizedAlways, .authorizedWhenInUse:
                    locationManager.requestLocation()
                case .denied, .restricted:
                    snapshot.weatherError = "Enable location to see live sky data"
                default:
                    break
                }
            }
            .store(in: &cancellables)
    }

    private func requestInitialLocationIfNeeded() {
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.requestLocation()
        case .notDetermined:
            if CoachRedesignFlags.autoPromptLocation {
                locationManager.requestLocationPermission()
            }
        default:
            break
        }
    }

    // MARK: - Weather Fetching

    private func shouldFetchWeather(for location: CLLocation, force: Bool) -> Bool {
        if force { return true }
        if isFetchingWeather { return false }

        if let lastDate = lastWeatherFetchDate,
           Date().timeIntervalSince(lastDate) < minimumWeatherFetchInterval {
            return false
        }

        if let lastLocation = lastWeatherLocation,
           location.distance(from: lastLocation) < minimumLocationDelta {
            return false
        }

        return true
    }

    private func fetchWeather(for location: CLLocation, force: Bool) async {
        guard shouldFetchWeather(for: location, force: force) else { return }

        isFetchingWeather = true
        snapshot.isWeatherLoading = true
        snapshot.weatherError = nil

        do {
            let weather = try await weatherService.getWeatherData(for: location)
            snapshot.weather = weather
            snapshot.lastWeatherUpdate = Date()
            lastWeatherFetchDate = snapshot.lastWeatherUpdate
            lastWeatherLocation = location
            
            // Fetch sunrise/sunset from WeatherKit
            if #available(iOS 16.0, *) {
                let (sunrise, sunset) = await weatherService.getSunriseSunset(for: location, date: Date())
                snapshot.sunrise = sunrise
                snapshot.sunset = sunset
                
                // Also update LocationManager's published properties
                LocationManager.shared.sunrise = sunrise
                LocationManager.shared.sunset = sunset
                
                // Recalculate timeOfDay with actual sunrise/sunset
                snapshot.timeOfDay = HabitatTimeOfDay(
                    date: snapshot.currentTime,
                    sunrise: sunrise,
                    sunset: sunset
                )
            }
            
            // Check if fallback weather was used (indicated by lastWeatherError)
            if let lastError = weatherService.lastWeatherError {
                handleWeatherServiceError(lastError, location: location)
                // Clear the error after handling so it doesn't persist
                weatherService.lastWeatherError = nil
            } else {
                // Clear any previous errors on success with real weather
                snapshot.weatherError = nil
            }
        } catch {
            // This shouldn't happen now since WeatherService returns fallback,
            // but handle it just in case
            let errorMessage = formatWeatherError(error)
            snapshot.weatherError = errorMessage
            AppLogger.error("[HABITAT_ENV] Weather fetch failed: \(errorMessage)", category: .location)
            // Set fallback weather as last resort
            setFallbackWeather(for: location)
        }

        snapshot.isWeatherLoading = false
        isFetchingWeather = false
    }
    
    /// Handle WeatherService-specific errors with appropriate messaging and fallback
    private func handleWeatherServiceError(_ error: WeatherServiceError, location: CLLocation) {
        switch error {
        case .jwtAuthenticationFailed:
            snapshot.weatherError = "WeatherKit authentication issue. Using estimated weather."
            AppLogger.warning("[HABITAT_ENV] JWT authentication failed, using fallback weather", category: .location)
            // Set fallback weather data
            setFallbackWeather(for: location)
            
        case .configurationError:
            snapshot.weatherError = "WeatherKit not configured. Using estimated weather."
            AppLogger.warning("[HABITAT_ENV] WeatherKit configuration error, using fallback weather", category: .location)
            // Set fallback weather data
            setFallbackWeather(for: location)
            
        case .apiUnavailable:
            snapshot.weatherError = "WeatherKit unavailable. Using estimated weather."
            AppLogger.warning("[HABITAT_ENV] WeatherKit unavailable, using fallback weather", category: .location)
            // Set fallback weather data
            setFallbackWeather(for: location)
        }
    }
    
    /// Set fallback weather data when WeatherKit fails
    private func setFallbackWeather(for location: CLLocation) {
        // Generate fallback weather estimation locally
        let estimated = estimateWeatherLocally(for: location)
        snapshot.weather = estimated
        snapshot.lastWeatherUpdate = Date()
        lastWeatherFetchDate = snapshot.lastWeatherUpdate
        lastWeatherLocation = location
    }
    
    /// Local weather estimation as last resort
    private func estimateWeatherLocally(for location: CLLocation) -> WeatherData {
        let now = Date()
        let month = Calendar.current.component(.month, from: now)
        let isWinter = month >= 11 || month <= 2
        let cloudCover = isWinter ? 0.6 : 0.4
        let condition: WeatherConditionType = cloudCover < 0.5 ? .partlyCloudy : .overcast
        
        return WeatherData(
            cloudCover: cloudCover,
            condition: condition,
            isDaytime: isDaytime(for: now, location: location),
            isSnowing: false  // Local estimation doesn't detect snow
        )
    }
    
    /// Determine if it's daytime (helper method)
    private func isDaytime(for date: Date, location: CLLocation) -> Bool {
        if let sunrise = locationManager.sunrise,
           let sunset = locationManager.sunset {
            return date >= sunrise && date <= sunset
        }
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 6 && hour < 20
    }
    
    /// Format weather errors for user display
    private func formatWeatherError(_ error: Error) -> String {
        let errorString = error.localizedDescription
        
        // Check for common error patterns and provide user-friendly messages
        if errorString.contains("jwt") || errorString.contains("JWT") {
            return "Weather authentication issue. Using estimated weather."
        }
        
        if errorString.contains("entitlement") || errorString.contains("Entitlement") {
            return "WeatherKit not configured. Using estimated weather."
        }
        
        if errorString.contains("network") || errorString.contains("Network") {
            return "Network error. Using cached or estimated weather."
        }
        
        // Generic fallback
        return "Weather unavailable. Using estimated weather."
    }
}

// MARK: - Snapshot
struct HabitatEnvironmentSnapshot {
    var currentTime: Date
    var timeOfDay: HabitatTimeOfDay
    var weather: WeatherData?
    var locationSummary: String
    var lastWeatherUpdate: Date?
    var isWeatherLoading: Bool = false
    var weatherError: String?
    var sunrise: Date?
    var sunset: Date?

    var formattedWeatherDescription: String {
        if let weather {
            return weather.condition.description
        } else if let weatherError {
            return weatherError
        } else {
            return "Fetching weather..."
        }
    }
}

// MARK: - Time of Day Helpers
enum HabitatTimeOfDay: String, CaseIterable {
    case sunrise
    case morning
    case noon
    case goldenHour
    case sunset
    case night

    init(date: Date, sunrise: Date? = nil, sunset: Date? = nil) {
        // Use actual sunrise/sunset if available
        if let sunrise = sunrise, let sunset = sunset {
            let calendar = Calendar.current
            let currentHour = calendar.component(.hour, from: date)
            let currentMinute = calendar.component(.minute, from: date)
            let currentTimeInMinutes = currentHour * 60 + currentMinute
            
            let sunriseHour = calendar.component(.hour, from: sunrise)
            let sunriseMinute = calendar.component(.minute, from: sunrise)
            let sunriseTimeInMinutes = sunriseHour * 60 + sunriseMinute
            
            let sunsetHour = calendar.component(.hour, from: sunset)
            let sunsetMinute = calendar.component(.minute, from: sunset)
            let sunsetTimeInMinutes = sunsetHour * 60 + sunsetMinute
            
            // Calculate solar noon (midpoint)
            let solarNoonInMinutes = (sunriseTimeInMinutes + sunsetTimeInMinutes) / 2
            
            // Determine time of day based on actual sunrise/sunset
            if currentTimeInMinutes < sunriseTimeInMinutes - 30 {
                // Before sunrise (30 min buffer)
                self = .night
            } else if currentTimeInMinutes >= sunriseTimeInMinutes - 30 && currentTimeInMinutes < sunriseTimeInMinutes + 60 {
                // Sunrise window (30 min before to 60 min after)
                self = .sunrise
            } else if currentTimeInMinutes >= sunriseTimeInMinutes + 60 && currentTimeInMinutes < solarNoonInMinutes - 60 {
                // Morning (after sunrise window, before noon)
                self = .morning
            } else if currentTimeInMinutes >= solarNoonInMinutes - 60 && currentTimeInMinutes < solarNoonInMinutes + 60 {
                // Noon window (1 hour before/after solar noon)
                self = .noon
            } else if currentTimeInMinutes >= solarNoonInMinutes + 60 && currentTimeInMinutes < sunsetTimeInMinutes - 60 {
                // Afternoon (after noon, before golden hour)
                self = .morning // Keep as morning for now, or add afternoon case
            } else if currentTimeInMinutes >= sunsetTimeInMinutes - 60 && currentTimeInMinutes < sunsetTimeInMinutes {
                // Golden hour (60 min before sunset)
                self = .goldenHour
            } else if currentTimeInMinutes >= sunsetTimeInMinutes && currentTimeInMinutes < sunsetTimeInMinutes + 30 {
                // Sunset window
                self = .sunset
            } else {
                // After sunset
                self = .night
            }
            
            return
        }
        
        // Fallback to hour-based calculation if sunrise/sunset not available
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 5..<7:
            self = .sunrise
        case 7..<11:
            self = .morning
        case 11..<15:
            self = .noon
        case 15..<18:
            self = .goldenHour
        case 18..<20:
            self = .sunset
        default:
            self = .night
        }
    }

    var showsStars: Bool {
        self == .night
    }

    var showsSun: Bool {
        self != .night
    }
}

