import SwiftUI
import CoreLocation

struct RootView: View {
    @EnvironmentObject var nav: NavigationEngine
    @Environment(\.palette) private var palette

    var body: some View {
        switch nav.state {
        case .navigating, .arrived:
            NavigationScreen()
        case .idle:
            NavigationStack { SearchView() }
                .containerBackground(palette.background, for: .navigation)
        }
    }
}

struct PlaceRow: View {
    let place: Place
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(place.name).font(.headline).lineLimit(2)
            if !place.subtitle.isEmpty {
                Text(place.subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
        }
    }
}

struct SearchView: View {
    @EnvironmentObject var location: LocationService
    @EnvironmentObject var saved: SavedPlaces
    @EnvironmentObject var inbox: PhoneInbox
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var nav: NavigationEngine
    @Environment(\.palette) private var palette
    @State private var query = ""
    @State private var results: [Place] = []
    @State private var loading = false
    @State private var searched = false
    @State private var recents: [Place] = []

    /// Xe đang chạy nhanh hơn khoảng 10 km/h: khóa nhập để người lái không phải thao tác đồng hồ.
    private var isMoving: Bool {
        guard let l = location.location, abs(l.timestamp.timeIntervalSinceNow) < 10 else { return false }
        return l.speed > 3
    }

    private var locationDenied: Bool {
        location.authorization == .denied || location.authorization == .restricted
    }

    var body: some View {
        List {
            if locationDenied {
                VStack(alignment: .leading, spacing: 2) {
                    Label(tr("Chưa cấp quyền vị trí", "Location not allowed"), systemImage: "location.slash.fill")
                        .font(.system(size: 14, weight: .bold))
                    Text(tr("Bật trong Cài đặt đồng hồ > Quyền riêng tư > Dịch vụ định vị. Bạn vẫn tìm được điểm đến và xem lộ trình từ một nơi bạn chọn.", "Turn it on in the watch Settings > Privacy > Location Services. You can still search and preview a route from a place you choose."))
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }

            if let p = inbox.destination {
                Section(tr("Từ iPhone", "From iPhone")) {
                    NavigationLink(value: p) {
                        Label { PlaceRow(place: p) } icon: { Image(systemName: "iphone").foregroundStyle(palette.route) }
                    }
                }
            }

            if settings.multiStop && !nav.queue.stops.isEmpty {
                Section(tr("Đi sau", "Later stops")) {
                    ForEach(nav.queue.stops) { p in
                        NavigationLink(value: p) { PlaceRow(place: p) }
                    }
                    .onDelete { offsets in
                        offsets.map { nav.queue.stops[$0] }.forEach { nav.queue.remove($0) }
                    }
                }
            }

            if results.isEmpty && !loading {
                Section(tr("Đã lưu", "Saved")) {
                    savedRow(title: tr("Nhà", "Home"), symbol: "house.fill", place: saved.home)
                    savedRow(title: tr("Cơ quan", "Work"), symbol: "building.2.fill", place: saved.work)
                    ForEach(saved.favorites) { p in
                        NavigationLink(value: p) {
                            Label { PlaceRow(place: p) } icon: { Image(systemName: "star.fill").foregroundStyle(.yellow) }
                        }
                    }
                }
                if !recents.isEmpty {
                    Section(tr("Gần đây", "Recent")) {
                        ForEach(recents) { p in
                            NavigationLink(value: p) { PlaceRow(place: p) }
                        }
                    }
                }
            }

            if isMoving {
                Label(tr("Đang di chuyển: chỉ chọn nơi đã lưu. Hãy dừng xe an toàn để tìm địa điểm mới.", "Moving: saved places only. Stop safely to search for a new place."),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.orange)
            } else {
                // Trên đồng hồ ô này mở bảng đọc giọng nói / viết tay.
                TextField(tr("Nói hoặc gõ điểm đến", "Say or type a destination"), text: $query)
                    .submitLabel(.search)
                    .frame(minHeight: 44)
                    .onSubmit { Task { await runSearch() } }
            }

            if loading { ProgressView() }

            if searched && results.isEmpty && !loading {
                Text(tr("Không tìm thấy", "Nothing found")).foregroundStyle(.secondary)
            }

            ForEach(results) { p in
                NavigationLink(value: p) { PlaceRow(place: p) }
            }
        }
        .navigationTitle("VietNav")
        .navigationDestination(for: Place.self) { RoutePreviewView(place: $0) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(destination: SettingsView()) { Image(systemName: "gearshape") }
                    .accessibilityLabel(tr("Cài đặt", "Settings"))
            }
        }
        .onAppear {
            recents = Recents.load()
            location.requestOnce()      // làm mới vị trí để gợi ý gần đây và khóa theo tốc độ luôn đúng
        }
        // Đã xóa lịch sử và nơi đã lưu trong Cài đặt: bỏ các bản sao còn trong bộ nhớ của màn này.
        .onReceive(NotificationCenter.default.publisher(for: .vietNavDataCleared)) { _ in
            recents = []
            results = []
            searched = false
            query = ""
            inbox.clear()
        }
    }

    @ViewBuilder
    private func savedRow(title: String, symbol: String, place: Place?) -> some View {
        if let place {
            NavigationLink(value: place) {
                Label {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title).font(.headline)
                        Text(place.name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                } icon: { Image(systemName: symbol).foregroundStyle(palette.route) }
            }
        } else {
            Label {
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.headline)
                    Text(tr("Chưa đặt", "Not set")).font(.system(size: 12)).foregroundStyle(.secondary)
                }
            } icon: { Image(systemName: symbol).foregroundStyle(.secondary) }
        }
    }

    private func runSearch() async {
        loading = true
        searched = true
        results = await PlaceSearch.search(query, near: location.location?.coordinate)
        loading = false
    }
}

struct RoutePreviewView: View {
    let place: Place
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var location: LocationService
    @EnvironmentObject var nav: NavigationEngine
    @EnvironmentObject var saved: SavedPlaces
    @EnvironmentObject var rules: RuleStore
    @Environment(\.palette) private var palette

    @State private var routes: [NavRoute] = []
    @State private var selected = 0
    @State private var loading = true
    @State private var errorText: String?
    /// Khi không có GPS (từ chối quyền), người dùng chọn điểm xuất phát thủ công để vẫn xem được lộ trình.
    @State private var manualOrigin: Place?
    @State private var showingSaveOptions = false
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
                highways: settings.avoidHighways, weight: settings.truckCargoKg,
                origin: manualOrigin?.id ?? "", hasFix: location.location != nil)
    }

    private var canStart: Bool {
        // Cần GPS thật hoặc chế độ chạy thử để dẫn đường.
        routes.indices.contains(selected) && (location.location != nil || settings.simulate)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text(place.name).font(.headline).multilineTextAlignment(.center).lineLimit(2)

                HStack(spacing: 6) {
                    ForEach(VehicleType.allCases) { v in
                        Button {
                            settings.vehicle = v
                        } label: {
                            Image(systemName: v.symbol)
                                .frame(maxWidth: .infinity, minHeight: 32)
                        }
                        .tint(settings.vehicle == v ? palette.route : .gray)
                        .buttonStyle(.borderedProminent)
                        .accessibilityLabel(v.title)
                    }
                }

                if loading {
                    ProgressView()
                } else if routes.indices.contains(selected) {
                    let route = routes[selected]
                    if routes.count > 1 { routePicker }
                    Text(Fmt.distance(route.distance)).font(.title3.bold())
                    Text(tr("\(Fmt.duration(route.duration)) · đến lúc \(Fmt.clock(afterSeconds: route.duration))", "\(Fmt.duration(route.duration)) · arrive \(Fmt.clock(afterSeconds: route.duration))"))
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                    Text(tr("Nguồn: \(route.providerName) · tính lúc \(Fmt.clock(route.computedAt))", "Source: \(route.providerName) · at \(Fmt.clock(route.computedAt))"))
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                    coverageNotes
                } else if let errorText {
                    Text(errorText).font(.system(size: 13)).foregroundStyle(.orange).multilineTextAlignment(.center)
                    originChoices
                    Button(tr("Thử lại", "Retry")) {
                        Task {
                            location.requestOnce()
                            try? await Task.sleep(for: .seconds(2))
                            await load()
                        }
                    }
                }

                NavigationLink(tr("Tùy chọn tuyến", "Route options")) { RouteOptionsView() }
                    .font(.system(size: 13))

                if settings.multiStop { queueButton }

                saveMenu
            }
        }
        .navigationTitle(tr("Lộ trình", "Route"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Nút Bắt đầu luôn nằm dưới cùng, không phải cuộn mới thấy.
            ToolbarItem(placement: .bottomBar) {
                Button {
                    guard routes.indices.contains(selected) else { return }
                    Recents.add(place)
                    nav.start(route: routes[selected], destination: place)
                } label: {
                    Label(tr("Bắt đầu", "Start"), systemImage: "location.fill")
                }
                .tint(palette.go)
                .disabled(!canStart)
            }
        }
        .task(id: loadKey) {
            // Làm mới file luật ngay lúc xem lộ trình, để chuyến này dùng luật mới nhất.
            Task { await rules.refresh(urlString: settings.rulesURL) }
            await load()
        }
    }

    /// Nói rõ giới hạn của tuyến và dữ liệu giờ cấm, để im lặng không bị hiểu là "không cấm".
    private var coverageNotes: some View {
        VStack(alignment: .leading, spacing: 3) {
            if settings.vehicle != .car && !settings.vietmapAvailable {
                Label(tr("Tuyến tính cho ô tô: Apple Maps chưa có chế độ \(settings.vehicle.title.lowercased()). Hãy theo biển báo thực tế.", "Route is calculated for cars: Apple Maps has no \(settings.vehicle.title.lowercased()) mode. Follow road signs."),
                      systemImage: "info.circle")
                    .font(.system(size: 12)).foregroundStyle(.orange)
            }
            if settings.restrictionsEnabled {
                let n = rules.rules.filter {
                    $0.appliesTo(settings.vehicle, cargoKg: settings.truckCargoKg, on: Date())
                }.count
                Label(n == 0
                      ? tr("File luật chưa có luật giờ cấm cho \(settings.vehicle.title.lowercased()). Thẻ cấm trên OpenStreetMap chỉ được kiểm khi dẫn đường. Không có cảnh báo không có nghĩa là không cấm.", "The rules file has no time bans for \(settings.vehicle.title.lowercased()). OpenStreetMap time-ban tags are only checked while navigating. No alert does not mean no ban.")
                      : tr("File luật có \(n) luật giờ cấm (chưa phủ hết các tuyến); thẻ trên OpenStreetMap được kiểm thêm khi dẫn đường. Không có cảnh báo không có nghĩa là không cấm.", "Time-ban rules in the file: \(n) (not all roads); OpenStreetMap tags are also checked while navigating. No alert does not mean no ban."),
                      systemImage: "clock.badge.exclamationmark")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    /// Chưa có GPS: chọn nơi đã lưu làm điểm xuất phát để vẫn xem lộ trình.
    @ViewBuilder private var originChoices: some View {
        let options = ([saved.home, saved.work].compactMap { $0 } + Recents.load()).prefix(4)
        if location.location == nil && !options.isEmpty {
            Text(tr("Đi từ:", "Start from:")).font(.system(size: 13, weight: .semibold))
            ForEach(Array(options), id: \.id) { o in
                Button(o.name) { manualOrigin = o }
                    .font(.system(size: 13))
            }
        }
    }

    private var routePicker: some View {
        VStack(spacing: 4) {
            ForEach(Array(routes.enumerated()), id: \.offset) { i, r in
                Button {
                    selected = i
                } label: {
                    HStack {
                        Text(Fmt.duration(r.duration)).font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Text(diffText(i, r)).font(.system(size: 12))
                    }
                    .frame(maxWidth: .infinity, minHeight: 28)
                }
                .tint(selected == i ? palette.route : .gray)
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func diffText(_ i: Int, _ r: NavRoute) -> String {
        guard let fastest = routes.map(\.duration).min() else { return "" }
        let extra = Int(((r.duration - fastest) / 60).rounded())
        return extra <= 0 ? tr("Nhanh nhất", "Fastest") : tr("+\(extra) phút", "+\(extra) min")
    }

    /// Xếp địa điểm này vào hàng "đi sau". Chọn điểm đến đầu tiên rồi bấm Bắt đầu như thường.
    @ViewBuilder private var queueButton: some View {
        let queued = nav.queue.contains(place)
        Button {
            if queued { nav.queue.remove(place) } else { _ = nav.queue.add(place) }
        } label: {
            Label(queued ? tr("Bỏ khỏi đi sau", "Remove from later") : tr("Đi sau", "Go later"),
                  systemImage: queued ? "minus.circle" : "plus.circle")
                .font(.system(size: 13))
        }
        .disabled(!queued && nav.queue.isFull)
        if queued {
            Text(tr("Chọn điểm đến trước rồi bấm Bắt đầu.", "Now pick the first destination and tap Start."))
                .font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }

    // watchOS không có `Menu`, dùng hộp chọn.
    private var saveMenu: some View {
        Button { showingSaveOptions = true } label: {
            Label(tr("Lưu địa điểm", "Save place"), systemImage: "bookmark").font(.system(size: 13))
        }
        .confirmationDialog(tr("Lưu địa điểm", "Save place"), isPresented: $showingSaveOptions) {
            Button(tr("Đặt làm Nhà", "Set as Home")) { saved.setHome(place) }
            Button(tr("Đặt làm Cơ quan", "Set as Work")) { saved.setWork(place) }
            Button(saved.isFavorite(place) ? tr("Bỏ yêu thích", "Remove favorite") : tr("Thêm yêu thích", "Add favorite")) { saved.toggleFavorite(place) }
        }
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
        // Khi chạy thử trên Simulator mà chưa có GPS, lấy trung tâm TP.HCM làm điểm xuất phát.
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
    }
}

/// Tùy chọn tuyến, tách khỏi màn lộ trình để màn đó gọn và nút Bắt đầu luôn thấy.
struct RouteOptionsView: View {
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        List {
            Toggle(tr("Tránh thu phí", "Avoid tolls"), isOn: $settings.avoidTolls)
            Toggle(tr("Tránh cao tốc", "Avoid highways"), isOn: $settings.avoidHighways)
        }
        .navigationTitle(tr("Tùy chọn", "Options"))
    }
}
