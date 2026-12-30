import Foundation
import Combine

// MARK: - Mô hình file luật

struct RuleWindow: Codable, Hashable {
    let days: [Int]          // 1 = thứ Hai ... 7 = Chủ nhật
    let from: String         // "06:00"
    let to: String           // "21:00"
}

struct RestrictionRule: Codable, Identifiable, Hashable {
    let id: String
    let city: String
    /// Tên đường hoặc số hiệu (ví dụ "Nguyễn Văn Linh", "QL50"), so khớp không phân biệt dấu và hoa thường.
    let roadNames: [String]
    /// "motorcycle", "car", "truck"
    let vehicles: [String]
    let minWeightKg: Int?
    /// "vehicleBan" hoặc "noParking"
    let kind: String
    let windows: [RuleWindow]
    /// Đoạn đường áp dụng theo văn bản, để người dùng tự đối chiếu.
    let segment: String?
    let note: String?
    let sourceTitle: String?
    let sourceURL: String?
    /// Chỉ true khi đã đối chiếu với văn bản gốc còn hiệu lực.
    var verified: Bool
    let effectiveFrom: String?   // yyyy-MM-dd
    let expires: String?         // yyyy-MM-dd

    var restrictionKind: RestrictionKind { kind == "noParking" ? .noParking : .vehicleBan }

    var schedule: Schedule? {
        var ws: [TimeWindow] = []
        for w in windows {
            guard let a = ConditionalParser.minutes(w.from), let b = ConditionalParser.minutes(w.to) else { continue }
            ws.append(TimeWindow(days: Set(w.days), start: a, end: b))
        }
        return ws.isEmpty ? nil : Schedule(windows: ws)
    }

    /// `cargoKg`: tải trọng chuyên chở của xe tải (so với `minWeightKg`). Tổng trọng lượng xe không dùng ở đây.
    func appliesTo(_ vehicle: VehicleType, cargoKg: Int, on date: Date) -> Bool {
        guard vehicles.contains(vehicle.rawValue) else { return false }
        if vehicle == .truck, let m = minWeightKg, cargoKg < m { return false }
        let today = Fmt.dayFormatter.string(from: date)
        if let from = effectiveFrom, today < from { return false }
        if let to = expires, today > to { return false }
        return true
    }
}

/// Quy định theo khu vực (không gắn được vào một con đường cụ thể). Chỉ để người dùng tham khảo.
struct ZoneNote: Codable, Identifiable, Hashable {
    let id: String
    let city: String
    let title: String
    let text: String
    let sourceTitle: String?
    let sourceURL: String?
    var verified: Bool
}

struct RuleFile: Codable {
    let version: Int
    let updated: String
    var rules: [RestrictionRule]
    var zones: [ZoneNote]?

    /// File tải qua mạng (và bản cache của nó) chưa được ký, nên không tự nhận được là "đã xác minh".
    /// Chỉ giữ cờ cho mục giống hệt một mục đã xác minh trong bản gói kèm app.
    func trusting(onlyFrom bundled: RuleFile?) -> RuleFile {
        var f = self
        f.rules = rules.map { item in
            var r = item
            if r.verified, bundled?.rules.contains(r) != true { r.verified = false }
            return r
        }
        f.zones = zones?.map { item in
            var z = item
            if z.verified, bundled?.zones?.contains(z) != true { z.verified = false }
            return z
        }
        return f
    }
}

// MARK: - Chuẩn hóa tên đường

enum RoadName {
    /// "Đường Nguyễn Văn Linh" -> "nguyen van linh"; "Quốc lộ 50" và "QL50" -> "ql50".
    static func normalize(_ s: String) -> String {
        var t = s.lowercased()
        // Tước loại đường khi còn dấu, để "Phó Đức Chính" và "Phổ Quang" không bị nhầm với "Phố ...".
        for prefix in ["đường ", "phố ", "đại lộ ", "xa lộ "] where t.hasPrefix(prefix) {
            t = String(t.dropFirst(prefix.count))
        }
        t = t.folding(options: [.diacriticInsensitive], locale: Locale(identifier: "vi_VN"))
        t = t.replacingOccurrences(of: "đ", with: "d")
        t = t.replacingOccurrences(of: ".", with: " ")
        t = t.replacingOccurrences(of: "quoc lo ", with: "ql")
        t = t.replacingOccurrences(of: "ql ", with: "ql")
        // Không tước "ngo ", "hem ", "duong ": "Ngô Quyền", "Dương Bá Trạc" sẽ mất họ. Loại đường đã được tước ở trên khi còn dấu.
        return t.split(separator: " ").joined(separator: " ")
    }
}

// MARK: - Kho luật: gói sẵn trong app, tự cập nhật từ máy chủ, lưu bản cache

@MainActor
final class RuleStore: ObservableObject {
    @Published private(set) var rules: [RestrictionRule] = []
    @Published private(set) var zones: [ZoneNote] = []
    @Published private(set) var updated: String = ""
    @Published private(set) var lastFetched: Date?
    @Published private(set) var status: String = ""

    private let cacheURL: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("restrictions-cache.json")
    }()

    init() {
        loadLocal()
    }

    private var currentVersion = 0

    private func apply(_ f: RuleFile) {
        currentVersion = f.version
        rules = f.rules
        zones = f.zones ?? []
        updated = f.updated
    }

    /// Nạp cả bản cache lẫn bản gói trong app, dùng bản có version cao hơn (cùng version thì ngày cập nhật mới hơn).
    /// Nhờ vậy sau khi cập nhật app mà chưa có mạng, bản cache cũ không đè bản mới trong gói.
    private func loadLocal() {
        var cached: RuleFile?
        if let data = try? Data(contentsOf: cacheURL), let f = try? JSONDecoder().decode(RuleFile.self, from: data) {
            cached = f.trusting(onlyFrom: bundledFile)
        }
        if let best = Self.pickBest(bundled: bundledFile, cache: cached) { apply(best) }
    }

    /// Chọn bản dùng: version cao hơn thắng, cùng version thì ngày cập nhật mới hơn; bằng nhau hoàn toàn thì bản gói trong app
    /// (đi cùng bản dựng, được tin theo cờ ghi trong file) thắng bản cache.
    nonisolated static func pickBest(bundled: RuleFile?, cache: RuleFile?) -> RuleFile? {
        guard let cache else { return bundled }
        guard let bundled else { return cache }
        return (cache.version, cache.updated) > (bundled.version, bundled.updated) ? cache : bundled
    }

    /// Bản luật gói trong app: đi cùng bản dựng nên được tin theo đúng cờ ghi trong file.
    private let bundledFile: RuleFile? = {
        guard let url = Bundle.main.url(forResource: "restrictions", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(RuleFile.self, from: data)
    }()

    /// Tải bản luật mới nhất. Chỉ nhận nếu giải mã được và có ít nhất một luật, tránh ghi đè bằng file hỏng.
    func refresh(urlString: String, force: Bool = false) async {
        if !force, let t = lastFetched, Date().timeIntervalSince(t) < 3600 { return }
        guard let url = URL(string: urlString), url.scheme?.lowercased() == "https" else {
            status = tr("Địa chỉ file luật không hợp lệ", "Invalid rules file address")
            DiagnosticLog.shared.record(.rulesRefreshFail)
            return
        }
        status = tr("Đang cập nhật luật…", "Updating rules…")
        do {
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 20
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let f = try JSONDecoder().decode(RuleFile.self, from: data).trusting(onlyFrom: bundledFile)
            guard !f.rules.isEmpty else { throw URLError(.cannotParseResponse) }
            // Không lùi về bản cũ hơn bản đang dùng.
            guard (f.version, f.updated) >= (currentVersion, updated) else { throw URLError(.cannotParseResponse) }
            apply(f)
            try? data.write(to: cacheURL, options: .atomic)
            lastFetched = Date()
            status = tr("Đã cập nhật \(Fmt.clock(Date()))", "Updated \(Fmt.clock(Date()))")
            DiagnosticLog.shared.record(.rulesRefreshOk)
        } catch {
            status = tr("Chưa cập nhật được, đang dùng bản đã lưu", "Update failed, using saved rules")
            DiagnosticLog.shared.record(.rulesRefreshFail)
        }
    }
}
