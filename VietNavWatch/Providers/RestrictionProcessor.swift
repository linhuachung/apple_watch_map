import Foundation
import CoreLocation

/// Tìm các đoạn của tuyến có hạn chế theo giờ, từ thẻ `*:conditional` của OSM và từ file luật.
/// Chạy ngoài main thread. Việc "hôm nay, giờ này có đang cấm không" được đánh giá sau, theo thời điểm xe tới đoạn đó.
enum RestrictionProcessor {
    private struct WayGeo {
        let id: Int64
        let tags: [String: String]
        let coords: [CLLocationCoordinate2D]
        let minLat: Double, maxLat: Double, minLon: Double, maxLon: Double
    }

    private struct Span {
        var start: Double
        var end: Double
        /// true nếu tuyến đi cùng chiều với chiều vẽ của đường trong OSM.
        var forward: Bool
    }

    /// Khóa thẻ cấm theo loại xe, từ cụ thể đến chung (OSM: khóa cụ thể hơn thì ưu tiên).
    /// `grossKg`: tổng trọng lượng xe cả hàng, quyết định có áp thẻ `hgv` hay không (không phải tải trọng chuyên chở).
    static func banKeys(for vehicle: VehicleType, grossKg: Int) -> [String] {
        switch vehicle {
        case .motorcycle: return ["motorcycle", "motor_vehicle", "vehicle", "access"]
        case .car: return ["motorcar", "motor_vehicle", "vehicle", "access"]
        case .truck:
            // `hgv` trong OSM là xe tải nặng (từ 3,5 t); xe nhẹ hơn chỉ chịu `goods` và các khóa chung.
            return (grossKg >= TruckWeights.osmHeavyKg ? ["hgv"] : []) + ["goods", "motor_vehicle", "vehicle", "access"]
        }
    }

    static func process(elements: [OverpassElement],
                        path: RoutePath,
                        vehicle: VehicleType,
                        cargoKg: Int,
                        grossKg: Int,
                        rules: [RestrictionRule],
                        now: Date,
                        from: Double,
                        to: Double) -> [RouteRestriction] {
        // Gom các đoạn đường (way) duy nhất.
        var seen = Set<Int64>()
        var ways: [WayGeo] = []
        for e in elements where e.type == "way" {
            guard let tags = e.tags, let g = e.geometry, g.count >= 2, !seen.contains(e.id) else { continue }
            seen.insert(e.id)
            ways.append(WayGeo(id: e.id, tags: tags,
                               coords: g.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) },
                               minLat: g.map(\.lat).min()!, maxLat: g.map(\.lat).max()!,
                               minLon: g.map(\.lon).min()!, maxLon: g.map(\.lon).max()!))
        }

        // Luật trong file lọc theo tải trọng chuyên chở; thẻ OSM `hgv` lọc theo tổng trọng lượng.
        let applicable = rules.filter { $0.appliesTo(vehicle, cargoKg: cargoKg, on: now) && $0.schedule != nil }
        var ruleNames: [(rule: RestrictionRule, names: Set<String>)] = []
        for r in applicable { ruleNames.append((r, Set(r.roadNames.map { RoadName.normalize($0) }))) }

        var out: [RouteRestriction] = []
        let keys = banKeys(for: vehicle, grossKg: grossKg)

        for w in ways {
            var found: [(kind: RestrictionKind, sched: Schedule, note: String?, needsDirection: Bool, value: String)] = []

            // 1. Cấm xe theo giờ (khóa cụ thể nhất có thẻ conditional).
            for k in keys {
                guard let raw = w.tags["\(k):conditional"] else { continue }
                var windows: [TimeWindow] = []
                for entry in ConditionalParser.parse(raw) where entry.value == "no" || entry.value == "private" {
                    windows.append(contentsOf: entry.schedule.windows)
                }
                if !windows.isEmpty {
                    found.append((kind: .vehicleBan, sched: Schedule(windows: windows), note: nil, needsDirection: false, value: "no"))
                }
                break   // đã có khóa cụ thể hơn, bỏ qua khóa chung hơn
            }

            // 2. Đường một chiều theo giờ.
            if let raw = w.tags["oneway:conditional"] {
                for entry in ConditionalParser.parse(raw) where ["yes", "-1", "true", "1"].contains(entry.value) {
                    found.append((kind: .oneWay, sched: entry.schedule, note: tr("Một chiều theo giờ", "Timed one-way"), needsDirection: true, value: entry.value))
                }
            }

            // 3. Cấm đỗ xe theo giờ.
            // Gộp mọi thẻ parking:*:conditional (hai bên đường) thành một mục, để mã định danh không bị trùng.
            var parkingWindows: [TimeWindow] = []
            for (k, raw) in w.tags.sorted(by: { $0.key < $1.key }) where k.hasPrefix("parking:") && k.hasSuffix(":conditional") {
                for entry in ConditionalParser.parse(raw)
                where ["no_parking", "no_stopping", "no_standing", "no"].contains(entry.value) {
                    parkingWindows.append(contentsOf: entry.schedule.windows)
                }
            }
            if !parkingWindows.isEmpty {
                found.append((kind: .noParking, sched: Schedule(windows: parkingWindows), note: nil, needsDirection: false, value: "no_parking"))
            }

            if !found.isEmpty {
                let spans = routeSpans(of: w, path: path, from: from, to: to, needDirection: found.contains { $0.needsDirection })
                for s in spans {
                    for f in found {
                        if f.kind == .oneWay {
                            // "yes": chỉ đi theo chiều vẽ; "-1": chỉ đi ngược chiều vẽ. Đi đúng chiều thì không có gì để cảnh báo.
                            let against = (f.value == "-1") ? s.forward : !s.forward
                            guard against else { continue }
                        }
                        out.append(RouteRestriction(
                            id: "osm-\(w.id)-\(f.kind.rawValue)-\(Int(s.start / 40))",
                            kind: f.kind, schedule: f.sched,
                            startAlong: s.start, endAlong: s.end,
                            roadName: w.tags["name"],
                            source: .osm, verified: false,
                            note: f.note, sourceURL: nil))
                    }
                }
            }

            // 4. Luật trong file, so khớp theo tên hoặc số hiệu đường.
            if !ruleNames.isEmpty {
                var names = Set<String>()
                if let n = w.tags["name"] { names.insert(RoadName.normalize(n)) }
                if let r = w.tags["ref"] { for p in r.split(separator: ";") { names.insert(RoadName.normalize(String(p))) } }
                let matched = ruleNames.filter { !$0.names.isDisjoint(with: names) }
                if !matched.isEmpty {
                    let spans = routeSpans(of: w, path: path, from: from, to: to, needDirection: false)
                    for s in spans {
                        for m in matched {
                            guard let sched = m.rule.schedule else { continue }
                            var note = m.rule.segment.map { tr("Đoạn: \($0)", "Segment: \($0)") }
                            if let n = m.rule.note { note = [note, n].compactMap { $0 }.joined(separator: ". ") }
                            out.append(RouteRestriction(
                                id: "rule-\(m.rule.id)-\(w.id)-\(Int(s.start / 40))",
                                kind: m.rule.restrictionKind, schedule: sched,
                                startAlong: s.start, endAlong: s.end,
                                roadName: w.tags["name"] ?? m.rule.roadNames.first,
                                source: .rules, verified: m.rule.verified,
                                note: note, sourceURL: m.rule.sourceURL))
                        }
                    }
                }
            }
        }

        out.sort { $0.startAlong < $1.startAlong }
        return mergeAdjacent(out)
    }

    /// Gộp các đoạn liền kề cùng loại, cùng nguồn gốc (một con đường bị chia thành nhiều way).
    private static func mergeAdjacent(_ list: [RouteRestriction]) -> [RouteRestriction] {
        var out: [RouteRestriction] = []
        for r in list {
            if let i = out.lastIndex(where: {
                $0.kind == r.kind && $0.source == r.source && $0.schedule == r.schedule &&
                    $0.verified == r.verified && $0.note == r.note && $0.sourceURL == r.sourceURL &&
                    r.startAlong <= $0.endAlong + 60 && r.startAlong >= $0.startAlong
            }) {
                let m = out[i]
                out[i] = RouteRestriction(id: m.id, kind: m.kind, schedule: m.schedule,
                                          startAlong: m.startAlong, endAlong: max(m.endAlong, r.endAlong),
                                          roadName: m.roadName ?? r.roadName, source: m.source, verified: m.verified,
                                          note: m.note ?? r.note, sourceURL: m.sourceURL ?? r.sourceURL)
            } else {
                out.append(r)
            }
        }
        return out
    }

    /// Các đoạn của tuyến chạy dọc theo `way` (cách <14 m, cùng hoặc ngược hướng, bỏ đường cắt ngang).
    private static func routeSpans(of w: WayGeo, path: RoutePath, from: Double, to: Double, needDirection: Bool) -> [Span] {
        let step = 20.0
        let pad = 0.00015   // ~17 m
        var spans: [Span] = []
        var cur: Span?
        var gap = 0
        var s = max(0, from)
        let end = min(path.length, to)
        while s <= end {
            let c = path.coordinate(atDistance: s)
            var hit: Bool?   // nil = không nằm trên way, true/false = đi cùng/ngược chiều way
            if c.latitude >= w.minLat - pad && c.latitude <= w.maxLat + pad &&
                c.longitude >= w.minLon - pad && c.longitude <= w.maxLon + pad {
                let rb = path.bearing(atDistance: s)
                var best: (d: Double, fwd: Bool)?
                for i in 0..<(w.coords.count - 1) {
                    let r = Geo.pointToSegment(c, w.coords[i], w.coords[i + 1])
                    guard r.distance < 14 else { continue }
                    let diff = Geo.absDiff(r.bearing, rb)
                    guard diff < 35 || diff > 145 else { continue }
                    if best == nil || r.distance < best!.d { best = (r.distance, diff < 35) }
                }
                hit = best?.fwd
            }
            if let fwd = hit {
                gap = 0
                if var c0 = cur {
                    c0.end = s
                    cur = c0
                } else {
                    cur = Span(start: s, end: s, forward: fwd)
                }
            } else if cur != nil {
                gap += 1
                if gap > 1 {
                    if let c0 = cur, c0.end - c0.start >= 20 || !needDirection { spans.append(c0) }
                    cur = nil
                    gap = 0
                }
            }
            s += step
        }
        if let c0 = cur, c0.end - c0.start >= 20 || !needDirection { spans.append(c0) }
        return spans
    }
}
