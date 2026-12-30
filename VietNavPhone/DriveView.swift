import SwiftUI
import MapKit
import UIKit

/// Màn dẫn đường trên iPhone: bản đồ, chỉ rẽ, cảnh báo, tốc độ.
struct DriveView: View {
    @EnvironmentObject var nav: NavigationEngine
    @EnvironmentObject var warnings: WarningEngine
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var location: LocationService
    @Environment(\.palette) private var palette

    @State private var position: MapCameraPosition = .automatic
    @State private var confirmEnd = false

    var body: some View {
        ZStack {
            if settings.arrowOnly {
                Color.black.ignoresSafeArea()
            } else {
                map
            }
            VStack(spacing: 8) {
                topCards
                Spacer(minLength: 0)
                floatingButtons
                if nav.state != .arrived { bottomCard }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .onChange(of: nav.tick) { follow() }
        .onAppear {
            // Giữ màn hình sáng khi đang dẫn đường.
            UIApplication.shared.isIdleTimerDisabled = nav.state == .navigating
            follow(force: true)
        }
        // Đến nơi thì cho màn hình tự khóa lại; "Đi tiếp" thì giữ sáng trở lại.
        .onChange(of: nav.state) { UIApplication.shared.isIdleTimerDisabled = nav.state == .navigating }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .confirmationDialog(tr("Kết thúc dẫn đường?", "End navigation?"), isPresented: $confirmEnd, titleVisibility: .visible) {
            Button(tr("Kết thúc", "End"), role: .destructive) { nav.stop() }
            Button(tr("Tiếp tục dẫn đường", "Keep navigating"), role: .cancel) {}
        }
    }

    // MARK: Bản đồ

    private var map: some View {
        Map(position: $position) {
            if let r = nav.route {
                MapPolyline(coordinates: r.path.coordinates).stroke(palette.route, lineWidth: 8)
            }
            ForEach(warnings.nearby) { h in
                Annotation("", coordinate: h.hazard.coordinate) {
                    HazardDot(kind: h.hazard.kind)
                }
            }
            if let d = nav.destination {
                Marker(d.name, coordinate: d.coordinate)
            }
            if let c = nav.snapped {
                Annotation("", coordinate: c) {
                    Image(systemName: "location.north.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(.white, palette.route)
                        .shadow(radius: 3)
                }
            }
        }
        .mapStyle(.standard(showsTraffic: settings.showTraffic))
    }

    /// Camera bám theo xe. Người dùng đã tự kéo bản đồ thì thôi bám cho tới khi bấm "Về vị trí".
    private func follow(force: Bool = false) {
        guard force || !position.positionedByUser, let c = nav.snapped else { return }
        let distance = 600.0
        let center = Geo.offset(c, bearing: nav.heading, meters: distance * 0.15)
        let camera = MapCamera(centerCoordinate: center, distance: distance, heading: nav.heading, pitch: 45)
        withAnimation(.linear(duration: 0.9)) { position = .camera(camera) }
    }

    // MARK: Phần trên

    @ViewBuilder private var topCards: some View {
        if nav.state == .arrived {
            arrivedCard
        } else if let step = nav.upcomingStep {
            maneuverCard(step)
        }
        if nav.state == .navigating {
            if let w = warnings.banner { warningCard(w) }
            if !warnings.upcoming.isEmpty { chips }
            // Thiếu dữ liệu cảnh báo phải nói ra, không để im lặng bị hiểu là "không có gì phía trước".
            if warnings.suspended {
                pill(tr("Tạm ngừng cảnh báo", "Alerts paused"), icon: "pause.circle.fill", fill: palette.warn, text: palette.warnText)
            }
            if !warnings.dataStatus.isEmpty {
                pill(warnings.dataStatus, icon: "exclamationmark.triangle.fill", fill: palette.warn, text: palette.warnText)
            }
        }
        if location.gpsLost {
            pill(tr("Mất GPS", "GPS lost"), icon: "location.slash.fill")
        } else if let n = nav.notice {
            pill(n, icon: "arrow.triangle.branch")
        }
        if nav.canUndoSwitch {
            Button { nav.undoSwitch() } label: {
                Label(tr("Quay lại đường cũ", "Previous route"), systemImage: "arrow.uturn.backward")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent).tint(palette.route)
        }
    }

    private func maneuverCard(_ step: Step) -> some View {
        let big = settings.arrowOnly
        let layout = big ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        return layout {
            Image(systemName: step.kind.symbol)
                .font(.system(size: big ? 150 : 46, weight: .black))
            VStack(alignment: big ? .center : .leading, spacing: 2) {
                Text(Fmt.distance(nav.distanceToManeuver))
                    .font(.system(size: big ? 72 : 36, weight: .heavy, design: .rounded))
                Text(nav.isRerouting ? tr("Đang tìm đường mới…", "Finding a new route…") : (step.roadName ?? step.kind.phrase))
                    .font(big ? .title2.bold() : .headline)
                    .multilineTextAlignment(big ? .center : .leading)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: big ? .center : .leading)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.black.opacity(0.85)))
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
    }

    private func warningCard(_ w: WarningBanner) -> some View {
        let unverified = w.restrictionKind != nil && w.severity == .warning
        let fill: Color
        let textColor: Color
        switch w.severity {
        case .danger: (fill, textColor) = (palette.danger, .white)
        case .warning: (fill, textColor) = w.restrictionKind != nil ? (palette.muted, .white) : (palette.warn, palette.warnText)
        case .info: (fill, textColor) = (palette.card, palette.text)
        }
        let subtitle = [w.detail, w.sourceNote ?? (unverified ? tr("chưa xác minh", "unverified") : nil)]
            .compactMap { $0 }.joined(separator: " · ")
        return HStack(spacing: 12) {
            sign(w, size: 52, unverified: unverified)
            VStack(alignment: .leading, spacing: 1) {
                Text(w.distance <= 0 ? tr("Đang trong đoạn này", "You are in this section") : Fmt.distance(w.distance))
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                Text(w.title).font(.headline)
                if !subtitle.isEmpty { Text(subtitle).font(.subheadline) }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(fill)
                if unverified {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(.white, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                }
            }
        }
        .foregroundStyle(textColor)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func sign(_ w: WarningBanner, size: CGFloat, unverified: Bool) -> some View {
        if let kind = w.hazardKind {
            HazardSign(kind: kind, limit: w.limit, size: size)
        } else if let rk = w.restrictionKind {
            RestrictionSign(kind: rk, vehicle: settings.vehicle, size: size, unverified: unverified)
        }
    }

    private var chips: some View {
        HStack(spacing: 8) {
            ForEach(warnings.upcoming, id: \.id) { w in
                // Đang ở trong đoạn cấm mà không còn là banner chính: chip phải giữ dòng ghi nguồn ("Từ OSM, chưa đối chiếu", "chưa xác minh").
                let trustNote = w.sourceNote ?? (w.restrictionKind != nil && w.severity == .warning ? tr("chưa xác minh", "unverified") : nil)
                HStack(spacing: 6) {
                    sign(w, size: 30, unverified: w.restrictionKind != nil && w.severity == .warning)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(w.distance <= 0 ? (w.detail ?? tr("đang cấm", "in force")) : Fmt.distance(w.distance))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                        if w.distance <= 0, let note = trustNote {
                            Text(note).font(.caption2.weight(.semibold)).lineLimit(1)
                        }
                    }
                }
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.pill))
                .foregroundStyle(palette.pillText)
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
        }
    }

    private func pill(_ title: String, icon: String, fill: Color? = nil, text: Color = .white) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.bold())
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(fill ?? palette.route))
            .foregroundStyle(text)
    }

    private var arrivedCard: some View {
        VStack(spacing: 10) {
            Label(tr("Đã đến nơi", "Arrived"), systemImage: "mappin.circle.fill").font(.title2.bold())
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
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .buttonStyle(.borderedProminent).tint(palette.route)
                .disabled(nav.isLoadingNext)
            }
            Button { nav.stop() } label: {
                Text(tr("Xong", "Done")).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(palette.go))
        .foregroundStyle(.white)
    }

    // MARK: Phần dưới

    private var floatingButtons: some View {
        HStack {
            if position.positionedByUser && !settings.arrowOnly {
                Button { follow(force: true) } label: {
                    Label(tr("Về vị trí", "Recenter"), systemImage: "location.fill")
                }
                .buttonStyle(.borderedProminent).tint(palette.route)
            }
            Spacer()
            Button { settings.voiceEnabled.toggle() } label: {
                Image(systemName: settings.voiceEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.title3)
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(.borderedProminent).tint(.black.opacity(0.7))
            .accessibilityLabel(settings.voiceEnabled ? tr("Tắt giọng nói", "Mute voice") : tr("Bật giọng nói", "Unmute voice"))
        }
    }

    private var bottomCard: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(Fmt.speed(nav.speedKmh, gpsLost: location.gpsLost))
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                Text("km/h").font(.caption)
            }
            .frame(minWidth: 72)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 12).fill(warnings.speeding ? palette.danger : Color.clear))
            if let limit = warnings.currentLimit {
                SpeedLimitSign(limit: limit, size: 52, blink: warnings.speeding)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Fmt.duration(nav.remainingTime)).font(.title3.bold())
                Text("\(Fmt.distance(nav.remainingDistance)) · \(Fmt.clock(afterSeconds: nav.remainingTime))")
                    .font(.subheadline)
            }
            Button { confirmEnd = true } label: {
                Image(systemName: "xmark").font(.title2.bold()).frame(width: 30, height: 36)
            }
            .buttonStyle(.borderedProminent).tint(palette.danger)
            .accessibilityLabel(tr("Kết thúc dẫn đường", "End navigation"))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.black.opacity(0.85)))
        .foregroundStyle(.white)
    }
}
