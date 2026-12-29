import Foundation
import CoreLocation

enum VehicleType: String, CaseIterable, Codable, Identifiable {
    case motorcycle, car, truck
    var id: String { rawValue }
    var title: String {
        switch self {
        case .motorcycle: return "Xe máy"
        case .car: return "Ô tô"
        case .truck: return "Xe tải"
        }
    }
    var symbol: String {
        switch self {
        case .motorcycle: return "scooter"
        case .car: return "car.fill"
        case .truck: return "truck.box.fill"
        }
    }
    /// Tên profile Vietmap.
    var vietmapProfile: String { rawValue }
    /// Cách gọi trong câu cảnh báo, ví dụ "Cấm xe tải".
    var spoken: String { title.lowercased() }
}

/// Tùy chọn khi tìm đường.
struct RouteOptions {
    var avoidTolls = false
    var avoidHighways = false
    /// Tải trọng xe tải (kg), dùng cho Vietmap và để lọc luật theo tải trọng.
    var truckWeightKg = 5000
}

struct Place: Identifiable, Hashable, Codable {
    var name: String
    var subtitle: String
    var lat: Double
    var lon: Double
    var id: String { "\(lat),\(lon)" }
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
}

// MARK: - Chỉ dẫn rẽ

enum ManeuverKind {
    case depart, straight, slightLeft, left, sharpLeft, slightRight, right, sharpRight
    case uTurn, roundabout, merge, arrive

    var phrase: String {
        switch self {
        case .depart: return "Bắt đầu đi"
        case .straight: return "Đi thẳng"
        case .slightLeft: return "Chếch sang trái"
        case .left: return "Rẽ trái"
        case .sharpLeft: return "Rẽ gắt sang trái"
        case .slightRight: return "Chếch sang phải"
        case .right: return "Rẽ phải"
        case .sharpRight: return "Rẽ gắt sang phải"
        case .uTurn: return "Quay đầu xe"
        case .roundabout: return "Vào vòng xuyến"
        case .merge: return "Nhập làn"
        case .arrive: return "Đến nơi"
        }
    }

    var symbol: String {
        switch self {
        case .depart: return "arrow.up"
        case .straight: return "arrow.up"
        case .slightLeft: return "arrow.up.left"
        case .left: return "arrow.turn.up.left"
        case .sharpLeft: return "arrow.turn.down.left"
        case .slightRight: return "arrow.up.right"
        case .right: return "arrow.turn.up.right"
        case .sharpRight: return "arrow.turn.down.right"
        case .uTurn: return "arrow.uturn.down"
        case .roundabout: return "arrow.triangle.2.circlepath"
        case .merge: return "arrow.merge"
        case .arrive: return "mappin.circle.fill"
        }
    }

    var isLeft: Bool { self == .left || self == .slightLeft || self == .sharpLeft || self == .uTurn }
    var isRight: Bool { self == .right || self == .slightRight || self == .sharpRight }
}

struct Step: Identifiable {
    let id = UUID()
    let kind: ManeuverKind
    let providerText: String
    let roadName: String?
    /// Vị trí thực hiện chỉ dẫn, mét tính từ đầu tuyến.
    let startAlong: Double

    var spokenPhrase: String {
        if let road = roadName, !road.isEmpty, kind != .arrive, kind != .depart {
            return "\(kind.phrase) vào \(road)"
        }
        return kind.phrase
    }
}

struct NavRoute {
    let path: RoutePath
    let steps: [Step]
    let distance: Double
    let duration: Double
    let providerName: String
    /// Thời điểm tính đường, để hiện "cập nhật lúc".
    let computedAt = Date()
}

// MARK: - Cảnh báo điểm

enum HazardGroup: String, CaseIterable, Identifiable {
    case camera, stopYield, rail, calming, pedestrian, signals
    var id: String { rawValue }
    var title: String {
        switch self {
        case .camera: return "Camera, tốc độ"
        case .stopYield: return "Biển dừng, nhường đường"
        case .rail: return "Đường sắt"
        case .calming: return "Gờ giảm tốc"
        case .pedestrian: return "Vạch qua đường"
        case .signals: return "Đèn giao thông"
        }
    }
    var defaultOn: Bool { self != .signals }
}

enum HazardKind: String {
    case speedCamera, redLightCamera, stop, giveWay, railCrossing, speedBump, pedestrian, trafficSignal, speedSign

    var title: String {
        switch self {
        case .speedCamera: return "Camera tốc độ"
        case .redLightCamera: return "Camera đèn đỏ"
        case .stop: return "Biển dừng"
        case .giveWay: return "Nhường đường"
        case .railCrossing: return "Giao đường sắt"
        case .speedBump: return "Gờ giảm tốc"
        case .pedestrian: return "Vạch qua đường"
        case .trafficSignal: return "Đèn giao thông"
        case .speedSign: return "Biển giới hạn tốc độ"
        }
    }

    var symbol: String {
        switch self {
        case .speedCamera, .redLightCamera: return "camera.fill"
        case .stop, .giveWay: return "exclamationmark.octagon.fill"
        case .railCrossing: return "tram.fill"
        case .speedBump: return "waveform"
        case .pedestrian: return "figure.walk"
        case .trafficSignal: return "light.beacon.max.fill"
        case .speedSign: return "speedometer"
        }
    }

    var group: HazardGroup {
        switch self {
        case .speedCamera, .redLightCamera, .speedSign: return .camera
        case .stop, .giveWay: return .stopYield
        case .railCrossing: return .rail
        case .speedBump: return .calming
        case .pedestrian: return .pedestrian
        case .trafficSignal: return .signals
        }
    }

    /// Khoảng cách (m) bắt đầu cảnh báo trước vật thể.
    var lookahead: Double {
        switch self {
        case .speedCamera, .redLightCamera: return 450
        case .speedSign: return 200
        case .railCrossing: return 300
        case .stop, .giveWay: return 150
        case .speedBump: return 150
        case .pedestrian: return 100
        case .trafficSignal: return 120
        }
    }

    /// Chỉ những điểm nguy hiểm thật mới đọc to; các điểm còn lại chỉ hiện biển và rung nhẹ để tránh báo dồn.
    var voiced: Bool {
        switch self {
        case .speedCamera, .redLightCamera, .stop, .railCrossing: return true
        default: return false
        }
    }
}

struct Hazard: Identifiable {
    let id: Int64
    let kind: HazardKind
    let lat: Double
    let lon: Double
    let limit: Int?
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
}

struct RouteHazard: Identifiable {
    let hazard: Hazard
    let along: Double
    var id: Int64 { hazard.id }
}

struct SpeedZone {
    let start: Double
    let end: Double
    let limit: Int
}

// MARK: - Tải lại đoạn cảnh báo bị lỗi

/// Các đoạn tuyến tải dữ liệu cảnh báo bị lỗi, chờ tải lại. Đoạn gần điểm xuất phát nhất được thử trước.
struct SegmentRetryQueue {
    struct Segment: Equatable {
        let from: Double
        let to: Double
        var attempts = 0
        var retryAt: Date
    }

    static let delay: TimeInterval = 30
    static let maxAttempts = 4

    private(set) var segments: [Segment] = []

    /// Tổng chiều dài (m) còn thiếu dữ liệu, kể cả đoạn đã hết lượt thử.
    var missingMeters: Double { segments.reduce(0) { $0 + $1.to - $1.from } }
    var hasPending: Bool { segments.contains { $0.attempts < Self.maxAttempts } }

    mutating func add(from: Double, to: Double, now: Date) {
        segments.append(Segment(from: from, to: to, retryAt: now.addingTimeInterval(Self.delay)))
    }

    /// Đoạn xe đã đi qua thì không cần nữa.
    mutating func drop(passed along: Double) {
        segments.removeAll { $0.to <= along }
    }

    func nextDue(now: Date) -> Segment? {
        segments.filter { $0.attempts < Self.maxAttempts && $0.retryAt <= now }.min { $0.from < $1.from }
    }

    mutating func succeed(_ segment: Segment) {
        segments.removeAll { $0.from == segment.from }
    }

    mutating func fail(_ segment: Segment, now: Date) {
        guard let i = segments.firstIndex(where: { $0.from == segment.from }) else { return }
        segments[i].attempts += 1
        segments[i].retryAt = now.addingTimeInterval(Self.delay)
    }
}

// MARK: - Khung giờ cấm

enum RestrictionKind: String {
    case vehicleBan, oneWay, noParking
}

enum RestrictionSource: String {
    case osm, rules
}

/// Một đoạn của tuyến có hạn chế theo giờ.
struct RouteRestriction: Identifiable {
    let id: String
    let kind: RestrictionKind
    let schedule: Schedule
    let startAlong: Double
    let endAlong: Double
    let roadName: String?
    let source: RestrictionSource
    let verified: Bool
    let note: String?
    let sourceURL: String?
}

// MARK: - Banner cảnh báo trên màn hình dẫn đường

enum WarningSeverity: Int { case info = 0, warning = 1, danger = 2 }

struct WarningBanner: Equatable {
    let id: String
    let hazardKind: HazardKind?
    let restrictionKind: RestrictionKind?
    let title: String
    let detail: String?
    let distance: Double
    let limit: Int?
    let severity: WarningSeverity

    static func == (l: WarningBanner, r: WarningBanner) -> Bool {
        l.id == r.id && l.severity == r.severity && l.title == r.title && l.detail == r.detail
            && Int(l.distance / 5) == Int(r.distance / 5)
    }
}

// MARK: - Định dạng hiển thị

enum Fmt {
    static func distance(_ m: Double) -> String {
        if m < 1000 {
            let step: Double = m > 200 ? 50 : 10
            let r = max(0, (m / step).rounded() * step)
            if r < 1000 { return "\(Int(r)) m" }       // 980 m làm tròn thành 1000 thì đổi sang km
        }
        let km = m / 1000
        let s = km < 10 ? String(format: "%.1f", km) : String(format: "%.0f", km)
        return s.replacingOccurrences(of: ".", with: ",") + " km"
    }

    static func duration(_ s: Double) -> String {
        let mins = Int((s / 60).rounded())
        if mins < 60 { return "\(max(1, mins)) phút" }
        return "\(mins / 60) giờ \(mins % 60) phút"
    }

    static func clock(afterSeconds s: Double) -> String {
        clock(Date().addingTimeInterval(s))
    }

    /// Formatter luôn dùng lịch Gregorian và locale cố định, nếu không máy đặt lịch Phật (năm 2569) hay
    /// ngôn ngữ khác sẽ cho kết quả sai.
    static func makeFormatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = Schedule.timeZone
        f.dateFormat = format
        return f
    }

    private static let clockFormatter = makeFormatter("HH:mm")
    private static let dateTimeFormatter = makeFormatter("HH:mm dd/MM")
    static let dayFormatter = makeFormatter("yyyy-MM-dd")

    static func clock(_ date: Date) -> String {
        clockFormatter.string(from: date)
    }

    static func spokenDistance(_ m: Double) -> String {
        if m >= 1000 {
            return String(format: "%.1f", m / 1000).replacingOccurrences(of: ".", with: ",") + " ki lô mét"
        }
        let step: Double = m > 200 ? 50 : 10
        let r = max(10, (m / step).rounded() * step)
        if r >= 1000 { return "1,0 ki lô mét" }
        return "\(Int(r)) mét"
    }

    /// 2500 -> "2,5 tấn"
    static func tons(_ kg: Int) -> String {
        let t = Double(kg) / 1000
        let s = t == t.rounded() ? String(format: "%.0f", t) : String(format: "%.1f", t)
        return s.replacingOccurrences(of: ".", with: ",") + " tấn"
    }

    static func dateTime(_ date: Date) -> String {
        dateTimeFormatter.string(from: date)
    }
}
