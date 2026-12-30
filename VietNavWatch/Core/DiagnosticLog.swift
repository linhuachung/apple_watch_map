import Foundation

// Nhật ký chẩn đoán: để người dùng tự xuất và gửi khi gặp lỗi. Mặc định TẮT (công tắc "Nhật ký chẩn đoán" trong Cài đặt).
//
// Quyền riêng tư được đảm bảo bằng kiểu dữ liệu, không bằng việc nhớ lọc:
// - Mỗi dòng chỉ gồm thời điểm, MỘT tên sự kiện thuộc danh sách cố định (`DiagEvent`) và tối đa một số nguyên nhỏ.
// - Không có tham số chuỗi tự do, nên không thể ghi tọa độ, địa chỉ, tên địa điểm, tên đường hay chữ đã tìm.
// - Nhật ký chỉ nằm trên máy, không tự gửi đi đâu, không vào bản sao lưu; chỉ rời máy khi người dùng bấm xuất.
// - Giới hạn số dòng (`maxEntries`), dòng cũ nhất bị bỏ trước.

/// Các sự kiện được phép ghi. Thêm sự kiện mới là thêm một case, không phải thêm chuỗi.
enum DiagEvent: String, Codable, CaseIterable {
    case logEnabled
    case navStart, navStop, navArrived
    /// Giá trị: số phút còn lại của tuyến mới (làm tròn) khi có.
    case fasterRouteSwitched, switchUndone
    case offRoute, backOnRoute
    case rerouteStart, rerouteOk, rerouteFail
    case warningsSuspended, warningsResumed
    case hazardSpoken, hazardHapticFallback
    case restrictionSpoken, restrictionHapticFallback
    /// Đến lúc báo nhưng giọng tắt hoặc máy không có giọng của ngôn ngữ này: chỉ có rung và chữ, không có tiếng.
    case hazardNoVoice, restrictionNoVoice
    case dataChunkFailed, dataChunkRecovered
    case gpsLost
    case rulesRefreshOk, rulesRefreshFail
}

struct DiagEntry: Codable, Equatable {
    let time: Date
    let event: DiagEvent
    /// Số nguyên nhỏ (đếm, số phút). Không bao giờ là tọa độ hay khoảng cách chính xác.
    let value: Int?
}

@MainActor
final class DiagnosticLog {
    static let maxEntries = 300
    static let maxValue = 99_999

    /// Bản dùng chung của app. Chỉ ghi khi `enabled` (đặt theo công tắc trong Cài đặt).
    static let shared = DiagnosticLog(fileURL: DiagnosticLog.defaultFileURL(), capacity: DiagnosticLog.maxEntries)

    var enabled = false
    private(set) var entries: [DiagEntry] = []

    private let fileURL: URL?
    private let capacity: Int

    /// `fileURL` nil: chỉ giữ trong bộ nhớ (dùng trong test). `capacity` mặc định bằng `maxEntries`.
    init(fileURL: URL?, capacity: Int = 300) {
        self.fileURL = fileURL
        self.capacity = max(1, capacity)
        load()
    }

    var count: Int { entries.count }

    func record(_ event: DiagEvent, _ value: Int? = nil, at date: Date = Date()) {
        guard enabled else { return }
        let v = value.map { min(max($0, 0), Self.maxValue) }
        entries.append(DiagEntry(time: date, event: event, value: v))
        if entries.count > capacity { entries.removeFirst(entries.count - capacity) }
        save()
    }

    func clear() {
        entries = []
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
    }

    // MARK: Xuất

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss'Z'"
        return f
    }()

    /// Một dòng: `2026-12-30T10:15:03Z offRoute` hoặc `... fasterRouteSwitched 6`.
    static func line(for e: DiagEntry) -> String {
        var s = "\(timeFormatter.string(from: e.time)) \(e.event.rawValue)"
        if let v = e.value { s += " \(v)" }
        return s
    }

    /// Chỉ giữ ký tự an toàn cho nhãn bản dựng ("1.0 (12) · abc1234"); không nhận chữ tự do dài.
    static func sanitizedBuild(_ s: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .()_-")
        return String(s.filter { allowed.contains($0) }.prefix(40))
    }

    /// Văn bản để người dùng xuất tay. Đầu bài gồm bản dựng, ngôn ngữ, loại xe; phần còn lại là các dòng sự kiện.
    func exportText(build: String, lang: Lang, vehicle: VehicleType) -> String {
        var lines = [
            "VietNav diagnostic log (no coordinates, addresses, place names or search text)",
            "build: \(Self.sanitizedBuild(build))",
            "language: \(lang.rawValue)",
            "vehicle: \(vehicle.rawValue)",
            "entries: \(entries.count)",
            "---",
        ]
        lines.append(contentsOf: entries.map(Self.line(for:)))
        return lines.joined(separator: "\n")
    }

    // MARK: Lưu trên máy

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL),
              let list = try? JSONDecoder().decode([DiagEntry].self, from: data) else { return }
        entries = Array(list.suffix(capacity))
    }

    private func save() {
        guard let fileURL, let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
        excludeFromBackup(fileURL)
    }

    /// Nhật ký chỉ để người dùng tự xuất: không cho vào bản sao lưu iCloud hay máy tính. Ghi atomic tạo file mới
    /// nên phải đặt lại sau mỗi lần lưu.
    private func excludeFromBackup(_ url: URL) {
        var target = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? target.setResourceValues(values)
    }

    private nonisolated static func defaultFileURL() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("diagnostic-log.json")
    }
}
