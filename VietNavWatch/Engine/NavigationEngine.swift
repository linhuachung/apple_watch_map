import Foundation
import Combine
import CoreLocation

@MainActor
final class NavigationEngine: ObservableObject {
    enum State { case idle, navigating, arrived }

    @Published private(set) var state: State = .idle
    @Published private(set) var route: NavRoute?
    @Published private(set) var destination: Place?

    @Published private(set) var upcomingStep: Step?
    @Published private(set) var distanceToManeuver = 0.0
    @Published private(set) var remainingDistance = 0.0
    @Published private(set) var remainingTime = 0.0
    @Published private(set) var speedKmh = 0.0
    @Published private(set) var snapped: CLLocationCoordinate2D?
    @Published private(set) var heading = 0.0
    @Published private(set) var isRerouting = false
    /// Thông báo ngắn trên màn hình, ví dụ "Đã đổi sang đường nhanh hơn 6 phút".
    @Published private(set) var notice: String?
    /// Vừa tự đổi sang đường nhanh hơn và còn trong thời gian cho phép quay lại đường cũ.
    @Published private(set) var canUndoSwitch = false
    private var previousRoute: NavRoute?
    /// Tăng mỗi lần có vị trí mới, để view cập nhật camera.
    @Published private(set) var tick = 0

    /// Điểm đi sau điểm đang đến. Chỉ nằm trong bộ nhớ, tắt app là mất.
    @Published var queue = StopQueue()
    /// Đang tính đường tới điểm kế tiếp sau khi đến nơi.
    @Published private(set) var isLoadingNext = false

    let warnings: WarningEngine
    private let settings: EngineSettings
    private let voice: VoiceOutput
    private let log: DiagnosticLog

    private var along = 0.0
    private var segmentHint: Int?
    private var offRouteCount = 0
    private var lastReroute = Date.distantPast
    private var rerouteFailures = 0
    private var lastFasterCheck = Date()
    private var lastSwitch = Date.distantPast
    private var checkingFaster = false
    /// Tăng mỗi khi đổi tuyến, để bỏ kết quả của lần kiểm tra đã cũ.
    private var routeEpoch = 0
    /// Mỗi lần tính lại đường có một mã riêng; kết quả của lần cũ không được ghi đè trạng thái của lần mới.
    private var rerouteToken = UUID()
    private var noticeToken = UUID()
    private var offRouteNotice = false
    private var announced: [UUID: Set<Int>] = [:]
    private let thresholds = [600, 250, 80, 25]

    init(settings: EngineSettings, voice: VoiceOutput, warnings: WarningEngine, log: DiagnosticLog) {
        self.settings = settings
        self.voice = voice
        self.warnings = warnings
        self.log = log
    }

    // MARK: Vòng đời

    func start(route: NavRoute, destination: Place) {
        self.destination = destination
        queue.remove(destination)
        lastFasterCheck = Date()
        lastSwitch = .distantPast
        notice = nil
        // Chuyến mới: xóa mọi trạng thái tính lại đường còn sót từ chuyến trước.
        rerouteToken = UUID()
        isRerouting = false
        rerouteFailures = 0
        lastReroute = .distantPast
        checkingFaster = false
        offRouteNotice = false
        canUndoSwitch = false
        previousRoute = nil
        apply(route: route)
        state = .navigating
        log.record(.navStart)
        voice.speak(tr("Bắt đầu dẫn đường", "Starting navigation"), interrupt: true)
        voice.haptic(.warning)
    }

    /// Đã đến một điểm dừng: tính đường tới điểm kế tiếp trong hàng rồi đi luôn.
    func continueToNextStop(from origin: CLLocationCoordinate2D) async {
        guard state == .arrived, !isLoadingNext, let next = queue.stops.first else { return }
        isLoadingNext = true
        defer { isLoadingNext = false }
        notice = nil
        let epoch = routeEpoch
        do {
            let route = try await settings.routingProvider().route(from: origin, to: next.coordinate,
                                                                   vehicle: settings.vehicle,
                                                                   options: settings.routeOptions)
            // Người dùng có thể đã bấm "Xong" trong lúc chờ.
            guard state == .arrived, routeEpoch == epoch else { return }
            start(route: route, destination: next)
        } catch {
            guard state == .arrived, routeEpoch == epoch else { return }
            notice = error.localizedDescription
        }
    }

    /// Đặt tuyến mới và đưa mọi trạng thái dẫn đường về đầu tuyến đó.
    private func apply(route: NavRoute) {
        self.route = route
        routeEpoch += 1
        along = 0
        segmentHint = nil
        offRouteCount = 0
        announced = [:]
        snapped = route.path.coordinates.first
        heading = route.path.bearing(atDistance: 0)
        remainingDistance = route.distance
        remainingTime = route.duration
        upcomingStep = route.steps.dropFirst().first ?? route.steps.first
        distanceToManeuver = upcomingStep.map { $0.startAlong } ?? 0
        warnings.start(route: route, vehicle: settings.vehicle)
    }

    func stop() {
        if state != .idle { log.record(.navStop) }
        state = .idle
        route = nil
        destination = nil
        upcomingStep = nil
        snapped = nil
        isRerouting = false
        checkingFaster = false
        rerouteToken = UUID()
        notice = nil
        offRouteNotice = false
        canUndoSwitch = false
        previousRoute = nil
        routeEpoch += 1
        warnings.stop()
        voice.stopSpeaking()
    }

    // MARK: Cập nhật theo vị trí

    func update(_ loc: CLLocation) {
        guard state == .navigating, let route, !route.steps.isEmpty else { return }
        // Bỏ vị trí không hợp lệ hoặc đã cũ (GPS trả về điểm lưu trong bộ nhớ).
        guard loc.horizontalAccuracy >= 0, abs(loc.timestamp.timeIntervalSinceNow) < 10 else { return }
        speedKmh = max(0, loc.speed) * 3.6

        let proj = route.path.nearest(loc.coordinate, hint: segmentHint)
        let tolerance = max(35, loc.horizontalAccuracy * 1.5)

        if proj.distance > tolerance {
            // Lệch tuyến: đợi vài lần đo liên tiếp rồi tính lại đường.
            offRouteCount += 1
            if offRouteCount == 2 {
                log.record(.offRoute)
                if notice == nil { notice = tr("Lệch tuyến", "Off route"); offRouteNotice = true }
            }
            if offRouteCount >= 2 { warnings.suspend() }
            snapped = loc.coordinate
            if loc.course >= 0, loc.speed > 1.5 { heading = loc.course }
            if offRouteCount >= 4 { reroute(from: loc) }
            tick += 1
            return
        }
        if offRouteCount >= 2 { log.record(.backOnRoute) }
        offRouteCount = 0
        if offRouteNotice { offRouteNotice = false; notice = nil }
        segmentHint = proj.segment
        along = proj.along
        snapped = route.path.coordinate(atDistance: along)
        heading = route.path.bearing(atDistance: along)

        remainingDistance = max(0, route.distance - along * (route.distance / max(1, route.path.length)))
        let fraction = route.path.length > 0 ? max(0, route.path.length - along) / route.path.length : 0
        remainingTime = route.duration * fraction

        // Chỉ dẫn kế tiếp: maneuver đầu tiên còn cách > 10 m, nếu hết thì là điểm đến.
        let idx = route.steps.firstIndex { $0.startAlong > along + 10 } ?? (route.steps.count - 1)
        let step = route.steps[idx]
        upcomingStep = step
        distanceToManeuver = max(0, step.startAlong - along)

        // Lời rẽ đọc trước: nó ngắt lời đang đọc dở, nên nếu để sau cảnh báo thì cảnh báo vừa đọc (và đã đánh dấu là đã báo)
        // bị cắt ngang. Đọc trước thì cảnh báo gặp giọng bận, không bị đánh dấu, và được thử lại ở lần cập nhật sau.
        announce(step: step)
        warnings.update(along: along, speedKmh: speedKmh)
        checkForFasterRoute()

        if route.path.length - along < 25 {
            state = .arrived
            log.record(.navArrived)
            warnings.stop()
            voice.speak(tr("Bạn đã đến nơi", "You have arrived"), interrupt: true)
            voice.haptic(.arrive)
        }
        tick += 1
    }

    // MARK: Giọng nói

    private func announce(step: Step) {
        guard step.kind != .depart else { return }
        let d = distanceToManeuver
        // Ngưỡng chặt nhất đang vượt qua; mỗi ngưỡng chỉ đọc một lần.
        guard let bucket = thresholds.filter({ d <= Double($0) }).min() else { return }
        var done = announced[step.id] ?? []
        if done.contains(bucket) { return }
        for t in thresholds where t >= bucket { done.insert(t) }
        announced[step.id] = done
        // Lời tr("Bạn đã đến nơi", "You have arrived") do update() đọc khi trạng thái chuyển sang đến nơi; ở đây không đọc lần hai.
        if step.kind == .arrive && bucket <= 25 { return }

        let text: String
        if bucket <= 25 {
            text = step.kind == .arrive ? tr("Bạn đã đến nơi", "You have arrived") : tr("\(step.spokenPhrase) ngay", "\(step.spokenPhrase) now")
        } else if step.kind == .arrive {
            text = tr("Sau \(Fmt.spokenDistance(d)), đến nơi", "In \(Fmt.spokenDistance(d)), you will arrive")
        } else {
            text = tr("Sau \(Fmt.spokenDistance(d)), \(step.spokenPhrase.lowercased())", "In \(Fmt.spokenDistance(d)), \(step.spokenPhrase.lowercased())")
        }
        voice.speak(text, interrupt: true)
        voice.markTurnPrompt()

        // Rung báo trước ở 250 m, rung chỉ hướng ở 80 m.
        if bucket == 250 {
            voice.haptic(.warning)
        } else if bucket == 80 {
            if step.kind.isRight { voice.haptic(.right) }
            else if step.kind.isLeft { voice.haptic(.left) }
            else { voice.haptic(.warning) }
        }
    }

    // MARK: Tính lại đường

    private func reroute(from loc: CLLocation) {
        // Lỗi liên tiếp (mất mạng) thì giãn dần 8, 16, 32, 64 giây và chỉ đọc tr("Đang tìm đường mới", "Finding a new route") một lần.
        let wait = 8.0 * pow(2.0, Double(min(rerouteFailures, 3)))
        guard !isRerouting, let dest = destination,
              Date().timeIntervalSince(lastReroute) > wait else { return }
        lastReroute = Date()
        isRerouting = true
        log.record(.rerouteStart)
        if rerouteFailures == 0 { voice.speak(tr("Đang tìm đường mới", "Finding a new route"), interrupt: true) }
        let provider = settings.routingProvider()
        let vehicle = settings.vehicle
        let options = settings.routeOptions
        let token = UUID()
        rerouteToken = token
        let epoch = routeEpoch
        Task { [self] in
            defer { if rerouteToken == token { isRerouting = false } }
            guard let new = try? await provider.route(from: loc.coordinate, to: dest.coordinate,
                                                      vehicle: vehicle, options: options) else {
                guard rerouteToken == token else { return }
                rerouteFailures += 1
                log.record(.rerouteFail, rerouteFailures)
                if state == .navigating { notice = tr("Chưa tìm được đường, đang thử lại", "No route yet, retrying"); offRouteNotice = true }
                return
            }
            // Bỏ kết quả nếu đã dừng, đã bắt đầu chuyến mới hoặc đã đổi tuyến trong lúc chờ.
            guard rerouteToken == token, state == .navigating, routeEpoch == epoch else { return }
            rerouteFailures = 0
            offRouteNotice = false
            notice = nil
            apply(route: new)
            log.record(.rerouteOk)
            voice.speak(tr("Đã có đường mới", "New route found"), interrupt: true)
        }
    }

    /// Quay lại tuyến trước khi tự đổi; không tự đổi nữa trong 20 phút để không đổi qua đổi lại.
    func undoSwitch() {
        guard canUndoSwitch, let prev = previousRoute, state == .navigating else { return }
        canUndoSwitch = false
        previousRoute = nil
        notice = nil
        lastSwitch = Date().addingTimeInterval(900)
        apply(route: prev)
        log.record(.switchUndone)
        voice.speak(tr("Đã quay lại đường cũ", "Back on the previous route"), interrupt: true)
    }

    // MARK: Tự đổi sang đường nhanh hơn

    /// Cứ 5 phút hỏi lại các tuyến từ vị trí hiện tại (đã tính giao thông). Chỉ đổi khi nhanh hơn rõ rệt
    /// và đã cách lần đổi trước ít nhất 5 phút, để không đổi đi đổi lại.
    private func checkForFasterRoute() {
        guard settings.autoReroute, !settings.simulate, !checkingFaster, !isRerouting,
              state == .navigating, let current = route, let dest = destination, let here = snapped,
              remainingDistance > 1500 else { return }
        // Xe tải: Apple Maps không có tuyến riêng cho xe tải nên không kiểm được tải trọng, cầu, đường cấm của
        // tuyến mới. Chỉ tự đổi khi dùng Vietmap (có tuyến xe tải).
        if settings.vehicle == .truck && !settings.vietmapAvailable { return }
        let now = Date()
        guard remainingTime > 1200,            // còn dưới 20 phút thì không đủ để tiết kiệm 4 phút và 10%
              now.timeIntervalSince(lastFasterCheck) >= 300,
              now.timeIntervalSince(lastSwitch) >= 300 else { return }
        lastFasterCheck = now
        checkingFaster = true

        let provider = settings.routingProvider()
        let vehicle = settings.vehicle
        let options = settings.routeOptions
        let epoch = routeEpoch
        let currentAlong = along

        Task { [self] in
            defer { checkingFaster = false }
            guard let candidates = try? await provider.routes(from: here, to: dest.coordinate,
                                                              vehicle: vehicle, options: options),
                  !candidates.isEmpty else { return }
            let decision = await Task.detached(priority: .utility) {
                RouteComparer.decide(current: current.path, along: currentAlong, candidates: candidates)
            }.value
            guard let decision, state == .navigating, !isRerouting, routeEpoch == epoch else { return }

            lastSwitch = Date()
            previousRoute = current
            apply(route: decision.route)
            let mins = max(1, Int((decision.savedSeconds / 60).rounded()))
            log.record(.fasterRouteSwitched, mins)
            notice = tr("Đường nhanh hơn \(mins) phút", "Route \(mins) min faster")
            canUndoSwitch = true
            voice.speak(tr("Có đường nhanh hơn \(mins) phút. Đã chuyển sang đường mới.", "Found a route \(mins) minutes faster. Switched to it."))
            voice.haptic(.warning)
            let token = UUID()
            noticeToken = token
            // 20 giây để kịp chạm "Quay lại đường cũ" nếu không đồng ý.
            try? await Task.sleep(for: .seconds(20))
            if noticeToken == token { notice = nil; canUndoSwitch = false }
        }
    }
}
