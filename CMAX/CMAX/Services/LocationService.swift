@preconcurrency import CoreLocation
import SwiftUI
import UIKit

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private var wantsFix = false
    private var generation = 0

    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined
    @Published private(set) var resolved: WeatherLocation?
    @Published private(set) var deviceCoordinate: CLLocationCoordinate2D?
    @Published private(set) var message: String?
    @Published private(set) var locating = false
    @Published private(set) var fixRevision = 0

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        authorization = manager.authorizationStatus
    }

    func requestOnce() {
        guard !locating else { return }
        generation += 1
        wantsFix = true
        message = nil
        authorization = manager.authorizationStatus
        switch authorization {
        case .notDetermined:
            locating = true
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            locating = true
            manager.requestLocation()
        case .denied, .restricted:
            wantsFix = false
            locating = false
            message = "Location access is off. Search for a city or allow access in Settings."
        @unknown default:
            wantsFix = false
            locating = false
            message = "Location access is unavailable."
        }
    }

    func cancel() {
        generation += 1
        wantsFix = false
        locating = false
        manager.stopUpdatingLocation()
        geocoder.cancelGeocode()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        guard wantsFix else { return }
        switch authorization {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            locating = false
            wantsFix = false
            message = "Location access is off. Search for a city or allow access in Settings."
        default: break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard wantsFix, let location = locations.last, location.horizontalAccuracy >= 0 else { return }
        wantsFix = false
        deviceCoordinate = location.coordinate
        let coordinate = location.coordinate
        let requestedGeneration = generation
        Task {
            let placemark = try? await self.geocoder.reverseGeocodeLocation(location).first
            guard self.generation == requestedGeneration else { return }
            let name = placemark?.locality ?? placemark?.administrativeArea ?? "Current location"
            let region = [placemark?.administrativeArea, placemark?.country]
                .compactMap { $0 }.joined(separator: ", ")
            self.resolved = WeatherLocation(
                id: String(format: "gps-%.2f-%.2f", coordinate.latitude, coordinate.longitude),
                name: name, region: region,
                latitude: coordinate.latitude, longitude: coordinate.longitude
            )
            self.locating = false
            self.fixRevision += 1
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard wantsFix else { return }
        wantsFix = false
        locating = false
        message = "Location could not be determined. You can search for a city instead."
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

