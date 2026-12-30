import Foundation
import CoreLocation

// Liên lạc iPhone - đồng hồ. Phần đầu là logic thuần (có unit test), phần sau dùng WatchConnectivity.

/// Điểm đến gửi từ iPhone sang đồng hồ.
enum DestinationMessage {
    static func encode(_ place: Place, sentAt: Date) -> [String: Any] {
        ["v": 1, "name": place.name, "subtitle": place.subtitle,
         "lat": place.lat, "lon": place.lon, "sentAt": sentAt.timeIntervalSince1970]
    }

    /// Thay thế điểm đến gửi gần nhất bằng một ngữ cảnh không có điểm nào (khi người dùng xóa lịch sử trên iPhone).
    /// `decode` từ chối nó (v khác 1), nên đồng hồ không coi nó là điểm đến.
    static func clearedMessage(at date: Date) -> [String: Any] {
        ["v": 0, "cleared": true, "sentAt": date.timeIntervalSince1970]
    }

    static func isCleared(_ message: [String: Any]) -> Bool {
        message["v"] as? Int == 0 && message["cleared"] as? Bool == true
    }

    static func decode(_ message: [String: Any]) -> (place: Place, sentAt: Date)? {
        guard message["v"] as? Int == 1,
              let name = message["name"] as? String, !name.isEmpty,
              let lat = message["lat"] as? Double, let lon = message["lon"] as? Double,
              let sentAt = message["sentAt"] as? Double,
              SharedMapLink.isValid(lat: lat, lon: lon) else { return nil }
        let place = Place(name: name, subtitle: message["subtitle"] as? String ?? "", lat: lat, lon: lon)
        return (place, Date(timeIntervalSince1970: sentAt))
    }
}

/// Đọc link Google Maps, Apple Maps, `geo:` hoặc toạ độ được dán vào.
enum SharedMapLink {
    enum Result: Equatable {
        /// Có toạ độ: gửi thẳng được.
        case place(Place)
        /// Chỉ có tên hoặc địa chỉ: phải tìm tiếp.
        case query(String)
    }

    static let fallbackName = "Điểm được chia sẻ"

    static func isValid(lat: Double, lon: Double) -> Bool {
        abs(lat) <= 90 && abs(lon) <= 180 && !(lat == 0 && lon == 0)
    }

    /// Link đầu tiên trong đoạn chữ (nút Chia sẻ thường kèm tên địa điểm trước link).
    static func firstURL(in text: String) -> URL? {
        for word in text.split(whereSeparator: \.isWhitespace) {
            let w = String(word)
            let lower = w.lowercased()
            if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("geo:") {
                return URL(string: w)
            }
        }
        return nil
    }

    /// Link rút gọn không chứa toạ độ; phải mở để lấy link đầy đủ.
    static func isShortLink(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        return host == "maps.app.goo.gl" || (host == "goo.gl" && url.path.hasPrefix("/maps"))
    }

    static func parse(_ text: String) -> Result? {
        guard let url = firstURL(in: text) else {
            guard let c = coordinate(text) else { return nil }
            return .place(makePlace(nil, c))
        }
        let raw = url.absoluteString

        if url.scheme?.lowercased() == "geo" {
            let body = raw.dropFirst(4).split(separator: "?").first.map(String.init) ?? ""
            return coordinate(body).map { .place(makePlace(nil, $0)) }
        }
        guard isMapHost(url), !isShortLink(url) else { return nil }

        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value.map { $0.replacingOccurrences(of: "+", with: " ") }
        }
        // Tách theo "/" khi còn mã hóa, rồi mới giải mã từng đoạn: `url.path` đã giải mã "%2F" nên "123%2F4+Le+Loi" bị cắt thành hai đoạn.
        let encodedPath = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath ?? url.path
        let segments = encodedPath.split(separator: "/").map { part -> String in
            let s = String(part)
            return s.removingPercentEncoding ?? s
        }
        var name: String?
        if let i = segments.firstIndex(of: "place"), i + 1 < segments.count, !segments[i + 1].hasPrefix("@") {
            name = segments[i + 1].replacingOccurrences(of: "+", with: " ")
        }
        let textQuery = ["q", "query", "destination", "daddr"].lazy.compactMap(value).first { !$0.isEmpty }
        if name == nil, let t = textQuery, coordinate(t) == nil { name = t }

        // 1. Toạ độ đúng của ghim (`!3d…!4d…`), chính xác hơn tâm bản đồ sau dấu @. Link chỉ đường có nhiều điểm: lấy điểm cuối.
        if let c = pinCoordinate(raw) { return .place(makePlace(name, c)) }
        // 2. Toạ độ trong tham số.
        for key in ["q", "query", "destination", "daddr", "ll", "coordinate"] {
            if let v = value(key), let c = coordinate(v) { return .place(makePlace(name, c)) }
        }
        // 3. Link chỉ đường: chặng cuối sau "dir" là điểm đến, dù là toạ độ hay tên.
        // Không được lấy "toạ độ cuối cùng tìm thấy": khi điểm đến là tên thì đó chính là điểm xuất phát.
        if let i = segments.firstIndex(of: "dir") {
            let stops = segments[(i + 1)...].filter { !$0.hasPrefix("@") && !$0.hasPrefix("data=") && !$0.hasPrefix("am=") }
            if let last = stops.last {
                if let c = coordinate(last) { return .place(makePlace(nil, c)) }
                return .query(last.replacingOccurrences(of: "+", with: " "))
            }
        }
        // 4. Tâm bản đồ hoặc đoạn đường dẫn dạng toạ độ.
        for s in segments {
            if s.hasPrefix("@"), let c = coordinate(String(s.dropFirst())) { return .place(makePlace(name, c)) }
            if let c = coordinate(s) { return .place(makePlace(name, c)) }
        }
        if let name { return .query(name) }
        return nil
    }

    private static func isMapHost(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        if host == "maps.apple.com" || host == "maps.app.goo.gl" || host == "goo.gl" { return true }
        let labels = host.split(separator: ".")
        // google.com, www.google.com.vn, maps.google.com: nhãn "google" đứng ngay trước phần đuôi.
        guard let i = labels.lastIndex(of: "google") else { return false }
        let tail = labels[(i + 1)...]
        return (1...2).contains(tail.count) && tail.allSatisfy { $0.count <= 3 }
    }

    private static func makePlace(_ name: String?, _ c: (lat: Double, lon: Double)) -> Place {
        Place(name: name ?? fallbackName, subtitle: String(format: "%.5f, %.5f", c.lat, c.lon), lat: c.lat, lon: c.lon)
    }

    /// "10.77,106.70" hoặc "10.77, 106.70"; phần sau toạ độ (ví dụ ",17z") được bỏ qua.
    private static func coordinate(_ s: String) -> (lat: Double, lon: Double)? {
        let parts = s.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count >= 2, parts[0].contains("."), parts[1].contains("."),
              let lat = Double(parts[0]), let lon = Double(parts[1]), isValid(lat: lat, lon: lon) else { return nil }
        return (lat, lon)
    }

    private static func pinCoordinate(_ s: String) -> (lat: Double, lon: Double)? {
        guard let start = s.range(of: "!3d", options: .backwards) else { return nil }
        let rest = s[start.upperBound...]
        guard let mid = rest.range(of: "!4d") else { return nil }
        let lonText = rest[mid.upperBound...].prefix { $0.isNumber || $0 == "." || $0 == "-" }
        guard let lat = Double(rest[..<mid.lowerBound]), let lon = Double(lonText), isValid(lat: lat, lon: lon) else { return nil }
        return (lat, lon)
    }
}

/// Khóa lưu trên máy dùng chung giữa Cài đặt (nút xóa lịch sử) và hộp thư đến của đồng hồ.
enum InboxKeys {
    /// Thời điểm (giây) người dùng xóa lịch sử; điểm iPhone gửi trước lúc đó bị bỏ qua.
    static let clearedAt = "inbox.clearedAt"
}

#if os(watchOS)
import Combine
import WatchConnectivity

/// Nhận điểm đến do iPhone gửi. Chỉ giữ điểm mới nhất và không tự bắt đầu dẫn đường.
@MainActor
final class PhoneInbox: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var destination: Place?

    /// Bỏ điểm đang giữ (sau khi người dùng xóa lịch sử).
    func clear() { destination = nil }

    /// Điểm gửi quá lâu thì bỏ, để hôm sau mở app không thấy lại điểm cũ.
    private static let maxAge: TimeInterval = 12 * 3600

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        receive(session.receivedApplicationContext)
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    nonisolated private func receive(_ message: [String: Any]) {
        if DestinationMessage.isCleared(message) {
            // iPhone vừa xóa lịch sử: bỏ điểm đang giữ.
            Task { @MainActor in self.destination = nil }
            return
        }
        guard let m = DestinationMessage.decode(message) else { return }
        Task { @MainActor in
            let clearedAt = UserDefaults.standard.double(forKey: InboxKeys.clearedAt)
            if Date().timeIntervalSince(m.sentAt) < Self.maxAge, m.sentAt.timeIntervalSince1970 > clearedAt {
                self.destination = m.place
            }
        }
    }
}
#endif

#if os(iOS)
import Combine
import WatchConnectivity

/// Gửi điểm đến từ iPhone sang đồng hồ.
@MainActor
final class WatchSender: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var status = ""
    private var bag = Set<AnyCancellable>()

    override init() {
        super.init()
        // Tự nghe lệnh xóa dữ liệu ở cấp app (đối tượng này sống suốt phiên): không phụ thuộc màn nào đang được dựng,
        // ví dụ mở lại app ở tab Cài đặt thì tab Dẫn đường chưa có.
        NotificationCenter.default.publisher(for: .vietNavDataCleared)
            .sink { [weak self] _ in self?.clear() }
            .store(in: &bag)
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Sau khi xóa lịch sử: bỏ dòng trạng thái ("Đã gửi ...") có tên địa điểm, và ghi đè ngữ cảnh WatchConnectivity
    /// còn giữ điểm đến gửi gần nhất (cả bên iPhone lẫn bên đồng hồ) bằng một ngữ cảnh không có điểm nào.
    func clear() {
        status = ""
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        try? session.updateApplicationContext(DestinationMessage.clearedMessage(at: Date()))
    }

    func send(_ place: Place) {
        guard WCSession.isSupported() else { status = tr("Thiết bị này không dùng được Apple Watch.", "This device cannot use Apple Watch."); return }
        let session = WCSession.default
        guard session.activationState == .activated else { status = tr("Đang kết nối đồng hồ, thử lại sau vài giây.", "Connecting to the watch, try again in a few seconds."); return }
        guard session.isPaired else { status = tr("iPhone chưa ghép với Apple Watch.", "iPhone is not paired with an Apple Watch."); return }
        guard session.isWatchAppInstalled else { status = tr("Đồng hồ chưa cài VietNav.", "VietNav is not installed on the watch."); return }
        do {
            // Ngữ cảnh ứng dụng: đồng hồ nhận bản mới nhất, kể cả khi app trên đồng hồ đang đóng.
            try session.updateApplicationContext(DestinationMessage.encode(place, sentAt: Date()))
            status = tr("Đã gửi \"\(place.name)\". Mở VietNav trên đồng hồ.", "Sent \"\(place.name)\". Open VietNav on the watch.")
        } catch {
            status = tr("Chưa gửi được: \(error.localizedDescription)", "Not sent: \(error.localizedDescription)")
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    /// Đổi sang đồng hồ khác thì phải kích hoạt lại.
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
}
#endif
