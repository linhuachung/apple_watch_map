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
    /// Đang lệch tuyến: cảnh báo tạm ngừng, vì mọi khoảng cách đều tính theo đường cũ.
    @Published private(set) var suspended = false

    private let settings: EngineSettings
    private let voice: VoiceOutput
    private let rules: RuleSource
    private let client: HazardDataSource
    private let log: DiagnosticLog

    private var hazards: [RouteHazard] = []
    private var zones: [SpeedZone] = []
    private var restrictions: [RouteRestriction] = []
    private var alerted = Set<Int64>()
    /// Hạn chế đã được báo xong (đã đọc, hoặc đã bỏ qua vì đã rung thay).
    private var alertedRestrictions = Set<String>()
    /// Hạn chế đã rung báo một lần (không rung lại khi giọng nói vẫn bận hoặc khi đọc xong).
    private var hapticRestrictions = Set<String>()
    /// Tác vụ tải dữ liệu của tuyến hiện tại. Để test chờ tải xong (`await loadTask?.value`).
    private(set) var loadTask: Task<Void, Never>?
    private var currentAlong = 0.0
    private var secondsPerMeter = 0.12
    private var lastSpeedAlert = Date.distantPast
    private var generation = 0
    /// Các đoạn không tải được dữ liệu cảnh báo: chờ tải lại, và để báo rõ "thiếu dữ liệu" thay vì im lặng.
    private var failed = SegmentRetryQueue()
    private var loadingNow = false
    /// Dữ liệu OSM đã tải trong chuyến này, để khi đổi đường có cảnh báo ngay, không phải chờ tải lại.
    private var cache: [String: OverpassElement] = [:]

    init(settings: EngineSettings, voice: VoiceOutput, rules: RuleSource,
         client: HazardDataSource = OverpassClient(), log: DiagnosticLog) {
        self.settings = settings
        self.voice = voice
        self.rules = rules
        self.client = client
        self.log = log
    }

    // MARK: Nạp dữ liệu

    func start(route: NavRoute, vehicle: VehicleType) {
        // Đang dẫn đường mà đổi tuyến thì `cache` còn dữ liệu; kết thúc chuyến thì `stop()` đã xóa.
        let previous = cache
        stop()
        cache = previous
        generation += 1
        let gen = generation
        let path = route.path
        secondsPerMeter = route.path.length > 0 ? route.duration / route.path.length : 0.12
        loadingNow = true
        refreshStatus()

        // Chụp trước các giá trị cần dùng trong Task (đang ở main actor).
        let restrictionsOn = settings.restrictionsEnabled
        let weights = TruckWeights(cargoKg: settings.truckCargoKg, grossKg: settings.truckGrossKg)
        let ruleSnapshot = rules.rules
        let pattern = restrictionsOn ? OverpassClient.namePattern(for: ruleSnapshot) : nil
        let now = Date()

        let cached = Array(previous.values)

        loadTask = Task { [weak self] in
            if !cached.isEmpty, let engine = self {
                await engine.apply(elements: cached, gen: gen, path: path, vehicle: vehicle, from: 0, to: path.length,
                                   restrictionsOn: restrictionsOn, weights: weights,
                                   ruleSnapshot: ruleSnapshot, now: now)
            }
            var start = 0.0
            while !Task.isCancelled {
                guard let engine = self, engine.generation == gen else { return }
                engine.failed.drop(passed: engine.currentAlong)
                engine.refreshStatus()

                // Đoạn lỗi được thử lại xen giữa lúc tải, để kịp có dữ liệu trước khi xe tới.
                if let s = engine.failed.nextDue(now: Date()) {
                    let ok = await engine.loadChunk(gen: gen, path: path, vehicle: vehicle, from: s.from, to: s.to,
                                                    restrictionsOn: restrictionsOn, weights: weights,
                                                    ruleSnapshot: ruleSnapshot, pattern: pattern, now: now)
                    guard !Task.isCancelled, engine.generation == gen else { return }
                    if ok {
                        engine.failed.succeed(s)
                        engine.log.record(.dataChunkRecovered)
                    } else {
                        engine.failed.fail(s, now: Date())
                    }
                } else if start < path.length, start - engine.currentAlong <= 5_000 {
                    // Đoạn đầu ngắn để có cảnh báo sớm và ít bị Overpass hết thời gian; các đoạn sau dài hơn.
                    // Chỉ tải đoạn kế tiếp khi còn cách < 5 km.
                    let end = min(path.length, start + (start == 0 ? 3_000.0 : 5_000.0))
                    var ok = false
                    for attempt in 1...3 {
                        ok = await engine.loadChunk(gen: gen, path: path, vehicle: vehicle, from: start, to: end,
                                                    restrictionsOn: restrictionsOn, weights: weights,
                                                    ruleSnapshot: ruleSnapshot, pattern: pattern, now: now)
                        if ok || Task.isCancelled || attempt == 3 { break }
                        // Giãn dần 8, 16 giây khi máy chủ báo bận.
                        try? await Task.sleep(for: .seconds(8 * attempt))
                    }
                    guard !Task.isCancelled, engine.generation == gen else { return }
                    if !ok {
                        engine.failed.add(from: start, to: end, now: Date())
                        engine.log.record(.dataChunkFailed)
                    }
                    engine.loadingNow = false
                    start = end
                } else if start >= path.length, !engine.failed.hasPending {
                    return
                } else {
                    try? await Task.sleep(for: .seconds(5))
                }
            }
        }
    }

    /// Tải và gộp dữ liệu của một đoạn tuyến. Trả về false khi lỗi mạng hoặc máy chủ (để thử lại);
    /// trả về true khi xong hoặc khi lượt dẫn đường này đã bị thay.
    private func loadChunk(gen: Int, path: RoutePath, vehicle: VehicleType, from: Double, to: Double,
                           restrictionsOn: Bool, weights: TruckWeights, ruleSnapshot: [RestrictionRule],
                           pattern: String?, now: Date) async -> Bool {
        let pts = path.sampled(from: from - 200, to: to + 200, step: 150)
        do {
            let fetched = try await client.fetch(along: pts, includeRestrictions: restrictionsOn,
                                                 roadNamePattern: pattern)
            guard generation == gen else { return true }
            for e in fetched.elements { cache["\(e.type)\(e.id)"] = e }
            await apply(elements: fetched.elements, gen: gen, path: path, vehicle: vehicle, from: from, to: to,
                        restrictionsOn: restrictionsOn, weights: weights, ruleSnapshot: ruleSnapshot, now: now)
            let t: Date? = fetched.dataTime
            if let t { osmDataTime = max(osmDataTime ?? t, t) }
            return true
        } catch {
            return false
        }
    }

    /// Chiếu dữ liệu OSM lên tuyến (ngoài main thread) rồi gộp vào danh sách cảnh báo.
    private func apply(elements: [OverpassElement], gen: Int, path: RoutePath, vehicle: VehicleType,
                       from: Double, to: Double, restrictionsOn: Bool, weights: TruckWeights,
                       ruleSnapshot: [RestrictionRule], now: Date) async {
        let result = await Task.detached(priority: .utility) { () -> ([RouteHazard], [SpeedZone], [RouteRestriction]) in
            let base = WarningProcessor.process(elements, path: path, vehicle: vehicle, from: from, to: to)
            let limits: [RouteRestriction] = restrictionsOn
                ? RestrictionProcessor.process(elements: elements, path: path, vehicle: vehicle,
                                               cargoKg: weights.cargoKg, grossKg: weights.grossKg,
                                               rules: ruleSnapshot, now: now, from: from, to: to)
                : []
            return (base.hazards, base.zones, limits)
        }.value
        guard generation == gen else { return }
        merge(result.0, result.1, result.2)
    }

    private func refreshStatus() {
        let status: String
        if failed.missingMeters > 0 {
            status = tr("Thiếu cảnh báo \(Fmt.distance(failed.missingMeters))", "Alerts missing for \(Fmt.distance(failed.missingMeters))")
        } else if loadingNow {
            status = tr("Đang tải cảnh báo…", "Loading alerts…")
        } else {
            status = ""
        }
        // Hàm này chạy mỗi vòng chờ, chỉ ghi khi đổi để màn hình không vẽ lại vô ích.
        if dataStatus != status { dataStatus = status }
    }

    /// Xe rời tuyến: gỡ biển giới hạn, banner và trạng thái quá tốc độ để không hiện số liệu đứng yên.
    /// Lần `update` kế tiếp (đã về tuyến) hoặc `start` (có đường mới) sẽ bật lại.
    func suspend() {
        guard !suspended else { return }
        suspended = true
        log.record(.warningsSuspended)
        currentLimit = nil
        speeding = false
        banner = nil
        upcoming = []
    }

    func stop() {
        suspended = false
        loadTask?.cancel()
        loadTask = nil
        generation += 1
        cache = [:]
        hazards = []
        zones = []
        restrictions = []
        alerted = []
        alertedRestrictions = []
        hapticRestrictions = []
        currentLimit = nil
        speeding = false
        banner = nil
        upcoming = []
        nearby = []
        currentAlong = 0
        dataStatus = ""
        failed = SegmentRetryQueue()
        loadingNow = false
        restrictionCount = 0
    }

    /// Gộp dữ liệu mới tải vào danh sách cảnh báo. Không `private` để test nạp thẳng cảnh báo giả.
    func merge(_ newHazards: [RouteHazard], _ newZones: [SpeedZone], _ newRestrictions: [RouteRestriction]) {
        let known = Set(hazards.map(\.id))
        hazards.append(contentsOf: newHazards.filter { !known.contains($0.id) })
        hazards.sort { $0.along < $1.along }
        zones.append(contentsOf: newZones)
        zones.sort { $0.start < $1.start }

        for r in newRestrictions {
            // Đoạn nằm ở ranh giới hai lần tải có thể bị tìm thấy hai lần.
            let dup = restrictions.firstIndex {
                $0.kind == r.kind && $0.source == r.source && $0.schedule == r.schedule &&
                    $0.startAlong < r.endAlong && r.startAlong < $0.endAlong
            }
            if let i = dup {
                // Dữ liệu cũ chỉ phủ một phần đoạn cấm: lấy đoạn mới nếu nó bao trọn đoạn đã có.
                if r.startAlong <= restrictions[i].startAlong && r.endAlong >= restrictions[i].endAlong { restrictions[i] = r }
            } else {
                restrictions.append(r)
            }
        }
        restrictions.sort { $0.startAlong < $1.startAlong }
        restrictionCount = restrictions.count
    }

    // MARK: Cập nhật theo vị trí

    func update(along: Double, speedKmh: Double) {
        currentAlong = along
        if suspended {
            suspended = false
            log.record(.warningsResumed)
        }

        // Giới hạn tốc độ hiện tại và cảnh báo quá tốc độ.
        let zone = zones.first { along >= $0.start && along < $0.end }
        if currentLimit != zone?.limit { currentLimit = zone?.limit }
        if let lim = zone?.limit, speedKmh > Double(lim + settings.speedTolerance) {
            if !speeding { speeding = true }
            // Nói một lần, nhắc lại sau 60 giây nếu vẫn vượt; giữa hai lần chỉ ô tốc độ đổi đỏ.
            // Nếu lời nói đang bận thì chưa tính là đã nhắc, giây sau thử lại.
            if Date().timeIntervalSince(lastSpeedAlert) > 60, voice.speakAlert(tr("Quá tốc độ. Giới hạn \(lim)", "Speeding. Limit \(lim)"), important: true) {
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

        // Mỗi ứng viên có khóa sắp xếp (nhỏ hơn thì hiện trước).
        var candidates: [(banner: WarningBanner, key: Double)] = []
        for h in ahead {
            let d = h.along - along
            let kind = h.hazard.kind
            guard d <= kind.lookahead else { continue }
            candidates.append((WarningBanner(id: "h\(h.id)", hazardKind: kind, restrictionKind: nil,
                                             title: kind.title, detail: nil, distance: max(0, d),
                                             limit: h.hazard.limit, severity: .warning), max(0, d)))
            if !alerted.contains(h.id) {
                // Chỉ đánh dấu đã báo khi thật sự đã đọc; nếu lời rẽ đang đọc thì thử lại giây sau (còn xa hơn 30 m).
                if announce(h.hazard, distance: d) {
                    alerted.insert(h.id)
                } else if d <= 30 {
                    // Hết thời gian chờ để đọc: ít nhất phải rung, không được bỏ im.
                    voice.haptic(.warning)
                    log.record(.hazardHapticFallback)
                    alerted.insert(h.id)
                }
            }
        }
        // Mọi hạn chế đang trong tầm đều là ứng viên (đã xếp theo ưu tiên của chúng), để lệnh cấm khác đang ở trong đoạn
        // hay ở phía trước vẫn hiện thành chip dưới banner chính. Khóa không giảm dần theo thứ tự ưu tiên đó, nên khi
        // xen với camera, biển báo thì thứ tự giữa các hạn chế không bị đảo.
        var minKey = -Double.infinity
        for b in evaluateRestrictions(along: along) {
            minKey = max(minKey, restrictionKey(b))
            candidates.append((b, minKey))
        }

        // Gần hơn thì hiện trước; bằng nhau thì giữ thứ tự thêm vào.
        let ordered = candidates.enumerated().sorted { x, y in
            x.element.key != y.element.key ? x.element.key < y.element.key : x.offset < y.offset
        }.map { $0.element.banner }
        let shown = ordered.first
        var others = Array(ordered.dropFirst().prefix(2))
        // Chỉ có banner và hai chip: nhiều cảnh báo gần thì lệnh cấm xe đang ở trong đoạn có thể bị cắt mất. Không để vậy:
        // đưa nó vào ô chip cuối, thế chỗ chip không phải lệnh cấm đang ở trong (cấm đỗ không được ưu tiên kiểu này).
        if let missing = ordered.first(where: { b in
            b.isInsideRestriction && b.id != shown?.id && !others.contains(where: { $0.id == b.id })
        }), let i = others.lastIndex(where: { !$0.isInsideRestriction }) {
            others.remove(at: i)
            others.append(missing)
        }
        if banner != shown { banner = shown }
        if upcoming != others { upcoming = others }
    }

    /// Khóa sắp xếp của banner hạn chế so với cảnh báo điểm: khung giờ cấm được cộng 20 m ưu tiên khi hai cảnh báo gần nhau.
    /// Đang ở trong đoạn cấm (khoảng cách 0) thì nhường cảnh báo sát mặt trong 40 m, không chiếm màn hình cả đoạn.
    private func restrictionKey(_ b: WarningBanner) -> Double {
        if b.distance <= 0 { return 40 }
        return b.distance - (b.severity == .danger ? 20 : 0)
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
        if let lim = h.limit, h.kind == .speedCamera { text += tr(", giới hạn \(lim)", ", limit \(lim)") }
        guard voice.speakAlert(text, important: true) else { return false }
        voice.haptic(.warning)
        // speakAlert cũng trả true khi giọng tắt hoặc máy không có giọng của ngôn ngữ này: khi đó chỉ có rung và chữ.
        log.record(voice.canSpeak ? .hazardSpoken : .hazardNoVoice)
        return true
    }

    // MARK: Khung giờ cấm

    private let restrictionLookahead = 700.0

    /// Một hạn chế đang trong tầm và đang có hiệu lực (hoặc sẽ có hiệu lực lúc xe tới).
    private struct ActiveRestriction {
        let r: RouteRestriction
        /// Khoảng cách tới đầu đoạn (m); 0 nghĩa là đang ở trong đoạn.
        let d: Double
        let when: Date
    }

    /// Thứ tự ưu tiên khi nhiều hạn chế cùng trong tầm (chung cho giọng nói và banner):
    /// 1. Cấm đỗ xếp cuối, kể cả thẻ OSM: nó không được đè một lệnh cấm xe, dù lệnh đó chưa xác minh.
    /// 2. Hạn chế luôn được báo (đã xác minh, hoặc thẻ OSM) đứng trước luật chưa xác minh vốn im theo mặc định.
    /// 3. Gần hơn đứng trước; bằng nhau thì giữ thứ tự dọc tuyến.
    private func ranked(_ list: [ActiveRestriction]) -> [ActiveRestriction] {
        list.enumerated().sorted { x, y in
            let (a, b) = (x.element, y.element)
            if (a.r.kind == .noParking) != (b.r.kind == .noParking) { return b.r.kind == .noParking }
            if a.r.alertsByDefault != b.r.alertsByDefault { return a.r.alertsByDefault }
            if a.d != b.d { return a.d < b.d }
            return x.offset < y.offset
        }.map { $0.element }
    }

    /// Banner của mọi hạn chế đang trong tầm, theo thứ tự ưu tiên (phần tử đầu là cái nên hiện chính).
    private func evaluateRestrictions(along: Double) -> [WarningBanner] {
        guard settings.restrictionsEnabled, !restrictions.isEmpty else { return [] }
        let now = Date()
        var active: [ActiveRestriction] = []

        for r in restrictions {
            if r.endAlong < along - 10 { continue }
            let d = max(0, r.startAlong - along)
            if d > restrictionLookahead { break }
            if !r.alertsByDefault && !settings.showUnverified { continue }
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
            active.append(ActiveRestriction(r: r, d: d, when: when))
        }
        guard !active.isEmpty else { return [] }

        // Giọng nói và rung chạy cho MỌI hạn chế trong tầm, theo thứ tự ưu tiên: một luật im lặng hay một đoạn cấm đỗ
        // nằm cùng chỗ không được che lệnh cấm xe. Giọng nói không xếp hàng, nên hạn chế ưu tiên nhất được đọc trước.
        let order = ranked(active)
        for a in order { announceRestriction(a) }
        return order.map { banner(for: $0) }
    }

    private func restrictionPhrase(_ r: RouteRestriction) -> String {
        let vehicleTitle = settings.vehicle.title.lowercased()
        return r.kind == .oneWay ? tr("đường một chiều theo giờ", "timed one-way street")
                                 : tr("cấm \(vehicleTitle) theo giờ", "\(vehicleTitle)s banned at this time")
    }

    /// "đến 09:00" của khung đang cấm (không liệt kê cả ba khung giờ); không xác định được thì tóm tắt các khung giờ.
    private func untilText(_ a: ActiveRestriction) -> String {
        a.r.schedule.activeEnd(at: a.when).map { tr("đến \($0)", "until \($0)") } ?? a.r.schedule.summary
    }

    private func announceRestriction(_ a: ActiveRestriction) {
        let r = a.r
        guard r.kind != .noParking, !alertedRestrictions.contains(r.id) else { return }
        guard r.alertsByDefault || settings.speakUnverified else {
            // Chưa xác minh và không đọc to: chỉ hiện chữ.
            alertedRestrictions.insert(r.id)
            return
        }
        let who = restrictionPhrase(r)
        let until = untilText(a)
        let inside = a.d <= 0
        let text = inside
            ? tr("Đang trong đoạn \(who), \(until)", "In a section with \(who), \(until)")
            : tr("Phía trước \(Fmt.spokenDistance(a.d)), \(who), \(until)", "In \(Fmt.spokenDistance(a.d)), \(who), \(until)")

        if voice.speakAlert(text, important: r.alertsByDefault) {
            alertedRestrictions.insert(r.id)
            // Đã rung thay cho lời nói ở lần trước thì không rung thêm lần nữa.
            if hapticRestrictions.insert(r.id).inserted { voice.haptic(.warning) }
            // speakAlert cũng trả true khi giọng tắt hoặc máy không có giọng của ngôn ngữ này: khi đó chỉ có rung và chữ.
            log.record(voice.canSpeak ? .restrictionSpoken : .restrictionNoVoice)
        } else if a.d <= 30 {
            // Sát đoạn cấm hoặc đã ở trong đoạn mà giọng bận (hoặc đang nhường lời rẽ): rung một lần để người lái biết,
            // nhưng KHÔNG đánh dấu là đã báo, nên vẫn thử đọc ở các lần cập nhật sau (hapticRestrictions chặn rung lặp).
            if hapticRestrictions.insert(r.id).inserted {
                voice.haptic(.warning)
                log.record(.restrictionHapticFallback)
            }
        }
    }

    private func banner(for a: ActiveRestriction) -> WarningBanner {
        let r = a.r
        let vehicleTitle = settings.vehicle.title.lowercased()
        let title: String
        switch r.kind {
        case .vehicleBan: title = tr("Cấm \(vehicleTitle)", "No \(vehicleTitle)s")
        case .oneWay: title = tr("Cấm đi ngược chiều", "No entry")
        case .noParking: title = tr("Cấm đỗ xe", "No parking")
        }
        // Chưa xác minh thì có dấu "?" và viền nét đứt (do màn hình vẽ theo severity).
        let severity: WarningSeverity = r.kind == .noParking ? .info : (r.alertsByDefault ? .danger : .warning)
        return WarningBanner(id: "r\(r.id)", hazardKind: nil, restrictionKind: r.kind, title: title,
                             detail: untilText(a), distance: a.d, limit: nil, severity: severity,
                             sourceNote: r.source == .osm ? tr("Từ OSM, chưa đối chiếu", "From OSM, not checked") : nil)
    }
}
