import Foundation
import CoreLocation
import SwiftUI

// MARK: - Location Manager
// Handles location services, permissions, and sunrise/sunset calculations

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let locationManager = CLLocationManager()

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
        print("📍 Requesting location permission...")
        print("📍 Current authorization status: \(authorizationStatus.rawValue)")
        locationManager.requestWhenInUseAuthorization()
    }

    func requestLocation() {
        locationManager.requestLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        DispatchQueue.main.async {
            self.location = location
            print("📍 Location updated: \(location.coordinate.latitude), \(location.coordinate.longitude)")
            self.calculateSunriseSunset(for: location)
            self.getLocationString(for: location)
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        DispatchQueue.main.async {
            self.authorizationStatus = status
            print("📍 Location authorization changed to: \(status)")

            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.requestLocation()
            } else if status == .denied {
                print("📍 Location access denied")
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
                    print("📍 Location geocoded: \(city), \(country)")
                } else {
                    self?.locationString = "Location found"
                    print("📍 Geocoding failed: \(error?.localizedDescription ?? "Unknown error")")
                }
            }
        }
    }

    func forceLocationUpdate() {
        print("📍 Force requesting new location...")
        print("📍 Current authorization status: \(authorizationStatus)")

        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            print("📍 Authorization granted, requesting location...")
            locationManager.requestLocation()
        } else {
            print("📍 No authorization, requesting permission first...")
            requestLocationPermission()
        }
    }
}
