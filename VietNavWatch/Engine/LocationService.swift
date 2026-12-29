import Foundation
import Combine
import CoreLocation

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var authorization: CLAuthorizationStatus = .notDetermined
    /// Đang dẫn đường mà quá 15 giây không có vị trí mới (vào hầm, mất tín hiệu, mất quyền).
    @Published private(set) var gpsLost = false
    private var lastFixAt = Date()
    private var watchdog: Timer?

    private let manager = CLLocationManager()
    private var simTimer: Timer?
    private var simDistance = 0.0

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
#if os(iOS)
        // Mặc định iOS tự tạm dừng GPS khi đứng yên lâu, sẽ làm mất dẫn đường lúc dừng đèn đỏ.
        manager.pausesLocationUpdatesAutomatically = false
#endif
        manager.requestWhenInUseAuthorization()
    }

    /// Lấy một vị trí để tìm kiếm quanh đây.
    func requestOnce() {
        manager.requestLocation()
    }

    /// Chế độ nền "location" phải được khai báo trong Info.plist; đặt `allowsBackgroundLocationUpdates = true`
    /// khi thiếu khai báo sẽ làm app bị kết thúc, nên kiểm tra trước.
    private var backgroundLocationDeclared: Bool {
        for key in ["UIBackgroundModes", "WKBackgroundModes"] {
            if let modes = Bundle.main.object(forInfoDictionaryKey: key) as? [String], modes.contains("location") {
                return true
            }
        }
        return false
    }

    func startReal() {
        stopSimulation()
        if backgroundLocationDeclared { manager.allowsBackgroundLocationUpdates = true }
#if os(iOS)
        manager.showsBackgroundLocationIndicator = true
#endif
        manager.startUpdatingLocation()
        lastFixAt = Date()
        watchdog?.invalidate()
        watchdog = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let lost = Date().timeIntervalSince(self.lastFixAt) > 15
                if lost != self.gpsLost { self.gpsLost = lost }
            }
        }
    }

    func stopAll() {
        stopSimulation()
        watchdog?.invalidate()
        watchdog = nil
        gpsLost = false
        manager.stopUpdatingLocation()
        if backgroundLocationDeclared { manager.allowsBackgroundLocationUpdates = false }
        // Xin một vị trí mới: vị trí cuối của chuyến đi còn mang tốc độ cũ, làm khóa ô tìm kiếm và lệch điểm xuất phát.
        manager.requestLocation()
    }

    // MARK: Giả lập

    func startSimulation(path: RoutePath, speedKmh: Double = 55) {
        stopSimulation()
        manager.stopUpdatingLocation()
        simDistance = 0
        let v = speedKmh / 3.6
        simTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.simDistance = min(path.length, self.simDistance + v)
                let c = path.coordinate(atDistance: self.simDistance)
                self.location = CLLocation(coordinate: c, altitude: 0,
                                           horizontalAccuracy: 5, verticalAccuracy: 5,
                                           course: path.bearing(atDistance: self.simDistance),
                                           speed: v, timestamp: Date())
            }
        }
    }

    private func stopSimulation() {
        simTimer?.invalidate()
        simTimer = nil
    }

    // MARK: CLLocationManagerDelegate

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        Task { @MainActor in
            if self.simTimer != nil { return }      // đang chạy thử: bỏ vị trí thật
            self.lastFixAt = Date()
            self.location = l
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let st = manager.authorizationStatus
        Task { @MainActor in
            self.authorization = st
            if st == .authorizedWhenInUse || st == .authorizedAlways { self.manager.requestLocation() }
        }
    }
}
