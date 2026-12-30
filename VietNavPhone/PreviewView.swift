import SwiftUI
import MapKit

/// Xem lộ trình trên bản đồ, chọn tuyến rồi bắt đầu, xếp đi sau, lưu hoặc gửi sang đồng hồ.
struct PreviewView: View {
    let place: Place

    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var location: LocationService
    @EnvironmentObject var nav: NavigationEngine
    @EnvironmentObject var saved: SavedPlaces
    @EnvironmentObject var rules: RuleStore
    @EnvironmentObject var sender: WatchSender
    @Environment(\.palette) private var palette

    @State private var routes: [NavRoute] = []
    @State private var selected = 0
    @State private var loading = true
    @State private var errorText: String?
    @State private var position: MapCameraPosition = .automatic
    /// Khi không có GPS, người dùng chọn điểm xuất phát thủ công để vẫn xem được lộ trình.
    @State private var manualOrigin: Place?
    /// Mã của lần tải mới nhất; kết quả của lần cũ về muộn thì bỏ.
    @State private var loadID = UUID()

    /// Đổi một trong các giá trị này thì tính lại đường.
    private struct LoadKey: Hashable {
        let vehicle: VehicleType
        let tolls: Bool
        let highways: Bool
        let weight: Int
        let origin: String
        /// Chỉ ghi "đã có GPS hay chưa", không ghi toạ độ: GPS về thì tính lại một lần, đi tiếp thì không.
        let hasFix: Bool
    }

    private var loadKey: LoadKey {
        LoadKey(vehicle: settings.vehicle, tolls: settings.avoidTolls,
                highways: settings.avoidHighways, weight: settings.truckWeightKg,
                origin: manualOrigin?.id ?? "", hasFix: location.location != nil)
    }

    private var canStart: Bool {
        // Cần GPS thật hoặc chế độ chạy thử để dẫn đường.
        routes.indices.contains(selected) && (location.location != nil || settings.simulate)
    }

    var body: some View {
        VStack(spacing: 0) {
            map
                .frame(minHeight: 220)
            ScrollView {
                VStack(spacing: 12) {
                    vehiclePicker
                    details
                    actions
                }
                .padding()
            }
        }
        .navigationTitle(place.name)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { startButton }
        .task(id: loadKey) {
            Task { await rules.refresh(urlString: settings.rulesURL) }
            await load()
        }
    }

    private var map: some View {
        Map(position: $position) {
            ForEach(Array(routes.enumerated()), id: \.offset) { i, r in
                if i != selected {
                    MapPolyline(coordinates: r.path.coordinates).stroke(.gray, lineWidth: 5)
                }
            }
            if routes.indices.contains(selected) {
                MapPolyline(coordinates: routes[selected].path.coordinates).stroke(palette.route, lineWidth: 7)
            }
            Marker(place.name, coordinate: place.coordinate)
            UserAnnotation()
        }
        .mapStyle(.standard(showsTraffic: settings.showTraffic))
    }

    private var vehiclePicker: some View {
        Picker(tr("Loại xe", "Vehicle"), selection: $settings.vehicle) {
            ForEach(VehicleType.allCases) { v in
                Text(v.title).tag(v)
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder private var details: some View {
        if loading {
            ProgressView()
        } else if routes.indices.contains(selected) {
            let route = routes[selected]
            if routes.count > 1 {
                HStack {
                    ForEach(Array(routes.enumerated()), id: \.offset) { i, r in
                        Button(Fmt.duration(r.duration)) { selected = i }
                            .buttonStyle(.borderedProminent)
                            .tint(selected == i ? palette.route : .gray)
                    }
                }
            }
            VStack(spacing: 2) {
                Text("\(Fmt.distance(route.distance)) · \(Fmt.duration(route.duration))").font(.title2.bold())
                Text(tr("Đến lúc \(Fmt.clock(afterSeconds: route.duration)) · nguồn \(route.providerName)",
                        "Arrive \(Fmt.clock(afterSeconds: route.duration)) · source \(route.providerName)"))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            coverageNotes
        } else if let errorText {
            Text(errorText).foregroundStyle(.orange).multilineTextAlignment(.center)
            originChoices
            Button(tr("Thử lại", "Retry")) {
                Task {
                    location.requestOnce()
                    try? await Task.sleep(for: .seconds(2))
                    await load()
                }
            }
        }
    }

    /// Nói rõ giới hạn của tuyến và dữ liệu giờ cấm, để im lặng không bị hiểu là "không cấm".
    private var coverageNotes: some View {
        VStack(alignment: .leading, spacing: 6) {
            if settings.vehicle != .car && !settings.vietmapAvailable {
                Label(tr("Tuyến tính cho ô tô: Apple Maps chưa có chế độ \(settings.vehicle.title.lowercased()). Hãy theo biển báo thực tế.", "Route is calculated for cars: Apple Maps has no \(settings.vehicle.title.lowercased()) mode. Follow road signs."),
                      systemImage: "info.circle")
                    .foregroundStyle(.orange)
            }
            if settings.restrictionsEnabled {
                let n = rules.rules.filter {
                    $0.appliesTo(settings.vehicle, weightKg: settings.truckWeightKg, on: Date())
                }.count
                Label(n == 0
                      ? tr("File luật chưa có luật giờ cấm cho \(settings.vehicle.title.lowercased()). Thẻ cấm trên OpenStreetMap chỉ được kiểm khi dẫn đường. Không có cảnh báo không có nghĩa là không cấm.", "The rules file has no time bans for \(settings.vehicle.title.lowercased()). OpenStreetMap time-ban tags are only checked while navigating. No alert does not mean no ban.")
                      : tr("File luật có \(n) luật giờ cấm (chưa phủ hết các tuyến); thẻ trên OpenStreetMap được kiểm thêm khi dẫn đường. Không có cảnh báo không có nghĩa là không cấm.", "Time-ban rules in the file: \(n) (not all roads); OpenStreetMap tags are also checked while navigating. No alert does not mean no ban."),
                      systemImage: "clock.badge.exclamationmark")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var originChoices: some View {
        let options = Array(([saved.home, saved.work].compactMap { $0 } + Recents.load()).prefix(4))
        if location.location == nil && !options.isEmpty {
            Text(tr("Đi từ:", "Start from:")).font(.headline)
            ForEach(options, id: \.id) { o in
                Button(o.name) { manualOrigin = o }
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            if settings.multiStop {
                let queued = nav.queue.contains(place)
                Button {
                    if queued { nav.queue.remove(place) } else { _ = nav.queue.add(place) }
                } label: {
                    Label(queued ? tr("Bỏ khỏi đi sau", "Remove from later") : tr("Đi sau", "Go later"),
                          systemImage: queued ? "minus.circle" : "plus.circle")
                        .frame(maxWidth: .infinity)
                }
                .disabled(!queued && nav.queue.isFull)
                if queued {
                    Text(tr("Chọn điểm đến trước rồi bấm Bắt đầu.", "Now pick the first destination and tap Start."))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            Button { sender.send(place) } label: {
                Label(tr("Gửi sang đồng hồ", "Send to watch"), systemImage: "applewatch")
                    .frame(maxWidth: .infinity)
            }
            if !sender.status.isEmpty {
                Text(sender.status).font(.footnote).foregroundStyle(.secondary)
            }

            Menu {
                Button(tr("Đặt làm Nhà", "Set as Home")) { saved.setHome(place) }
                Button(tr("Đặt làm Cơ quan", "Set as Work")) { saved.setWork(place) }
                Button(saved.isFavorite(place) ? tr("Bỏ yêu thích", "Remove favorite") : tr("Thêm yêu thích", "Add favorite")) {
                    saved.toggleFavorite(place)
                }
            } label: {
                Label(tr("Lưu địa điểm", "Save place"), systemImage: "bookmark")
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
    }

    private var startButton: some View {
        Button {
            guard routes.indices.contains(selected) else { return }
            Recents.add(place)
            nav.start(route: routes[selected], destination: place)
        } label: {
            Label(tr("Bắt đầu", "Start"), systemImage: "location.fill")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .tint(palette.go)
        .disabled(!canStart)
        .padding(.horizontal)
        .padding(.bottom, 8)
    }

    private func load() async {
        let id = UUID()
        loadID = id
        loading = true
        errorText = nil
        routes = []
        selected = 0
        // Chưa có vị trí thì xin ngay; khi có, `loadKey` đổi và đường được tính lại.
        if location.location == nil { location.requestOnce() }
        // Khi chạy thử mà chưa có GPS, lấy trung tâm TP.HCM làm điểm xuất phát.
        let fallback = CLLocationCoordinate2D(latitude: 10.7769, longitude: 106.7009)
        guard let origin = location.location?.coordinate ?? manualOrigin?.coordinate
                ?? (settings.simulate ? fallback : nil) else {
            if location.authorization == .denied || location.authorization == .restricted {
                errorText = tr("Chưa được cấp quyền vị trí. Bật trong Cài đặt, hoặc chọn điểm xuất phát bên dưới.", "Location is not allowed. Turn it on in Settings, or choose a starting point below.")
            } else {
                errorText = tr("Chưa có vị trí GPS. Chờ vài giây, ra chỗ thoáng rồi thử lại, hoặc chọn điểm xuất phát bên dưới.", "No GPS fix yet. Wait a few seconds in the open and retry, or choose a starting point below.")
            }
            loading = false
            return
        }
        do {
            let found = try await settings.routingProvider().routes(from: origin, to: place.coordinate,
                                                                    vehicle: settings.vehicle,
                                                                    options: settings.routeOptions)
            guard loadID == id else { return }
            routes = found
        } catch {
            guard loadID == id else { return }
            errorText = error.localizedDescription
        }
        loading = false
        position = .automatic
    }
}
