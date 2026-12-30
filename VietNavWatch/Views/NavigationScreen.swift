import SwiftUI
import MapKit

struct NavigationScreen: View {
    @EnvironmentObject var nav: NavigationEngine
    @EnvironmentObject var warnings: WarningEngine
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var location: LocationService
    @Environment(\.palette) private var palette
    /// Always-On: khi đồng hồ hạ sáng, bỏ nền màu chói, chỉ giữ viền màu trên nền đen.
    @Environment(\.isLuminanceReduced) private var dimmed

    @State private var position: MapCameraPosition = .automatic
    /// 0...3, xoay Digital Crown để zoom. Khoảng nhìn = 350 m × 2^zoom. Tự về mức mặc định sau vài giây.
    private static let defaultZoom = 0.6
    @State private var zoom = NavigationScreen.defaultZoom
    @State private var zoomResetTask: Task<Void, Never>?
    @State private var confirmEnd = false
    /// Điểm và hướng của lần cập nhật camera trước, để không vẽ lại camera khi gần như không đổi.
    @State private var lastCameraCenter: CLLocationCoordinate2D?
    @State private var lastCameraHeading = 0.0

    var body: some View {
        ZStack {
            if settings.arrowOnly {
                Color.black.ignoresSafeArea()
            } else {
                mapLayer
            }
            VStack(spacing: 4) {
                topBanner
                if showsChips { chipRow }
                if location.gpsLost {
                    noticeBanner(tr("Mất GPS", "GPS lost"), icon: "location.slash.fill")
                } else if let n = nav.notice {
                    noticeBanner(n)
                }
                if warnings.suspended && nav.state == .navigating {
                    noticeBanner(tr("Tạm ngừng cảnh báo", "Alerts paused"), icon: "pause.circle.fill")
                }
                if nav.canUndoSwitch { undoButton }
                Spacer(minLength: 0)
                bottomBar
            }
            .padding(.horizontal, 4)
        }
        .focusable()
        .digitalCrownRotation($zoom, from: 0, through: 3, by: 0.25,
                              sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
        .onChange(of: nav.tick) { updateCamera() }
        .onChange(of: zoom) {
            updateCamera(force: true)
            scheduleZoomReset()
        }
        .onAppear { updateCamera(force: true) }
        .confirmationDialog(tr("Kết thúc dẫn đường?", "End navigation?"), isPresented: $confirmEnd) {
            Button(tr("Tiếp tục dẫn đường", "Keep navigating"), role: .cancel) {}
            Button(tr("Kết thúc", "End"), role: .destructive) { nav.stop() }
        }
    }

    // MARK: Bản đồ

    private var mapLayer: some View {
        Map(position: $position, interactionModes: []) {
            if let r = nav.route {
                MapPolyline(coordinates: r.path.coordinates)
                    .stroke(palette.route, lineWidth: 7)
            }
            ForEach(warnings.nearby) { h in
                Annotation("", coordinate: h.hazard.coordinate) {
                    HazardDot(kind: h.hazard.kind)
                }
            }
            if let c = nav.snapped {
                Annotation("", coordinate: c) {
                    Image(systemName: "location.north.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(.white, palette.route)
                        .shadow(radius: 2)
                }
            }
        }
        // Bản đồ Apple luôn tải trực tuyến, kèm lớp giao thông trực tiếp; không dùng bản đồ tải sẵn.
        .mapStyle(.standard(showsTraffic: settings.showTraffic))
    }

    /// Chỉ vẽ lại camera khi xe đã đi hơn 15 m, đổi hướng hơn 10° hoặc vừa zoom: đỡ tốn pin hơn cập nhật mỗi giây.
    private func updateCamera(force: Bool = false) {
        guard let c = nav.snapped else { return }
        if !force, let last = lastCameraCenter,
           Geo.distance(last, c) < 15, Geo.absDiff(lastCameraHeading, nav.heading) < 10 { return }
        lastCameraCenter = c
        lastCameraHeading = nav.heading
        let dist = 350 * pow(2.0, zoom)
        // Dời tâm lên phía trước để xe nằm ở nửa dưới màn hình.
        let center = Geo.offset(c, bearing: nav.heading, meters: dist * 0.22)
        let cam = MapCamera(centerCoordinate: center, distance: dist, heading: nav.heading, pitch: 0)
        withAnimation(.linear(duration: 0.9)) { position = .camera(cam) }
    }

    private func scheduleZoomReset() {
        zoomResetTask?.cancel()
        guard abs(zoom - Self.defaultZoom) > 0.05 else { return }
        zoomResetTask = Task {
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled { zoom = Self.defaultZoom }
        }
    }

    // MARK: Banner trên cùng

    @ViewBuilder private var topBanner: some View {
        if nav.state == .arrived {
            arrivedBanner
        } else {
            // Mũi tên rẽ luôn hiện; cảnh báo nằm ngay dưới, không che mất chỗ rẽ.
            if let step = nav.upcomingStep {
                if settings.arrowOnly {
                    largeManeuver(step)
                } else {
                    maneuverBanner(step)
                }
            }
            if let w = shownWarning { warningBanner(w) }
        }
    }

    private var shownWarning: WarningBanner? { insideBanner == nil ? warnings.banner : nil }

    /// Màn hình nhỏ: hết chỗ khi có nút quay lại đường cũ, hoặc mũi tên lớn kèm cảnh báo.
    private var spaceIsTight: Bool {
        nav.canUndoSwitch || (settings.arrowOnly && shownWarning != nil)
    }

    /// Khi hết chỗ chỉ giữ chip lệnh cấm đang ở trong đoạn (không được để mất), bỏ các chip khác.
    private var visibleChips: [WarningBanner] {
        spaceIsTight ? chipItems.filter { $0.isInsideRestriction } : chipItems
    }

    private var showsChips: Bool {
        nav.state == .navigating && !visibleChips.isEmpty
    }

    /// Chế độ chỉ mũi tên: nhìn lướt là thấy hướng và khoảng cách.
    private func largeManeuver(_ step: Step) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                Image(systemName: step.kind.symbol)
                    .font(.system(size: 60, weight: .black))
                Text(Fmt.distance(nav.distanceToManeuver))
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.6).lineLimit(1)
            }
            Text(nav.isRerouting ? tr("Đang tìm đường mới…", "Finding a new route…") : (step.roadName ?? step.kind.phrase))
                .font(.system(size: 17, weight: .semibold))
                .lineLimit(shownWarning == nil ? 2 : 1).minimumScaleFactor(0.75)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(6)
        .background(bannerBackground(palette.go))
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    /// Nền banner: màu đặc khi sáng; khi đồng hồ hạ sáng thì nền đen, viền màu.
    private func bannerBackground(_ fill: Color, dashed: Bool = false) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(dimmed ? Color.black : fill)
            if dimmed || dashed {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(dimmed ? fill : Color.black.opacity(0.55),
                                  style: StrokeStyle(lineWidth: 2.5, dash: dashed ? [5, 3] : []))
            }
        }
    }

    private func maneuverBanner(_ step: Step) -> some View {
        HStack(spacing: 8) {
            Image(systemName: step.kind.symbol)
                .font(.system(size: 36, weight: .bold))
                .frame(width: 42)
            VStack(alignment: .leading, spacing: 0) {
                Text(Fmt.distance(nav.distanceToManeuver))
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.8).lineLimit(1)
                Text(nav.isRerouting ? tr("Đang tìm đường mới…", "Finding a new route…") : (step.roadName ?? step.kind.phrase))
                    .font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(bannerBackground(palette.go))
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    private func warningBanner(_ w: WarningBanner) -> some View {
        let unverified = w.restrictionKind != nil && w.severity == .warning
        let fill: Color = {
            switch w.severity {
            case .danger: return palette.danger
            case .warning: return w.restrictionKind != nil ? palette.muted : palette.warn
            case .info: return palette.card
            }
        }()
        let textColor: Color = {
            switch w.severity {
            case .danger: return .white
            case .warning: return w.restrictionKind != nil ? .white : palette.warnText
            case .info: return palette.text
            }
        }()
        let trustNote = w.sourceNote ?? (unverified ? tr("chưa xác minh", "unverified") : nil)
        let subtitle = [w.detail, trustNote].compactMap { $0 }.joined(separator: " · ")
        return HStack(spacing: 8) {
            if let kind = w.hazardKind {
                HazardSign(kind: kind, limit: w.limit, size: 34)
            } else if let rk = w.restrictionKind {
                RestrictionSign(kind: rk, vehicle: settings.vehicle, size: 34, unverified: unverified)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(Fmt.distance(w.distance))
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Text(w.title).font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.system(size: 12, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.85)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(bannerBackground(fill, dashed: unverified))
        .foregroundStyle(dimmed ? Color.white : textColor)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Fmt.distance(w.distance)), \(w.title), \(subtitle)")
    }

    /// Đang ở trong đoạn cấm theo giờ: thu thành chip "đến HH:mm" để banner trên cùng vẫn là lời rẽ.
    private var insideBanner: WarningBanner? {
        guard let w = warnings.banner, w.restrictionKind != nil, w.distance <= 0,
              nav.upcomingStep != nil, nav.state == .navigating else { return nil }
        return w
    }

    private var chipItems: [WarningBanner] {
        (insideBanner.map { [$0] } ?? []) + warnings.upcoming
    }

    private var undoButton: some View {
        Button { nav.undoSwitch() } label: {
            Label(tr("Quay lại đường cũ", "Previous route"), systemImage: "arrow.uturn.backward")
                .font(.system(size: 13, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent).tint(palette.route)
    }

    /// Hai cảnh báo kế tiếp, nhỏ gọn, để cảnh báo xa không che mất cảnh báo gần.
    private var chipRow: some View {
        HStack(spacing: 6) {
            ForEach(visibleChips, id: \.id) { w in
                // Nguồn và độ tin cậy của hạn chế ("Từ OSM, chưa đối chiếu", "chưa xác minh"). Khi đang ở trong đoạn cấm,
                // banner thu thành chip này, nên không được làm mất dòng ghi nguồn.
                let trustNote = w.sourceNote ?? (w.restrictionKind != nil && w.severity == .warning ? tr("chưa xác minh", "unverified") : nil)
                HStack(spacing: 4) {
                    if let kind = w.hazardKind {
                        HazardSign(kind: kind, limit: w.limit, size: 24)
                    } else if let rk = w.restrictionKind {
                        RestrictionSign(kind: rk, vehicle: settings.vehicle, size: 24,
                                        unverified: w.severity == .warning)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        Text(w.distance <= 0 ? (w.detail ?? tr("đang cấm", "in force")) : Fmt.distance(w.distance))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        if w.distance <= 0, let note = trustNote {
                            Text(note).font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(dimmed ? Color.black : palette.pill))
                .foregroundStyle(dimmed ? Color.white : palette.pillText)
                .accessibilityElement(children: .combine)
                .accessibilityLabel([w.title, Fmt.distance(w.distance), trustNote].compactMap { $0 }.joined(separator: ", "))
            }
            Spacer(minLength: 0)
        }
    }

    private func noticeBanner(_ text: String, icon: String = "arrow.triangle.branch") -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 13, weight: .bold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(dimmed ? Color.black : palette.route))
            .foregroundStyle(.white)
    }

    private var arrivedBanner: some View {
        VStack(spacing: 6) {
            Label(tr("Đã đến nơi", "Arrived"), systemImage: "mappin.circle.fill").font(.headline)
            if settings.multiStop, let next = nav.queue.stops.first {
                Button {
                    guard let origin = location.location?.coordinate ?? nav.destination?.coordinate else { return }
                    Recents.add(next)
                    Task { await nav.continueToNextStop(from: origin) }
                } label: {
                    if nav.isLoadingNext {
                        ProgressView()
                    } else {
                        Text(tr("Đi tiếp: \(next.name)", "Next: \(next.name)"))
                            .font(.headline).lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 36)
                    }
                }
                .buttonStyle(.borderedProminent).tint(palette.route)
                .disabled(nav.isLoadingNext)
            }
            Button { nav.stop() } label: {
                Text(tr("Xong", "Done")).font(.headline).frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black)
        }
        .frame(maxWidth: .infinity)
        .padding(8)
        .background(bannerBackground(palette.go))
        .foregroundStyle(.white)
    }

    // MARK: Thanh dưới

    private var bottomBar: some View {
        HStack(alignment: .bottom, spacing: 6) {
            speedGauge
            if let lim = warnings.currentLimit {
                SpeedLimitSign(limit: lim, size: 42, blink: warnings.speeding)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                HStack(spacing: 3) {
                    // Dữ liệu cảnh báo chưa đủ (đang tải hoặc thiếu đoạn): hiện dấu hiệu nhỏ, chi tiết nằm ở Cài đặt.
                    if !warnings.dataStatus.isEmpty {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12)).foregroundStyle(.yellow)
                            .accessibilityLabel(warnings.dataStatus)
                    }
                    Text(Fmt.duration(nav.remainingTime)).font(.system(size: 13, weight: .bold))
                }
                Text(Fmt.distance(nav.remainingDistance)).font(.system(size: 13))
            }
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 8).fill(dimmed ? Color.black : palette.pill))
            .foregroundStyle(dimmed ? Color.white : palette.pillText)
            Button { confirmEnd = true } label: {
                Image(systemName: "xmark").font(.system(size: 17, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.borderedProminent).tint(.red)
            .accessibilityLabel(tr("Kết thúc dẫn đường", "End navigation"))
        }
    }

    private var speedGauge: some View {
        VStack(spacing: -2) {
            Text(Fmt.speed(nav.speedKmh, gpsLost: location.gpsLost))
                .font(.system(size: 22, weight: .heavy, design: .rounded))
            Text("km/h").font(.system(size: 10))
        }
        .frame(width: 44, height: 44)
        .background(Circle().fill(warnings.speeding ? palette.danger : (dimmed ? Color.black : palette.pill)))
        .overlay(Circle().strokeBorder(warnings.speeding ? Color.white : Color.clear, lineWidth: 2))
        .foregroundStyle(warnings.speeding ? .white : (dimmed ? Color.white : palette.pillText))
        .accessibilityLabel(location.gpsLost
            ? tr("Tốc độ không có, mất GPS", "Speed unavailable, GPS lost")
            : tr("Tốc độ \(Int(nav.speedKmh.rounded())) ki lô mét trên giờ", "Speed \(Int(nav.speedKmh.rounded())) kilometers per hour"))
    }
}
