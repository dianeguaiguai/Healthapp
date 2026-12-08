import Foundation
import CoreLocation
import SwiftUI

// MARK: - Location Manager
// Handles location services, permissions, and sunrise/sunset calculations

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = LocationManager()
    
    let locationManager = CLLocationManager()

    @Published var location: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var sunrise: Date?
    @Published var sunset: Date?
    @Published var locationString = "Unknown location"

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyReduced
        // Don't automatically request permission on init - let user control when to request
        authorizationStatus = locationManager.authorizationStatus
    }

    func requestLocationPermission() {
        AppLogger.info("Requesting location permission...", category: .location)
        AppLogger.debug("Current authorization status: \(authorizationStatus.rawValue)", category: .location)
        locationManager.requestWhenInUseAuthorization()
    }

    func requestLocation() {
        locationManager.requestLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        DispatchQueue.main.async {
            self.location = location
            AppLogger.info("Location updated: \(location.coordinate.latitude), \(location.coordinate.longitude)", category: .location)
            self.calculateSunriseSunset(for: location)
            self.getLocationString(for: location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        AppLogger.error("Location error: \(error.localizedDescription)", category: .location)
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        DispatchQueue.main.async {
            self.authorizationStatus = status
            AppLogger.info("Location authorization changed to: \(status)", category: .location)

            // Notify PermissionManager of the status change
            PermissionManager.shared.updateLocationPermissionStatus(status)

            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.requestLocation()
            } else if status == .denied {
                AppLogger.warning("Location access denied", category: .location)
                self.locationString = "Location access denied"
            }
        }
    }

    private func calculateSunriseSunset(for location: CLLocation) {
        let calendar = Calendar.current
        let today = Date()

        let latitude = location.coordinate.latitude
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: today) ?? 1

        let sunriseHour = calculateSunriseHour(latitude: latitude, dayOfYear: dayOfYear)
        let sunsetHour = calculateSunsetHour(latitude: latitude, dayOfYear: dayOfYear)

        var sunriseComponents = calendar.dateComponents([.year, .month, .day], from: today)
        sunriseComponents.hour = Int(sunriseHour)
        sunriseComponents.minute = Int((sunriseHour - floor(sunriseHour)) * 60)

        var sunsetComponents = calendar.dateComponents([.year, .month, .day], from: today)
        sunsetComponents.hour = Int(sunsetHour)
        sunsetComponents.minute = Int((sunsetHour - floor(sunsetHour)) * 60)

        sunrise = calendar.date(from: sunriseComponents)
        sunset = calendar.date(from: sunsetComponents)
    }
    
    /// Get sunrise and sunset times for a specific date
    /// Priority: WeatherKit (most accurate) -> Fallback calculation
    func getSunriseSunset(for date: Date) async -> (sunrise: Date?, sunset: Date?) {
        guard let location = self.location else {
            AppLogger.warning("No location available for sunrise/sunset", category: .location)
            return (nil, nil)
        }
        
        // Try WeatherKit first (most accurate)
        if #available(iOS 16.0, *) {
            let weatherKitResult = await WeatherService.shared.getSunriseSunset(for: location, date: date)
            if let sunrise = weatherKitResult.sunrise, let sunset = weatherKitResult.sunset {
                // Update published properties if this is today (we're on main actor after await)
                if Calendar.current.isDateInToday(date) {
                    await MainActor.run {
                        self.sunrise = sunrise
                        self.sunset = sunset
                    }
                }
                return (sunrise, sunset)
            }
        }
        
        // Fallback to calculation method
        let calendar = Calendar.current
        let latitude = location.coordinate.latitude
        let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        
        let sunriseHour = calculateSunriseHour(latitude: latitude, dayOfYear: dayOfYear)
        let sunsetHour = calculateSunsetHour(latitude: latitude, dayOfYear: dayOfYear)
        
        var sunriseComponents = calendar.dateComponents([.year, .month, .day], from: date)
        sunriseComponents.hour = Int(sunriseHour)
        sunriseComponents.minute = Int((sunriseHour - floor(sunriseHour)) * 60)
        
        var sunsetComponents = calendar.dateComponents([.year, .month, .day], from: date)
        sunsetComponents.hour = Int(sunsetHour)
        sunsetComponents.minute = Int((sunsetHour - floor(sunsetHour)) * 60)
        
        let calculatedSunrise = calendar.date(from: sunriseComponents)
        let calculatedSunset = calendar.date(from: sunsetComponents)
        
        // Update published properties if this is today (ensure main actor)
        if Calendar.current.isDateInToday(date) {
            await MainActor.run {
                self.sunrise = calculatedSunrise
                self.sunset = calculatedSunset
            }
        }
        
        AppLogger.info("Calculated sunrise/sunset for \(date): Sunrise=\(calculatedSunrise?.description ?? "nil"), Sunset=\(calculatedSunset?.description ?? "nil")", category: .location)
        return (calculatedSunrise, calculatedSunset)
    }

    private func calculateSunriseHour(latitude: Double, dayOfYear: Int) -> Double {
        let seasonalVariation = Foundation.sin(2 * .pi * Double(dayOfYear) / 365.0) * 2.0
        let result = 6.0 - seasonalVariation - (latitude / 90.0) * 2.0
        return max(4.0, min(8.0, result))
    }

    private func calculateSunsetHour(latitude: Double, dayOfYear: Int) -> Double {
        let seasonalVariation = Foundation.sin(2 * .pi * Double(dayOfYear) / 365.0) * 2.0
        let result = 18.0 + seasonalVariation + (latitude / 90.0) * 2.0
        return max(16.0, min(22.0, result))
    }

    private func getLocationString(for location: CLLocation) {
        let geocoder = CLGeocoder()
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, error in
            DispatchQueue.main.async {
                if let placemark = placemarks?.first {
                    let city = placemark.locality ?? "Unknown"
                    let country = placemark.country ?? "Unknown"
                    self?.locationString = "\(city), \(country)"
                    AppLogger.success("Location geocoded: \(city), \(country)", category: .location)
                } else {
                    self?.locationString = "Location found"
                    AppLogger.warning("Geocoding failed: \(error?.localizedDescription ?? "Unknown error")", category: .location)
                }
            }
        }
    }

    func forceLocationUpdate() {
        AppLogger.info("Force requesting new location...", category: .location)
        AppLogger.debug("Current authorization status: \(authorizationStatus)", category: .location)

        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            AppLogger.debug("Authorization granted, requesting location...", category: .location)
            locationManager.requestLocation()
        } else if CoachRedesignFlags.autoPromptLocation {
            AppLogger.debug("No authorization, requesting permission first...", category: .location)
            requestLocationPermission()
        } else {
            AppLogger.debug("No location authorization; not prompting automatically", category: .location)
        }
    }
}
