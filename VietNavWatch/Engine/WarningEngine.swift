import Foundation
import Combine
import CoreLocation

/// Quản lý dữ liệu cảnh báo dọc tuyến (tải theo từng đoạn 10 km) và phát cảnh báo khi đến gần.
@MainActor
final class WarningEngine: ObservableObject {
    @Published private(set) var currentLimit: Int?
    @Published private(set) var speeding = false
    @Published private(set) var banner: WarningBanner?
    /// Tối đa hai cảnh báo kế tiếp, vẽ thành dải chip nhỏ dưới banner chính.
    @Published private(set) var upcoming: [WarningBanner] = []
    /// Vài cảnh báo phía trước để vẽ lên bản đồ.
    @Published private(set) var nearby: [RouteHazard] = []
    @Published private(set) var dataStatus: String = ""
    /// Thời điểm dữ liệu OpenStreetMap được cập nhật (lấy từ máy chủ Overpass).
    @Published private(set) var osmDataTime: Date?
    /// Số đoạn có hạn chế theo giờ tìm thấy trên tuyến, để hiện cho người dùng biết tính năng đang hoạt động.
    @Published private(set) var restrictionCount = 0

    private let settings: AppSettings
    private let voice: VoiceGuide
    private let rules: RuleStore
    private let client = OverpassClient()

    private var hazards: [RouteHazard] = []
    private var zones: [SpeedZone] = []
    private var restrictions: [RouteRestriction] = []
    private var alerted = Set<Int64>()
    private var alertedRestrictions = Set<String>()
    private var loadTask: Task<Void, Never>?
    private var currentAlong = 0.0
    private var secondsPerMeter = 0.12
    private var lastSpeedAlert = Date.distantPast
    private var generation = 0
    /// Tổng chiều dài (m) các đoạn không tải được dữ liệu cảnh báo, để báo rõ "thiếu dữ liệu" thay vì im lặng.
    private var missingMeters = 0.0
    private var loadingNow = false

    init(settings: AppSettings, voice: VoiceGuide, rules: RuleStore) {
        self.settings = settings
        self.voice = voice
        self.rules = rules
    }

    // MARK: Nạp dữ liệu

    func start(route: NavRoute, vehicle: VehicleType) {
        stop()
        generation += 1
        let gen = generation
        let path = route.path
        secondsPerMeter = route.path.length > 0 ? route.duration / route.path.length : 0.12
        missingMeters = 0
        loadingNow = true
        refreshStatus()

        // Chụp trước các giá trị cần dùng trong Task (đang ở main actor).
        let restrictionsOn = settings.restrictionsEnabled
        let weight = settings.truckWeightKg
        let ruleSnapshot = rules.rules
        let pattern = restrictionsOn ? OverpassClient.namePattern(for: ruleSnapshot) : nil
        let now = Date()

        loadTask = Task { [weak self] in
            var start = 0.0
            var skipped: [(from: Double, to: Double)] = []
            while start < path.length {
                guard !Task.isCancelled else { return }
                // Đoạn đầu ngắn để có cảnh báo sớm và ít bị Overpass hết thời gian; các đoạn sau dài hơn.
                let chunk = start == 0 ? 3_000.0 : 5_000.0
                let end = min(path.length, start + chunk)

                // Chỉ tải đoạn kế tiếp khi còn cách < 5 km.
                while let engine = self, start - engine.currentAlong > 5_000 {
                    try? await Task.sleep(for: .seconds(5))
                    if Task.isCancelled { return }
                }
                guard let engine = self, engine.generation == gen else { return }

                var ok = false
                for attempt in 1...3 {
                    ok = await engine.loadChunk(gen: gen, path: path, vehicle: vehicle, from: start, to: end,
                                              restrictionsOn: restrictionsOn, weight: weight,
                                              ruleSnapshot: ruleSnapshot, pattern: pattern, now: now)
                    if ok || Task.isCancelled { break }
                    // Giãn dần 8, 16 giây khi máy chủ báo bận.
                    try? await Task.sleep(for: .seconds(8 * attempt))
                }
                guard !Task.isCancelled, engine.generation == gen else { return }
                if ok {
                    engine.loadingNow = false
                } else {
                    skipped.append((from: start, to: end))
                    engine.missingMeters += end - start
                }
                engine.refreshStatus()
                start = end
            }

            // Thử lại các đoạn bị bỏ (mất sóng thoáng qua) vài lần, mỗi lần cách 30 giây.
            var round = 0
            while !skipped.isEmpty, round < 4 {
                round += 1
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled, let engine = self, engine.generation == gen else { return }
                var still: [(from: Double, to: Double)] = []
                for s in skipped where s.to > engine.currentAlong {      // đoạn đã đi qua thì không cần nữa
                    let ok = await engine.loadChunk(gen: gen, path: path, vehicle: vehicle, from: s.from, to: s.to,
                                                  restrictionsOn: restrictionsOn, weight: weight,
                                                  ruleSnapshot: ruleSnapshot, pattern: pattern, now: now)
                    guard engine.generation == gen else { return }
                    if ok { engine.missingMeters = max(0, engine.missingMeters - (s.to - s.from)) } else { still.append(s) }
                }
                skipped = still
                engine.refreshStatus()
            }
            guard let engine = self, engine.generation == gen else { return }
            engine.loadingNow = false
            engine.refreshStatus()
        }
    }

    /// Tải và gộp dữ liệu của một đoạn tuyến. Trả về false khi lỗi mạng hoặc máy chủ (để thử lại);
    /// trả về true khi xong hoặc khi lượt dẫn đường này đã bị thay.
    private func loadChunk(gen: Int, path: RoutePath, vehicle: VehicleType, from: Double, to: Double,
                           restrictionsOn: Bool, weight: Int, ruleSnapshot: [RestrictionRule],
                           pattern: String?, now: Date) async -> Bool {
        let pts = path.sampled(from: from - 200, to: to + 200, step: 150)
        do {
            let fetched = try await client.fetch(along: pts, includeRestrictions: restrictionsOn,
                                                 roadNamePattern: pattern)
            let elements = fetched.elements
            let result = await Task.detached(priority: .utility) { () -> ([RouteHazard], [SpeedZone], [RouteRestriction]) in
                let base = WarningProcessor.process(elements, path: path, vehicle: vehicle, from: from, to: to)
                let limits: [RouteRestriction] = restrictionsOn
                    ? RestrictionProcessor.process(elements: elements, path: path, vehicle: vehicle,
                                                   weightKg: weight, rules: ruleSnapshot, now: now,
                                                   from: from, to: to)
                    : []
                return (base.hazards, base.zones, limits)
            }.value
            guard generation == gen else { return true }
            merge(result.0, result.1, result.2)
            let t: Date? = fetched.dataTime
            if let t { osmDataTime = max(osmDataTime ?? t, t) }
            return true
        } catch {
            return false
        }
    }

    private func refreshStatus() {
        if missingMeters > 0 {
            dataStatus = "Thiếu cảnh báo \(Fmt.distance(missingMeters))"
        } else if loadingNow {
            dataStatus = "Đang tải cảnh báo…"
        } else {
            dataStatus = ""
        }
    }

    func stop() {
        loadTask?.cancel()
        loadTask = nil
        generation += 1
        hazards = []
        zones = []
        restrictions = []
        alerted = []
        alertedRestrictions = []
        currentLimit = nil
        speeding = false
        banner = nil
        upcoming = []
        nearby = []
        currentAlong = 0
        dataStatus = ""
        missingMeters = 0
        loadingNow = false
        restrictionCount = 0
    }

    private func merge(_ newHazards: [RouteHazard], _ newZones: [SpeedZone], _ newRestrictions: [RouteRestriction]) {
        let known = Set(hazards.map(\.id))
        hazards.append(contentsOf: newHazards.filter { !known.contains($0.id) })
        hazards.sort { $0.along < $1.along }
        zones.append(contentsOf: newZones)
        zones.sort { $0.start < $1.start }

        for r in newRestrictions {
            // Đoạn nằm ở ranh giới hai lần tải có thể bị tìm thấy hai lần.
            let dup = restrictions.contains {
                $0.kind == r.kind && $0.source == r.source && $0.schedule == r.schedule &&
                    $0.startAlong < r.endAlong && r.startAlong < $0.endAlong
            }
            if !dup { restrictions.append(r) }
        }
        restrictions.sort { $0.startAlong < $1.startAlong }
        restrictionCount = restrictions.count
    }

    // MARK: Cập nhật theo vị trí

    func update(along: Double, speedKmh: Double) {
        currentAlong = along

        // Giới hạn tốc độ hiện tại và cảnh báo quá tốc độ.
        let zone = zones.first { along >= $0.start && along < $0.end }
        if currentLimit != zone?.limit { currentLimit = zone?.limit }
        if let lim = zone?.limit, speedKmh > Double(lim + settings.speedTolerance) {
            if !speeding { speeding = true }
            // Nói một lần, nhắc lại sau 60 giây nếu vẫn vượt; giữa hai lần chỉ ô tốc độ đổi đỏ.
            // Nếu lời nói đang bận thì chưa tính là đã nhắc, giây sau thử lại.
            if Date().timeIntervalSince(lastSpeedAlert) > 60, voice.speakAlert("Quá tốc độ. Giới hạn \(lim)", important: true) {
                lastSpeedAlert = Date()
                voice.haptic(.alarm)
            }
        } else if speeding {
            speeding = false
        }

        // Cảnh báo điểm phía trước.
        var ahead: [RouteHazard] = []
        for h in hazards {
            let d = h.along - along
            if d < -15 { continue }
            if d > 1500 { break }
            guard settings.isEnabled(h.hazard.kind.group) else { continue }
            ahead.append(h)
        }
        let nearbyNow = Array(ahead.prefix(6))
        if nearbyNow.map(\.id) != nearby.map(\.id) { nearby = nearbyNow }

        var candidates: [WarningBanner] = []
        for h in ahead {
            let d = h.along - along
            let kind = h.hazard.kind
            guard d <= kind.lookahead else { continue }
            candidates.append(WarningBanner(id: "h\(h.id)", hazardKind: kind, restrictionKind: nil,
                                            title: kind.title, detail: nil, distance: max(0, d),
                                            limit: h.hazard.limit, severity: .warning))
            if !alerted.contains(h.id) {
                // Chỉ đánh dấu đã báo khi thật sự đã đọc; nếu lời rẽ đang đọc thì thử lại giây sau (còn xa hơn 30 m).
                if announce(h.hazard, distance: d) || d <= 30 { alerted.insert(h.id) }
            }
        }
        if let r = evaluateRestrictions(along: along) { candidates.append(r) }

        // Gần hơn thì hiện trước; khung giờ cấm được cộng 20 m ưu tiên khi hai cảnh báo gần nhau.
        // Đang ở trong đoạn cấm (khoảng cách 0) thì nhường cảnh báo sát mặt trong 40 m, không chiếm màn hình cả đoạn.
        func rank(_ b: WarningBanner) -> Double {
            guard b.restrictionKind != nil else { return b.distance }
            if b.distance <= 0 { return 40 }
            return b.distance - (b.severity == .danger ? 20 : 0)
        }
        candidates.sort { rank($0) < rank($1) }
        let shown = candidates.first
        let others = Array(candidates.dropFirst().prefix(2))
        if banner != shown { banner = shown }
        if upcoming != others { upcoming = others }
    }

    /// Trả về true khi đã báo xong (đọc được, hoặc loại điểm chỉ rung); false khi lời nói đang bận.
    private func announce(_ h: Hazard, distance: Double) -> Bool {
        // Điểm ít nguy hiểm (gờ, vạch qua đường, biển giới hạn...) chỉ rung nhẹ, không nói.
        guard h.kind.voiced else {
            voice.haptic(.tick)
            return true
        }
        // Câu ngắn: "Camera tốc độ, 450 mét, giới hạn 60".
        var text = "\(h.kind.title), \(Fmt.spokenDistance(distance))"
        if let lim = h.limit, h.kind == .speedCamera { text += ", giới hạn \(lim)" }
        guard voice.speakAlert(text, important: true) else { return false }
        voice.haptic(.warning)
        return true
    }

    // MARK: Khung giờ cấm

    private let restrictionLookahead = 700.0

    private func evaluateRestrictions(along: Double) -> WarningBanner? {
        guard settings.restrictionsEnabled, !restrictions.isEmpty else { return nil }
        let now = Date()
        var best: (r: RouteRestriction, d: Double, when: Date)?

        for r in restrictions {
            if r.endAlong < along - 10 { continue }
            let d = max(0, r.startAlong - along)
            if d > restrictionLookahead { break }
            if !r.verified && !settings.showUnverified { continue }
            if r.kind == .noParking && d > 150 { continue }

            // Có hiệu lực hay không là tính theo lúc xe tới đoạn đó, và cả trong lúc xe đi qua đoạn
            // (cấm có thể bắt đầu giữa đoạn). Lấy mẫu mỗi 5 phút dọc thời gian đi qua.
            let spanSeconds = max(0, r.endAlong - max(r.startAlong, along)) * secondsPerMeter
            var activeAt: Date?
            var t = 0.0
            while t <= min(spanSeconds, 3600) {
                let eta = now.addingTimeInterval(d * secondsPerMeter + t)
                if r.schedule.isActive(at: eta) { activeAt = eta; break }
                t += 300
            }
            if activeAt == nil {
                let last = now.addingTimeInterval(d * secondsPerMeter + min(spanSeconds, 3600))
                if r.schedule.isActive(at: last) { activeAt = last }
            }
            guard let when = activeAt else { continue }
            if best == nil || d < best!.d { best = (r, d, when) }
        }
        guard let (r, d, when) = best else { return nil }

        let vehicleTitle = settings.vehicle.title.lowercased()
        let title: String
        switch r.kind {
        case .vehicleBan: title = "Cấm \(vehicleTitle)"
        case .oneWay: title = "Cấm đi ngược chiều"
        case .noParking: title = "Cấm đỗ xe"
        }
        // Ghi "đến HH:mm" của khung đang cấm (không liệt kê cả ba khung giờ); chưa xác minh thì có dấu "?" và viền nét đứt.
        let detail = r.schedule.activeEnd(at: when).map { "đến \($0)" } ?? r.schedule.summary

        let severity: WarningSeverity = r.kind == .noParking ? .info : (r.verified ? .danger : .warning)

        if r.kind != .noParking, !alertedRestrictions.contains(r.id), d <= restrictionLookahead {
            if r.verified || settings.speakUnverified {
                let who = r.kind == .oneWay ? "đường một chiều theo giờ" : "cấm \(vehicleTitle) theo giờ"
                let until = r.schedule.activeEnd(at: when).map { "đến \($0)" } ?? r.schedule.summary
                // Lời nói đang bận thì thử lại giây sau, trừ khi đã sát đoạn cấm.
                if voice.speakAlert("Phía trước \(Fmt.spokenDistance(d)), \(who), \(until)", important: r.verified) {
                    alertedRestrictions.insert(r.id)
                    voice.haptic(.warning)
                } else if d <= 30 {
                    alertedRestrictions.insert(r.id)
                }
            } else {
                alertedRestrictions.insert(r.id)
            }
        }
        return WarningBanner(id: "r\(r.id)", hazardKind: nil, restrictionKind: r.kind, title: title,
                             detail: detail, distance: d, limit: nil, severity: severity)
    }
}
