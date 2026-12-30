import Foundation
import CoreLocation

// Giao diện mà NavigationEngine và WarningEngine cần từ bên ngoài (giọng nói, cài đặt, mạng, luật).
// Nhờ vậy `swift test` trên macOS chạy được hai engine với vị trí giả và đối tượng giả, không cần AVAudioSession,
// UserDefaults hay mạng. App thật dùng VoiceGuide, AppSettings, OverpassClient và RuleStore, hành vi không đổi.

/// Kiểu rung. Dùng chung cho VoiceGuide và các engine.
enum HapticPattern { case right, left, warning, alarm, arrive, tick }

/// Giọng nói và rung. Bản thật là `VoiceGuide`.
@MainActor
protocol VoiceOutput: AnyObject {
    func speak(_ text: String, interrupt: Bool)
    /// Đọc cảnh báo. Trả về false nếu bị bỏ vì đang bận (nơi gọi thử lại sau); true nếu đã đọc hoặc không cần đọc.
    @discardableResult func speakAlert(_ text: String, important: Bool) -> Bool
    func markTurnPrompt()
    func haptic(_ p: HapticPattern)
    func stopSpeaking()
    /// Có đọc ra tiếng được không: giọng đang bật và máy có giọng của ngôn ngữ đang dùng.
    /// `speakAlert` vẫn trả true khi không đọc được (không có gì để thử lại); nơi cần biết sự thật (nhật ký) hỏi ở đây.
    var canSpeak: Bool { get }
}

extension VoiceOutput {
    func speak(_ text: String) { speak(text, interrupt: false) }
}

/// Phần cài đặt mà các engine đọc. Bản thật là `AppSettings`.
@MainActor
protocol EngineSettings: AnyObject {
    var vehicle: VehicleType { get }
    /// Tải trọng chuyên chở (kg): lọc luật trong file luật, gửi cho Vietmap.
    var truckCargoKg: Int { get }
    /// Tổng trọng lượng xe cả hàng (kg): quyết định có áp thẻ `hgv` của OpenStreetMap hay không.
    var truckGrossKg: Int { get }
    var autoReroute: Bool { get }
    var simulate: Bool { get }
    var speedTolerance: Int { get }
    var restrictionsEnabled: Bool { get }
    var showUnverified: Bool { get }
    var speakUnverified: Bool { get }
    var vietmapAvailable: Bool { get }
    var routeOptions: RouteOptions { get }
    func isEnabled(_ group: HazardGroup) -> Bool
    func routingProvider() -> RoutingProvider
}

/// Nguồn dữ liệu cảnh báo dọc tuyến. Bản thật là `OverpassClient`.
protocol HazardDataSource {
    func fetch(along points: [CLLocationCoordinate2D],
               includeRestrictions: Bool,
               roadNamePattern: String?) async throws -> OverpassResult
}

extension OverpassClient: HazardDataSource {}

/// Danh sách luật trong file. Bản thật là `RuleStore`.
@MainActor
protocol RuleSource: AnyObject {
    var rules: [RestrictionRule] { get }
}

extension RuleStore: RuleSource {}

// MARK: - Tìm đường

enum RoutingError: LocalizedError {
    case noRoute, badResponse, missingKey, http(Int)

    var errorDescription: String? {
        switch self {
        case .noRoute: return tr("Không tìm được đường đi", "No route found")
        case .badResponse: return tr("Dữ liệu đường đi không hợp lệ", "Invalid route data")
        case .missingKey: return tr("Thiếu API key", "Missing API key")
        case .http(let c): return tr("Máy chủ báo lỗi \(c)", "Server error \(c)")
        }
    }
}

protocol RoutingProvider {
    var name: String { get }
    /// Trả về tuyến đề xuất đầu tiên, theo sau là các tuyến thay thế (nếu có).
    func routes(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
                vehicle: VehicleType, options: RouteOptions) async throws -> [NavRoute]
}

extension RoutingProvider {
    func route(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
               vehicle: VehicleType, options: RouteOptions) async throws -> NavRoute {
        guard let first = try await routes(from: from, to: to, vehicle: vehicle, options: options).first else {
            throw RoutingError.noRoute
        }
        return first
    }
}
