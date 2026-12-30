import Foundation
import SwiftUI

@MainActor
final class AppSettings: ObservableObject {
    private let d = UserDefaults.standard

    /// Chính sách quyền riêng tư (file PRIVACY.md trong repo). Cần thay bằng địa chỉ thật trước khi nộp App Store.
    static let privacyURL = "https://github.com/linhuachung/apple_watch_map/blob/main/PRIVACY.md"

    static let defaultRulesURL = "https://raw.githubusercontent.com/linhuachung/apple_watch_map/main/data/restrictions.json"

    // Phương tiện và tuyến đường
    @Published var vehicle: VehicleType { didSet { d.set(vehicle.rawValue, forKey: "vehicle") } }
    /// Tải trọng chuyên chở (kg): lọc luật trong file luật theo tải trọng, gửi cho Vietmap.
    @Published var truckCargoKg: Int {
        didSet {
            d.set(truckCargoKg, forKey: "truckCargoKg")
            // Tổng trọng lượng gồm cả hàng nên không thể nhỏ hơn tải trọng chuyên chở.
            if truckGrossKg < truckCargoKg { truckGrossKg = truckCargoKg }
        }
    }
    /// Tổng trọng lượng xe cả hàng (kg): chỉ để quyết định có áp thẻ `hgv` (xe tải nặng) của OpenStreetMap hay không.
    @Published var truckGrossKg: Int { didSet { d.set(truckGrossKg, forKey: "truckGrossKg") } }
    @Published var avoidTolls: Bool { didSet { d.set(avoidTolls, forKey: "avoidTolls") } }
    @Published var avoidHighways: Bool { didSet { d.set(avoidHighways, forKey: "avoidHighways") } }
    @Published var autoReroute: Bool { didSet { d.set(autoReroute, forKey: "autoReroute") } }
    @Published var showTraffic: Bool { didSet { d.set(showTraffic, forKey: "showTraffic") } }
    /// Cho thêm điểm đi sau, đến nơi thì hỏi đi tiếp.
    @Published var multiStop: Bool { didSet { d.set(multiStop, forKey: "multiStop") } }

    // Nguồn dữ liệu
    @Published var useVietmap: Bool { didSet { d.set(useVietmap, forKey: "useVietmap") } }
    @Published var vietmapKey: String { didSet { d.set(vietmapKey, forKey: "vietmapKey") } }

    // Giao diện, âm thanh
    @Published var lang: Lang { didSet { d.set(lang.rawValue, forKey: "lang"); Lang.current = lang } }
    @Published var themeMode: ThemeMode { didSet { d.set(themeMode.rawValue, forKey: "themeMode") } }
    @Published var voiceEnabled: Bool { didSet { d.set(voiceEnabled, forKey: "voiceEnabled") } }
    @Published var hapticsEnabled: Bool { didSet { d.set(hapticsEnabled, forKey: "hapticsEnabled") } }
    /// Ẩn bản đồ khi dẫn đường, chỉ hiện mũi tên lớn.
    @Published var arrowOnly: Bool { didSet { d.set(arrowOnly, forKey: "arrowOnly") } }

    // Cảnh báo
    /// Số km/h vượt giới hạn trước khi cảnh báo.
    @Published var speedTolerance: Int { didSet { d.set(speedTolerance, forKey: "speedTolerance") } }
    @Published var disabledGroups: Set<String> { didSet { d.set(Array(disabledGroups), forKey: "disabledGroups") } }

    // Khung giờ cấm
    @Published var restrictionsEnabled: Bool { didSet { d.set(restrictionsEnabled, forKey: "restrictionsEnabled") } }
    /// Hiện cả luật chưa được xác minh (màu xám, ghi rõ "chưa xác minh").
    @Published var showUnverified: Bool { didSet { d.set(showUnverified, forKey: "showUnverified") } }
    /// Đọc to cả luật chưa xác minh. Mặc định tắt để tránh báo sai.
    @Published var speakUnverified: Bool { didSet { d.set(speakUnverified, forKey: "speakUnverified") } }
    @Published var rulesURL: String { didSet { d.set(rulesURL, forKey: "rulesURL") } }

    /// Chạy thử: giả lập xe chạy dọc tuyến (dùng khi test trên Simulator hoặc ở nhà).
    @Published var simulate: Bool { didSet { d.set(simulate, forKey: "simulate") } }

    /// Nhật ký chẩn đoán để tự xuất khi gặp lỗi. Mặc định tắt; không ghi tọa độ, địa chỉ, tên địa điểm hay chữ đã tìm.
    @Published var diagnosticsEnabled: Bool {
        didSet {
            d.set(diagnosticsEnabled, forKey: "diagnosticsEnabled")
            DiagnosticLog.shared.enabled = diagnosticsEnabled
            if diagnosticsEnabled && !oldValue { DiagnosticLog.shared.record(.logEnabled) }
        }
    }

    init() {
        vehicle = VehicleType(rawValue: d.string(forKey: "vehicle") ?? "") ?? .motorcycle
        // Bản cũ chỉ có một số "truckWeightKg" dùng cho cả hai việc; tách thành hai số và bỏ khóa cũ.
        let weights = TruckWeights.resolve(cargo: d.object(forKey: "truckCargoKg") as? Int,
                                           gross: d.object(forKey: "truckGrossKg") as? Int,
                                           legacy: d.object(forKey: "truckWeightKg") as? Int)
        truckCargoKg = weights.cargoKg
        truckGrossKg = weights.grossKg
        d.set(weights.cargoKg, forKey: "truckCargoKg")
        d.set(weights.grossKg, forKey: "truckGrossKg")
        d.removeObject(forKey: "truckWeightKg")
        avoidTolls = d.bool(forKey: "avoidTolls")
        avoidHighways = d.bool(forKey: "avoidHighways")
        autoReroute = d.object(forKey: "autoReroute") as? Bool ?? true
        showTraffic = d.object(forKey: "showTraffic") as? Bool ?? true
        multiStop = d.object(forKey: "multiStop") as? Bool ?? true
        useVietmap = d.bool(forKey: "useVietmap")
        vietmapKey = d.string(forKey: "vietmapKey") ?? ""
        let savedLang = Lang(rawValue: d.string(forKey: "lang") ?? "") ?? .vi
        lang = savedLang
        Lang.current = savedLang
        themeMode = ThemeMode(rawValue: d.string(forKey: "themeMode") ?? "") ?? .auto
        voiceEnabled = d.object(forKey: "voiceEnabled") as? Bool ?? true
        hapticsEnabled = d.object(forKey: "hapticsEnabled") as? Bool ?? true
        arrowOnly = d.bool(forKey: "arrowOnly")
        speedTolerance = d.object(forKey: "speedTolerance") as? Int ?? 5
        disabledGroups = Set(d.stringArray(forKey: "disabledGroups")
                             ?? HazardGroup.allCases.filter { !$0.defaultOn }.map(\.rawValue))
        restrictionsEnabled = d.object(forKey: "restrictionsEnabled") as? Bool ?? true
        showUnverified = d.object(forKey: "showUnverified") as? Bool ?? true
        speakUnverified = d.bool(forKey: "speakUnverified")
        rulesURL = d.string(forKey: "rulesURL") ?? AppSettings.defaultRulesURL
        simulate = d.bool(forKey: "simulate")
        diagnosticsEnabled = d.bool(forKey: "diagnosticsEnabled")
        DiagnosticLog.shared.enabled = diagnosticsEnabled
    }

    var routeOptions: RouteOptions {
        RouteOptions(avoidTolls: avoidTolls, avoidHighways: avoidHighways, truckCargoKg: truckCargoKg)
    }

    var effectiveVietmapKey: String {
        if !vietmapKey.isEmpty { return vietmapKey }
        let plist = Bundle.main.object(forInfoDictionaryKey: "VIETMAP_API_KEY") as? String ?? ""
        return plist.hasPrefix("$(") ? "" : plist
    }

    var vietmapAvailable: Bool { useVietmap && !effectiveVietmapKey.isEmpty }

    func isEnabled(_ group: HazardGroup) -> Bool { !disabledGroups.contains(group.rawValue) }

    func setEnabled(_ group: HazardGroup, _ on: Bool) {
        if on { disabledGroups.remove(group.rawValue) } else { disabledGroups.insert(group.rawValue) }
    }

    /// Mặc định dùng MapKit (miễn phí). Vietmap chỉ khi bật và có key, lỗi thì rơi về MapKit.
    func routingProvider() -> RoutingProvider {
        if vietmapAvailable {
            return FallbackRoutingProvider(primary: VietmapRoutingProvider(apiKey: effectiveVietmapKey),
                                           secondary: MapKitRoutingProvider())
        }
        return MapKitRoutingProvider()
    }
}

/// Để NavigationEngine và WarningEngine đọc cài đặt qua giao diện (xem Core/EngineInterfaces.swift).
extension AppSettings: EngineSettings {}

/// Lưu vài điểm đến gần đây.
enum Recents {
    private static let key = "recents.v1"

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    static func load() -> [Place] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([Place].self, from: data) else { return [] }
        return list
    }

    static func add(_ p: Place) {
        var list = load().filter { $0.id != p.id }
        list.insert(p, at: 0)
        list = Array(list.prefix(6))
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

/// Nhà, Cơ quan và địa điểm yêu thích. Lưu trên đồng hồ.
@MainActor
final class SavedPlaces: ObservableObject {
    @Published private(set) var home: Place?
    @Published private(set) var work: Place?
    @Published private(set) var favorites: [Place] = []

    private let d = UserDefaults.standard

    init() {
        home = read("saved.home")
        work = read("saved.work")
        if let data = d.data(forKey: "saved.favorites"),
           let list = try? JSONDecoder().decode([Place].self, from: data) {
            favorites = list
        }
    }

    private func read(_ key: String) -> Place? {
        guard let data = d.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Place.self, from: data)
    }

    private func write(_ p: Place?, _ key: String) {
        if let p, let data = try? JSONEncoder().encode(p) { d.set(data, forKey: key) } else { d.removeObject(forKey: key) }
    }

    func setHome(_ p: Place?) { home = p; write(p, "saved.home") }
    func setWork(_ p: Place?) { work = p; write(p, "saved.work") }

    /// Xóa Nhà, Cơ quan và mọi địa điểm yêu thích, cả trong bộ nhớ lẫn trên máy.
    func clearAll() {
        home = nil
        work = nil
        favorites = []
        for key in ["saved.home", "saved.work", "saved.favorites"] { d.removeObject(forKey: key) }
    }

    func isFavorite(_ p: Place) -> Bool { favorites.contains { $0.id == p.id } }

    func toggleFavorite(_ p: Place) {
        if let i = favorites.firstIndex(where: { $0.id == p.id }) {
            favorites.remove(at: i)
        } else {
            favorites.insert(p, at: 0)
            favorites = Array(favorites.prefix(20))
        }
        if let data = try? JSONEncoder().encode(favorites) { d.set(data, forKey: "saved.favorites") }
    }
}

extension Notification.Name {
    /// Đã xóa lịch sử và nơi đã lưu: các màn đang mở xóa bản sao trong bộ nhớ của mình.
    static let vietNavDataCleared = Notification.Name("vietNavDataCleared")
}

/// Xóa dữ liệu người dùng đã tạo ra khi dùng app (không xóa cài đặt như loại xe hay khóa Vietmap).
@MainActor
enum UserDataReset {
    /// Xóa: điểm đến gần đây, Nhà, Cơ quan, nơi yêu thích, các điểm dừng đang chờ, điểm do iPhone gửi sang đồng hồ,
    /// nhật ký chẩn đoán (cũng ghi lại lúc dùng app) và cache mạng (phản hồi của các lần tìm cũ).
    static func deleteHistoryAndSavedPlaces(saved: SavedPlaces, nav: NavigationEngine, log: DiagnosticLog) {
        Recents.clear()
        saved.clearAll()
        nav.queue = StopQueue()
        // Điểm iPhone gửi nằm trong ngữ cảnh WatchConnectivity mà đồng hồ không xóa được: đánh dấu để bỏ qua mọi điểm gửi trước lúc này.
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: InboxKeys.clearedAt)
        log.clear()
        // Nominatim, Vietmap, Overpass và link rút gọn đã dùng phiên không ghi cache (PrivateSession); xóa nốt phần còn lại.
        URLCache.shared.removeAllCachedResponses()
        NotificationCenter.default.post(name: .vietNavDataCleared, object: nil)
    }
}
