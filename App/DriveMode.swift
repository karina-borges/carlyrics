import Combine
import CoreLocation

@MainActor
final class DriveMode: NSObject, ObservableObject, @MainActor CLLocationManagerDelegate {
    @Published private(set) var isActive = false
    @Published private(set) var issue: String?
    private var requested = false
    private lazy var manager: CLLocationManager = {
        let manager = CLLocationManager()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.distanceFilter = 1000
        manager.pausesLocationUpdatesAutomatically = false
        manager.showsBackgroundLocationIndicator = true
        return manager
    }()

    var hasLocationPermission: Bool {
        manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse
    }

    func start() {
        requested = true
        issue = nil
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            applyAuthorization()
        }
    }

    func stop() {
        requested = false
        if isActive {
            manager.stopUpdatingLocation()
            manager.allowsBackgroundLocationUpdates = false
        }
        isActive = false
        issue = nil
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        applyAuthorization()
    }

    private func applyAuthorization() {
        guard requested else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            guard !isActive else { return }
            manager.allowsBackgroundLocationUpdates = true
            manager.startUpdatingLocation()
            isActive = true
        case .denied, .restricted:
            stop()
            issue = "Drive Mode needs While Using location access. You can allow it in Settings."
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // Drive Mode only needs the session. Discard every fix.
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .denied {
            stop()
            issue = "Location is unavailable. Drive Mode stopped."
        }
    }
}
