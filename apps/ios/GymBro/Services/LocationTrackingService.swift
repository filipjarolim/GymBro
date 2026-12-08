import CoreLocation
import Foundation
import Observation

@MainActor
@Observable
final class LocationTrackingService: NSObject {
    private let manager = CLLocationManager()
    private(set) var isTracking = false
    private(set) var isPaused = false
    private(set) var authorizationStatus: CLAuthorizationStatus
    private(set) var lastLocation: CLLocation?

    var onLocation: ((CLLocation) -> Void)?

    override init() {
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 6
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
    }

    func configure(for kind: ActivityKind) {
        switch kind {
        case .running, .walking, .cycling:
            manager.activityType = .fitness
        case .strength:
            manager.activityType = .other
        }
    }

    func requestWhenInUse() {
        manager.requestWhenInUseAuthorization()
    }

    func startTracking() {
        requestWhenInUse()
        guard CLLocationManager.locationServicesEnabled() else { return }
        isPaused = false
        isTracking = true
        manager.startUpdatingLocation()
    }

    func pauseTracking() {
        guard isTracking else { return }
        isPaused = true
        manager.stopUpdatingLocation()
    }

    func resumeTracking() {
        guard isPaused || !isTracking else { return }
        guard CLLocationManager.locationServicesEnabled() else { return }
        isPaused = false
        isTracking = true
        manager.startUpdatingLocation()
    }

    func stopTracking() {
        isTracking = false
        isPaused = false
        manager.stopUpdatingLocation()
        manager.allowsBackgroundLocationUpdates = false
    }

    func enableBackgroundUpdatesIfAuthorized() {
        guard authorizationStatus == .authorizedAlways else { return }
        manager.allowsBackgroundLocationUpdates = true
    }
}

extension LocationTrackingService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            authorizationStatus = status
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            lastLocation = location
            onLocation?(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            isTracking = false
        }
    }
}
