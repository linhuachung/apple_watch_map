import Foundation
import CoreLocation

/// Phần tử trả về từ Overpass API.
struct OverpassElement: Decodable {
    let type: String
    let id: Int64
    let lat: Double?
    let lon: Double?
    let tags: [String: String]?
    let geometry: [Point]?
    struct Point: Decodable { let lat: Double; let lon: Double }
}

private struct OverpassResponse: Decodable {
    let elements: [OverpassElement]
    let osm3s: Meta?
    /// Overpass có thể trả HTTP 200 kèm lời nhắn "runtime error" khi hết thời gian hoặc bộ nhớ; dữ liệu khi đó thiếu.
    let remark: String?
    struct Meta: Decodable { let timestamp_osm_base: String? }
}

/// Kết quả một lần truy vấn, kèm thời điểm dữ liệu OSM được cập nhật.
struct OverpassResult {
    let elements: [OverpassElement]
    let dataTime: Date?
}

/// Lấy camera, biển báo và giới hạn tốc độ dọc tuyến từ OpenStreetMap (miễn phí, không cần key).
struct OverpassClient {
    static let servers = [
        "https://overpass-api.de/api/interpreter",
        "https://overpass.kumi.systems/api/interpreter",
    ]

    /// Ký tự an toàn trong body form-urlencoded: chỉ chữ và số ASCII, mọi ký tự khác (kể cả tiếng Việt) được mã hóa.
    private static let formSafe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")

    /// - Parameters:
    ///   - includeRestrictions: lấy thêm các đoạn đường có thẻ `*:conditional` (cấm theo giờ).
    ///   - roadNamePattern: biểu thức chính quy tên đường lấy từ file luật; đường khớp tên cũng được lấy.
    func fetch(along points: [CLLocationCoordinate2D],
               includeRestrictions: Bool = false,
               roadNamePattern: String? = nil) async throws -> OverpassResult {
        let pts = points.map { String(format: "%.5f,%.5f", $0.latitude, $0.longitude) }.joined(separator: ",")
        var query = """
        [out:json][timeout:25];
        (
          node(around:30,\(pts))["highway"~"^(speed_camera|stop|give_way|traffic_signals)$"];
          node(around:30,\(pts))["enforcement"];
          node(around:30,\(pts))["railway"="level_crossing"];
          node(around:30,\(pts))["traffic_calming"~"^(bump|hump|table|cushion)$"];
          node(around:25,\(pts))["highway"="crossing"]["crossing"~"^(zebra|marked)$"];
          node(around:30,\(pts))["traffic_sign"];
        )->.n;
        .n out body;
        way(around:15,\(pts))["highway"][~"^maxspeed(:(hgv|motorcycle|motorcar|forward))?$"~"."]->.w;
        .w out geom;
        """
        if includeRestrictions {
            query += """

            way(around:15,\(pts))["highway"][~"^(access|vehicle|motor_vehicle|motorcar|motorcycle|hgv|goods|oneway|parking.*):conditional$"~"."]->.c;
            .c out geom;
            """
            if let pattern = roadNamePattern, !pattern.isEmpty {
                query += """

                way(around:15,\(pts))["highway"]["name"~"\(pattern)",i]->.r;
                .r out geom;
                way(around:15,\(pts))["highway"]["ref"~"\(pattern)",i]->.q;
                .q out geom;
                """
            }
        }
        let encoded = query.addingPercentEncoding(withAllowedCharacters: Self.formSafe) ?? query
        let body = Data("data=\(encoded)".utf8)

        var lastError: Error = URLError(.cannotConnectToHost)
        for server in Self.servers {
            do {
                var req = URLRequest(url: URL(string: server)!)
                req.httpMethod = "POST"
                req.httpBody = body
                req.timeoutInterval = 30
                req.cachePolicy = .reloadIgnoringLocalCacheData   // luôn lấy dữ liệu mới nhất, không dùng bản cũ trong cache
                req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
                req.setValue("VietNavWatch/1.0 (watchOS navigation app)", forHTTPHeaderField: "User-Agent")
                let (data, resp) = try await PrivateSession.shared.data(for: req)
                if let http = resp as? HTTPURLResponse, http.statusCode != 200 {
                    lastError = URLError(.badServerResponse)
                    continue
                }
                let decoded = try JSONDecoder().decode(OverpassResponse.self, from: data)
                if let remark = decoded.remark?.lowercased(),
                   remark.contains("runtime error") || remark.contains("timed out") || remark.contains("out of memory") {
                    lastError = URLError(.timedOut)
                    continue
                }
                return OverpassResult(elements: decoded.elements, dataTime: Self.parseTime(decoded.osm3s?.timestamp_osm_base))
            } catch {
                lastError = error
            }
        }
        throw lastError
    }
}

extension OverpassClient {
    static func parseTime(_ s: String?) -> Date? {
        guard let s else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    /// "QL50" -> ["QL 50", "Quốc lộ 50"]; tên khác -> [].
    static func nationalRoadVariants(_ name: String) -> [String] {
        let t = name.trimmingCharacters(in: .whitespaces)
        guard t.lowercased().hasPrefix("ql") else { return [] }
        let digits = t.dropFirst(2).trimmingCharacters(in: .whitespaces)
        guard let first = digits.first, first.isNumber, digits.allSatisfy({ $0.isLetter || $0.isNumber }) else { return [] }
        return ["QL \(digits)", "Quốc lộ \(digits)"]
    }

    /// Biểu thức chính quy khớp tên đường (hoặc số hiệu) trong file luật, đã thoát ký tự đặc biệt.
    static func namePattern(for rules: [RestrictionRule]) -> String? {
        var names = Set<String>()
        for r in rules {
            for n in r.roadNames {
                names.insert(n)
                // Quốc lộ có thể được vẽ là "QL50" hoặc "Quốc lộ 50": lấy cả hai dạng.
                for v in nationalRoadVariants(n) { names.insert(v) }
            }
        }
        if names.isEmpty { return nil }
        // Trong chuỗi Overpass QL, dấu gạch ngược phải viết đôi để đến được biểu thức chính quy.
        func esc(_ s: String) -> String {
            var out = ""
            for ch in s {
                if ch == "\"" {
                    out.append("\\\"")
                } else {
                    if ".^$|?*+()[]{}\\".contains(ch) { out.append("\\\\") }
                    out.append(ch)
                }
            }
            return out
        }
        return "(" + names.sorted().map(esc).joined(separator: "|") + ")"
    }
}

/// Chuyển dữ liệu OSM thành cảnh báo và vùng giới hạn tốc độ theo tuyến. Chạy ngoài main thread.
enum WarningProcessor {
    static func parseSpeed(_ s: String?) -> Int? {
        guard let s else { return nil }
        let t = s.lowercased()
        guard let n = Int(t.prefix { $0.isNumber }), n > 0 else { return nil }
        return t.contains("mph") ? Int((Double(n) * 1.609).rounded()) : n
    }

    /// Giới hạn tốc độ theo loại xe.
    /// Xe tải chỉ nhận số ghi riêng cho xe tải (`maxspeed:hgv`). Số chung `maxspeed` thường là số của ô tô; nếu cứ dùng thì
    /// xe tải có thể bị báo giới hạn cao hơn mức được phép và không bao giờ bị cảnh báo quá tốc độ. Không có số riêng thì không hiện số.
    static func limitKeys(for vehicle: VehicleType) -> [String] {
        switch vehicle {
        case .motorcycle: return ["maxspeed:motorcycle", "maxspeed", "maxspeed:forward"]
        case .car: return ["maxspeed:motorcar", "maxspeed", "maxspeed:forward"]
        case .truck: return ["maxspeed:hgv"]
        }
    }

    static func limit(from tags: [String: String], vehicle: VehicleType) -> Int? {
        for k in limitKeys(for: vehicle) { if let v = parseSpeed(tags[k]) { return v } }
        return nil
    }

    static func classify(_ e: OverpassElement, vehicle: VehicleType) -> Hazard? {
        guard e.type == "node", let lat = e.lat, let lon = e.lon, let t = e.tags else { return nil }
        let lim = limit(from: t, vehicle: vehicle)
        var kind: HazardKind?
        if t["highway"] == "speed_camera" || t["enforcement"] == "maxspeed" || t["enforcement"] == "average_speed" {
            kind = .speedCamera
        } else if let en = t["enforcement"], en == "traffic_signals" || en == "red_light" {
            kind = .redLightCamera
        } else if t["enforcement"] != nil {
            kind = .speedCamera
        } else if t["highway"] == "stop" {
            kind = .stop
        } else if t["highway"] == "give_way" {
            kind = .giveWay
        } else if t["railway"] == "level_crossing" {
            kind = .railCrossing
        } else if let c = t["traffic_calming"], ["bump", "hump", "table", "cushion"].contains(c) {
            kind = .speedBump
        } else if t["highway"] == "crossing" {
            kind = .pedestrian
        } else if t["highway"] == "traffic_signals" {
            kind = .trafficSignal
        } else if t["traffic_sign"] != nil, lim != nil {
            kind = .speedSign
        }
        guard let k = kind else { return nil }
        return Hazard(id: e.id, kind: k, lat: lat, lon: lon, limit: lim)
    }

    private struct WayLimit {
        let coords: [CLLocationCoordinate2D]
        let limit: Int
        let minLat: Double, maxLat: Double, minLon: Double, maxLon: Double
    }

    static func process(_ elements: [OverpassElement],
                        path: RoutePath,
                        vehicle: VehicleType,
                        from: Double,
                        to: Double,
                        sampleStep: Double = 40) -> (hazards: [RouteHazard], zones: [SpeedZone]) {
        // 1. Cảnh báo: gắn mỗi vật thể vào vị trí dọc tuyến, bỏ cái nằm quá xa tuyến.
        var seen = Set<Int64>()
        var hazards: [RouteHazard] = []
        for e in elements {
            guard let h = classify(e, vehicle: vehicle), !seen.contains(h.id) else { continue }
            let pr = path.nearest(h.coordinate, from: from - 300, to: to + 300)
            let maxOff: Double = (h.kind == .pedestrian || h.kind == .trafficSignal) ? 25 : 35
            guard pr.distance <= maxOff else { continue }
            seen.insert(h.id)
            hazards.append(RouteHazard(hazard: h, along: pr.along))
        }
        hazards.sort { $0.along < $1.along }

        // 2. Giới hạn tốc độ: lấy mẫu dọc tuyến, tìm đoạn đường có maxspeed gần nhất và cùng hướng.
        var ways: [WayLimit] = []
        for e in elements where e.type == "way" {
            guard let tags = e.tags, let lim = limit(from: tags, vehicle: vehicle),
                  let g = e.geometry, g.count >= 2 else { continue }
            let cs = g.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
            ways.append(WayLimit(coords: cs, limit: lim,
                                 minLat: g.map(\.lat).min()!, maxLat: g.map(\.lat).max()!,
                                 minLon: g.map(\.lon).min()!, maxLon: g.map(\.lon).max()!))
        }

        var samples: [(s: Double, limit: Int?)] = []
        let pad = 0.0003   // ~33 m
        var s = from
        while s < to {
            let c = path.coordinate(atDistance: s)
            let rb = path.bearing(atDistance: s)
            var best: (d: Double, limit: Int)?
            for w in ways {
                if c.latitude < w.minLat - pad || c.latitude > w.maxLat + pad ||
                    c.longitude < w.minLon - pad || c.longitude > w.maxLon + pad { continue }
                for i in 0..<(w.coords.count - 1) {
                    let r = Geo.pointToSegment(c, w.coords[i], w.coords[i + 1])
                    guard r.distance < 22 else { continue }
                    let diff = Geo.absDiff(r.bearing, rb)
                    guard diff < 30 || diff > 150 else { continue }   // bỏ đường cắt ngang
                    if best == nil || r.distance < best!.d { best = (r.distance, w.limit) }
                }
            }
            samples.append((s, best?.limit))
            s += sampleStep
        }

        var zones: [SpeedZone] = []
        var cur: (start: Double, limit: Int)?
        var gap = 0
        for (pos, lim) in samples {
            if let lim {
                gap = 0
                if let c = cur, c.limit == lim { continue }
                if let c = cur { zones.append(SpeedZone(start: c.start, end: pos, limit: c.limit)) }
                cur = (pos, lim)
            } else {
                gap += 1
                // Cho phép hụt dữ liệu ngắn (ngã tư) mà không mất biển.
                if gap > 4, let c = cur {
                    zones.append(SpeedZone(start: c.start, end: pos - 4 * sampleStep, limit: c.limit))
                    cur = nil
                }
            }
        }
        if let c = cur { zones.append(SpeedZone(start: c.start, end: to, limit: c.limit)) }
        return (hazards, zones)
    }
}
