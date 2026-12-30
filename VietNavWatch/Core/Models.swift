import Foundation
import CoreLocation

// MARK: - Ngôn ngữ

/// Ngôn ngữ hiển thị và giọng đọc. Đổi trong Cài đặt của app đồng hồ.
enum Lang: String, CaseIterable, Identifiable {
    case vi, en
    var id: String { rawValue }
    var title: String { self == .vi ? "Tiếng Việt" : "English" }
    var speechCode: String { self == .vi ? "vi-VN" : "en-US" }
    static var current: Lang = .vi
}

/// Chọn câu theo ngôn ngữ đang dùng.
func tr(_ vi: String, _ en: String) -> String {
    Lang.current == .vi ? vi : en
}

enum VehicleType: String, CaseIterable, Codable, Identifiable {
    case motorcycle, car, truck
    var id: String { rawValue }
    var title: String {
        switch self {
        case .motorcycle: return tr("Xe máy", "Motorbike")
        case .car: return tr("Ô tô", "Car")
        case .truck: return tr("Xe tải", "Truck")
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
    /// Tải trọng chuyên chở của xe tải (kg), gửi cho Vietmap. Tổng trọng lượng của xe không dùng khi tìm đường.
    var truckCargoKg = TruckWeights.defaultCargoKg
}

/// Xe tải có hai con số khác nhau, không được dùng lẫn:
/// - `cargoKg`: tải trọng chuyên chở. Dùng để lọc luật trong file luật (`minWeightKg`) và gửi cho Vietmap.
/// - `grossKg`: tổng trọng lượng xe cả hàng. Chỉ dùng để quyết định có áp thẻ `hgv` (xe tải nặng) của OpenStreetMap hay không.
struct TruckWeights: Equatable {
    var cargoKg: Int
    var grossKg: Int

    static let cargoRange = 500...40_000
    static let grossRange = 1_000...80_000
    static let step = 500
    /// Giữ bằng mặc định cũ (5000) để người chưa chỉnh gì không đổi hành vi.
    static let defaultCargoKg = 5000
    static let defaultGrossKg = 5000
    /// Từ mức này trở lên thẻ `hgv` của OpenStreetMap được áp dụng.
    static let osmHeavyKg = 3500

    /// Đưa về khoảng cho phép; tổng trọng lượng không bao giờ nhỏ hơn tải trọng chuyên chở.
    func clamped() -> TruckWeights {
        let c = min(max(cargoKg, Self.cargoRange.lowerBound), Self.cargoRange.upperBound)
        let g = min(max(grossKg, Self.grossRange.lowerBound, c), Self.grossRange.upperBound)
        return TruckWeights(cargoKg: c, grossKg: g)
    }

    /// Nạp giá trị đã lưu, kể cả bản cũ chỉ có một số `truckWeightKg`.
    /// Số cũ luôn được hiện là "Tải trọng" nên chuyển thành tải trọng chuyên chở. Tổng trọng lượng chưa từng được nhập:
    /// lấy đúng số cũ, để việc có áp thẻ `hgv` hay không giống hệt trước khi tách (người dùng sửa lại nếu cần).
    static func resolve(cargo: Int?, gross: Int?, legacy: Int?) -> TruckWeights {
        TruckWeights(cargoKg: cargo ?? legacy ?? defaultCargoKg,
                     grossKg: gross ?? legacy ?? defaultGrossKg).clamped()
    }
}

struct Place: Identifiable, Hashable, Codable {
    var name: String
    var subtitle: String
    var lat: Double
    var lon: Double
    var id: String { "\(lat),\(lon)" }
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lon) }
}

// MARK: - Nhiều điểm dừng

/// Các điểm sẽ đi sau điểm đang đến, theo thứ tự thêm vào.
struct StopQueue: Equatable {
    static let limit = 5
    private(set) var stops: [Place] = []

    var isFull: Bool { stops.count >= Self.limit }

    func contains(_ place: Place) -> Bool { stops.contains { $0.id == place.id } }

    /// Trả về false nếu hàng đã đầy hoặc đã có điểm này.
    @discardableResult
    mutating func add(_ place: Place) -> Bool {
        guard !isFull, !contains(place) else { return false }
        stops.append(place)
        return true
    }

    mutating func remove(_ place: Place) {
        stops.removeAll { $0.id == place.id }
    }
}

// MARK: - Chỉ dẫn rẽ

enum ManeuverKind {
    case depart, straight, slightLeft, left, sharpLeft, slightRight, right, sharpRight
    case uTurn, roundabout, merge, arrive

    var phrase: String {
        switch self {
        case .depart: return tr("Bắt đầu đi", "Head out")
        case .straight: return tr("Đi thẳng", "Continue straight")
        case .slightLeft: return tr("Chếch sang trái", "Bear left")
        case .left: return tr("Rẽ trái", "Turn left")
        case .sharpLeft: return tr("Rẽ gắt sang trái", "Turn sharp left")
        case .slightRight: return tr("Chếch sang phải", "Bear right")
        case .right: return tr("Rẽ phải", "Turn right")
        case .sharpRight: return tr("Rẽ gắt sang phải", "Turn sharp right")
        case .uTurn: return tr("Quay đầu xe", "Make a U-turn")
        case .roundabout: return tr("Vào vòng xuyến", "Enter the roundabout")
        case .merge: return tr("Nhập làn", "Merge")
        case .arrive: return tr("Đến nơi", "Arrive")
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
            return tr("\(kind.phrase) vào \(road)", "\(kind.phrase) onto \(road)")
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
        case .camera: return tr("Camera, tốc độ", "Cameras, speed")
        case .stopYield: return tr("Biển dừng, nhường đường", "Stop and yield signs")
        case .rail: return tr("Đường sắt", "Railway")
        case .calming: return tr("Gờ giảm tốc", "Speed bump")
        case .pedestrian: return tr("Vạch qua đường", "Crosswalk")
        case .signals: return tr("Đèn giao thông", "Traffic light")
        }
    }
    var defaultOn: Bool { self != .signals }
}

enum HazardKind: String {
    case speedCamera, redLightCamera, stop, giveWay, railCrossing, speedBump, pedestrian, trafficSignal, speedSign

    var title: String {
        switch self {
        case .speedCamera: return tr("Camera tốc độ", "Speed camera")
        case .redLightCamera: return tr("Camera đèn đỏ", "Red light camera")
        case .stop: return tr("Biển dừng", "Stop sign")
        case .giveWay: return tr("Nhường đường", "Give way")
        case .railCrossing: return tr("Giao đường sắt", "Railway crossing")
        case .speedBump: return tr("Gờ giảm tốc", "Speed bump")
        case .pedestrian: return tr("Vạch qua đường", "Crosswalk")
        case .trafficSignal: return tr("Đèn giao thông", "Traffic light")
        case .speedSign: return tr("Biển giới hạn tốc độ", "Speed limit sign")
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
    /// Đã có người đối chiếu với văn bản gốc. Chỉ luật trong file mới có thể có.
    let verified: Bool
    let note: String?
    let sourceURL: String?

    /// Luôn hiện và đọc to, không phụ thuộc hai công tắc "luật chưa xác minh": luật đã xác minh,
    /// và thẻ cấm theo giờ trên OpenStreetMap (gắn đúng vào con đường đang đi, nhưng vẫn ghi rõ là chưa đối chiếu).
    var alertsByDefault: Bool { verified || source == .osm }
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
    /// Ghi chú về độ tin cậy của nguồn, ví dụ "Từ OSM, chưa đối chiếu".
    var sourceNote: String? = nil

    /// Đang ở trong đoạn bị cấm xe hoặc một chiều (cấm đỗ không tính): phải luôn còn trên màn hình, ở banner hoặc ở chip.
    var isInsideRestriction: Bool {
        guard let kind = restrictionKind else { return false }
        return kind != .noParking && distance <= 0
    }

    static func == (l: WarningBanner, r: WarningBanner) -> Bool {
        l.id == r.id && l.severity == r.severity && l.title == r.title && l.detail == r.detail
            && l.sourceNote == r.sourceNote
            && Int(l.distance / 5) == Int(r.distance / 5)
    }
}

// MARK: - Mạng

/// Phiên mạng không ghi cache hay cookie xuống đĩa, dùng cho mọi yêu cầu mang chữ bạn tìm hoặc tọa độ
/// (Nominatim, Vietmap, Overpass, link rút gọn). Nhờ vậy nút "Xóa lịch sử" không bỏ sót phản hồi còn nằm trong cache mạng.
enum PrivateSession {
    static let shared = URLSession(configuration: .ephemeral)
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
        return s.replacingOccurrences(of: ".", with: tr(",", ".")) + " km"
    }

    static func duration(_ s: Double) -> String {
        let mins = Int((s / 60).rounded())
        if mins < 60 { return tr("\(max(1, mins)) phút", "\(max(1, mins)) min") }
        return tr("\(mins / 60) giờ \(mins % 60) phút", "\(mins / 60) h \(mins % 60) min")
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
            return String(format: "%.1f", m / 1000).replacingOccurrences(of: ".", with: tr(",", ".")) + tr(" ki lô mét", " kilometers")
        }
        let step: Double = m > 200 ? 50 : 10
        let r = max(10, (m / step).rounded() * step)
        if r >= 1000 { return tr("1,0 ki lô mét", "1 kilometer") }
        return tr("\(Int(r)) mét", "\(Int(r)) meters")
    }

    /// 2500 -> "2,5 tấn"
    static func tons(_ kg: Int) -> String {
        let t = Double(kg) / 1000
        let s = t == t.rounded() ? String(format: "%.0f", t) : String(format: "%.1f", t)
        return s.replacingOccurrences(of: ".", with: tr(",", ".")) + tr(" tấn", " t")
    }

    static func dateTime(_ date: Date) -> String {
        dateTimeFormatter.string(from: date)
    }

    /// Số hiện trên ô tốc độ. Mất GPS thì tốc độ cuối cùng đã cũ (đứng yên), nên hiện "--" thay vì một con số sai.
    static func speed(_ kmh: Double, gpsLost: Bool) -> String {
        gpsLost ? "--" : "\(Int(max(0, kmh).rounded()))"
    }
}
