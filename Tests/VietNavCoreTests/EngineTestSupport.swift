import XCTest
import CoreLocation
@testable import VietNavCore

// Đối tượng giả để chạy NavigationEngine và WarningEngine trong `swift test`: giọng nói, cài đặt, nguồn dữ liệu và luật
// đều là bản giả, vị trí do test tự tạo. Không dùng mạng, AVAudioSession hay UserDefaults.

/// Giọng nói giả: ghi lại mọi lần đọc và rung. `busy = true` giả lập "đang đọc dở / đang nhường lời rẽ".
@MainActor
final class FakeVoice: VoiceOutput {
    var busy = false
    /// Bản thật bận ngay sau khi bắt đầu đọc một câu: bật cờ này để giả lập (lời rẽ làm cảnh báo cùng nhịp phải chờ).
    var speakMakesBusy = false
    var canSpeak = true
    private(set) var spoken: [String] = []
    private(set) var alerts: [(text: String, important: Bool)] = []
    private(set) var haptics: [HapticPattern] = []
    private(set) var stopCount = 0

    func speak(_ text: String, interrupt: Bool) {
        spoken.append(text)
        if speakMakesBusy { busy = true }
    }

    func speakAlert(_ text: String, important: Bool) -> Bool {
        if busy { return false }
        alerts.append((text: text, important: important))
        return true
    }

    func markTurnPrompt() {}
    func haptic(_ p: HapticPattern) { haptics.append(p) }
    func stopSpeaking() { stopCount += 1 }
}

struct FakeRouting: RoutingProvider {
    let name = "Fake"
    var result: Result<[NavRoute], Error> = .failure(RoutingError.noRoute)

    func routes(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
                vehicle: VehicleType, options: RouteOptions) async throws -> [NavRoute] {
        try result.get()
    }
}

@MainActor
final class FakeSettings: EngineSettings {
    var vehicle: VehicleType = .motorcycle
    var truckCargoKg = 5000
    var truckGrossKg = 5000
    var autoReroute = false          // tắt để test không sinh tác vụ kiểm tra đường nhanh hơn
    var simulate = false
    var speedTolerance = 5
    var restrictionsEnabled = true
    var showUnverified = true
    var speakUnverified = false
    var vietmapAvailable = false
    var disabledGroups = Set<HazardGroup>()
    var routing: RoutingProvider = FakeRouting()

    var routeOptions: RouteOptions { RouteOptions(avoidTolls: false, avoidHighways: false, truckCargoKg: truckCargoKg) }
    func isEnabled(_ group: HazardGroup) -> Bool { !disabledGroups.contains(group) }
    func routingProvider() -> RoutingProvider { routing }
}

/// Dữ liệu OSM giả: trả về ngay `elements`, hoặc báo lỗi mạng khi `fail`.
struct FakeHazardData: HazardDataSource {
    var elements: [OverpassElement] = []
    var fail = false

    func fetch(along points: [CLLocationCoordinate2D], includeRestrictions: Bool,
               roadNamePattern: String?) async throws -> OverpassResult {
        if fail { throw URLError(.notConnectedToInternet) }
        return OverpassResult(elements: elements, dataTime: nil)
    }
}

@MainActor
final class FakeRules: RuleSource {
    var rules: [RestrictionRule] = []
}

/// Bộ đối tượng giả đã nối với hai engine thật.
@MainActor
final class EngineRig {
    let settings = FakeSettings()
    let voice = FakeVoice()
    let rules = FakeRules()
    let log: DiagnosticLog
    let warnings: WarningEngine
    let nav: NavigationEngine

    init(data: HazardDataSource = FakeHazardData(), logEnabled: Bool = false) {
        log = DiagnosticLog(fileURL: nil)
        log.enabled = logEnabled
        warnings = WarningEngine(settings: settings, voice: voice, rules: rules, client: data, log: log)
        nav = NavigationEngine(settings: settings, voice: voice, warnings: warnings, log: log)
    }
}

// MARK: - Tuyến và vị trí giả

/// Tọa độ của `northPath()`: thẳng hướng bắc từ (10.000, 106.000), mỗi điểm cách nhau 0,001 độ vĩ.
let northCoords: [(Double, Double)] = (0...10).map { (10.0 + Double($0) * 0.001, 106.0) }

/// Tuyến giả: xuất phát, rồi đến nơi ở cuối (mặc định không có lượt rẽ, nên không có lời nhắc rẽ chen vào các phép đo của test).
/// `turn` thêm một lượt rẽ ở `turn.at` mét.
func fakeRoute(turn: (kind: ManeuverKind, at: Double)? = nil) -> NavRoute {
    let path = northPath()
    var steps = [Step(kind: .depart, providerText: "", roadName: nil, startAlong: 0)]
    if let turn { steps.append(Step(kind: turn.kind, providerText: "", roadName: nil, startAlong: turn.at)) }
    steps.append(Step(kind: .arrive, providerText: "", roadName: nil, startAlong: path.length))
    return NavRoute(path: path, steps: steps, distance: path.length, duration: path.length / 10, providerName: "Fake")
}

let fakeDestination = Place(name: "Chợ Bến Thành 123 Lê Lợi", subtitle: "Quận 1, TP.HCM", lat: 10.0123456, lon: 106.0654321)

/// Vị trí nằm trên tuyến, cách điểm đầu `meters` mét (1 độ vĩ ~ 111 195 m).
func onRoute(_ meters: Double, speedKmh: Double = 36) -> CLLocation {
    makeLocation(lat: 10.0 + meters / 111_195.0, lon: 106.0, speedKmh: speedKmh)
}

/// Vị trí lệch khỏi tuyến khoảng 110 m về phía đông (xa hơn dung sai 35 m).
func offRoute(_ meters: Double, speedKmh: Double = 36) -> CLLocation {
    makeLocation(lat: 10.0 + meters / 111_195.0, lon: 106.001, speedKmh: speedKmh)
}

private func makeLocation(lat: Double, lon: Double, speedKmh: Double) -> CLLocation {
    CLLocation(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon), altitude: 0,
               horizontalAccuracy: 5, verticalAccuracy: 5, course: 0, speed: speedKmh / 3.6, timestamp: Date())
}

// MARK: - Cảnh báo và hạn chế giả

func cameraHazard(id: Int64 = 1, along: Double) -> RouteHazard {
    RouteHazard(hazard: Hazard(id: id, kind: .speedCamera, lat: 10.0 + along / 111_195.0, lon: 106.0, limit: 50), along: along)
}

/// Hạn chế có hiệu lực mọi lúc (mọi ngày, 00:00-24:00), để kết quả không phụ thuộc giờ chạy test.
func alwaysActive() -> Schedule {
    Schedule(windows: [TimeWindow(days: Set(1...7), start: 0, end: 1440)])
}

func fakeRestriction(id: String, kind: RestrictionKind = .vehicleBan, source: RestrictionSource,
                     verified: Bool = false, start: Double, end: Double) -> RouteRestriction {
    RouteRestriction(id: id, kind: kind, schedule: alwaysActive(), startAlong: start, endAlong: end,
                     roadName: nil, source: source, verified: verified, note: nil, sourceURL: nil)
}
