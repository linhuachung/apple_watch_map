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
                    Label("Chưa cấp quyền vị trí", systemImage: "location.slash.fill")
                        .font(.system(size: 14, weight: .bold))
                    Text("Bật trong Cài đặt đồng hồ > Quyền riêng tư > Dịch vụ định vị. Bạn vẫn tìm được điểm đến và xem lộ trình từ một nơi bạn chọn.")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }

            if let p = inbox.destination {
                Section("Từ iPhone") {
                    NavigationLink(value: p) {
                        Label { PlaceRow(place: p) } icon: { Image(systemName: "iphone").foregroundStyle(palette.route) }
                    }
                }
            }

            if results.isEmpty && !loading {
                Section("Đã lưu") {
                    savedRow(title: "Nhà", symbol: "house.fill", place: saved.home)
                    savedRow(title: "Cơ quan", symbol: "building.2.fill", place: saved.work)
                    ForEach(saved.favorites) { p in
                        NavigationLink(value: p) {
                            Label { PlaceRow(place: p) } icon: { Image(systemName: "star.fill").foregroundStyle(.yellow) }
                        }
                    }
                }
                if !recents.isEmpty {
                    Section("Gần đây") {
                        ForEach(recents) { p in
                            NavigationLink(value: p) { PlaceRow(place: p) }
                        }
                    }
                }
            }

            if isMoving {
                Label("Đang di chuyển: chỉ chọn nơi đã lưu. Hãy dừng xe an toàn để tìm địa điểm mới.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.orange)
            } else {
                // Trên đồng hồ ô này mở bảng đọc giọng nói / viết tay.
                TextField("Nói hoặc gõ điểm đến", text: $query)
                    .submitLabel(.search)
                    .frame(minHeight: 44)
                    .onSubmit { Task { await runSearch() } }
            }

            if loading { ProgressView() }

            if searched && results.isEmpty && !loading {
                Text("Không tìm thấy").foregroundStyle(.secondary)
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
            }
        }
        .onAppear {
            recents = Recents.load()
            location.requestOnce()      // làm mới vị trí để gợi ý gần đây và khóa theo tốc độ luôn đúng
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
                    Text("Chưa đặt").font(.system(size: 12)).foregroundStyle(.secondary)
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

    /// Đổi một trong các giá trị này thì tính lại đường.
    private struct LoadKey: Hashable {
        let vehicle: VehicleType
        let tolls: Bool
        let highways: Bool
        let weight: Int
        let origin: String
    }

    private var loadKey: LoadKey {
        LoadKey(vehicle: settings.vehicle, tolls: settings.avoidTolls,
                highways: settings.avoidHighways, weight: settings.truckWeightKg,
                origin: manualOrigin?.id ?? "")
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
                    Text("\(Fmt.duration(route.duration)) · đến lúc \(Fmt.clock(afterSeconds: route.duration))")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                    Text("Nguồn: \(route.providerName) · tính lúc \(Fmt.clock(route.computedAt))")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                    coverageNotes
                } else if let errorText {
                    Text(errorText).font(.system(size: 13)).foregroundStyle(.orange).multilineTextAlignment(.center)
                    originChoices
                    Button("Thử lại") {
                        Task {
                            location.requestOnce()
                            try? await Task.sleep(for: .seconds(2))
                            await load()
                        }
                    }
                }

                NavigationLink("Tùy chọn tuyến") { RouteOptionsView() }
                    .font(.system(size: 13))

                saveMenu
            }
        }
        .navigationTitle("Lộ trình")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Nút Bắt đầu luôn nằm dưới cùng, không phải cuộn mới thấy.
            ToolbarItem(placement: .bottomBar) {
                Button {
                    guard routes.indices.contains(selected) else { return }
                    Recents.add(place)
                    nav.start(route: routes[selected], destination: place)
                } label: {
                    Label("Bắt đầu", systemImage: "location.fill")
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
                Label("Tuyến tính cho ô tô: Apple Maps chưa có chế độ \(settings.vehicle.title.lowercased()). Hãy theo biển báo thực tế.",
                      systemImage: "info.circle")
                    .font(.system(size: 12)).foregroundStyle(.orange)
            }
            if settings.restrictionsEnabled {
                let n = rules.rules.filter {
                    $0.appliesTo(settings.vehicle, weightKg: settings.truckWeightKg, on: Date())
                }.count
                Label(n == 0
                      ? "Chưa có luật giờ cấm nào cho \(settings.vehicle.title.lowercased()) trong dữ liệu. Không có cảnh báo không có nghĩa là không cấm."
                      : "Có \(n) luật giờ cấm trong dữ liệu (chưa phủ hết các tuyến). Không có cảnh báo không có nghĩa là không cấm.",
                      systemImage: "clock.badge.exclamationmark")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    /// Chưa có GPS: chọn nơi đã lưu làm điểm xuất phát để vẫn xem lộ trình.
    @ViewBuilder private var originChoices: some View {
        let options = ([saved.home, saved.work].compactMap { $0 } + Recents.load()).prefix(4)
        if location.location == nil && !options.isEmpty {
            Text("Đi từ:").font(.system(size: 13, weight: .semibold))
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
        return extra <= 0 ? "Nhanh nhất" : "+\(extra) phút"
    }

    // watchOS không có `Menu`, dùng hộp chọn.
    private var saveMenu: some View {
        Button { showingSaveOptions = true } label: {
            Label("Lưu địa điểm", systemImage: "bookmark").font(.system(size: 13))
        }
        .confirmationDialog("Lưu địa điểm", isPresented: $showingSaveOptions) {
            Button("Đặt làm Nhà") { saved.setHome(place) }
            Button("Đặt làm Cơ quan") { saved.setWork(place) }
            Button(saved.isFavorite(place) ? "Bỏ yêu thích" : "Thêm yêu thích") { saved.toggleFavorite(place) }
        }
    }

    private func load() async {
        loading = true
        errorText = nil
        routes = []
        selected = 0
        // Khi chạy thử trên Simulator mà chưa có GPS, lấy trung tâm TP.HCM làm điểm xuất phát.
        let fallback = CLLocationCoordinate2D(latitude: 10.7769, longitude: 106.7009)
        guard let origin = location.location?.coordinate ?? manualOrigin?.coordinate
                ?? (settings.simulate ? fallback : nil) else {
            if location.authorization == .denied || location.authorization == .restricted {
                errorText = "Chưa được cấp quyền vị trí. Bật trong Cài đặt, hoặc chọn điểm xuất phát bên dưới."
            } else {
                errorText = "Chưa có vị trí GPS. Chờ vài giây, ra chỗ thoáng rồi thử lại, hoặc chọn điểm xuất phát bên dưới."
            }
            loading = false
            return
        }
        do {
            routes = try await settings.routingProvider().routes(from: origin, to: place.coordinate,
                                                                  vehicle: settings.vehicle,
                                                                  options: settings.routeOptions)
        } catch {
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
            Toggle("Tránh thu phí", isOn: $settings.avoidTolls)
            Toggle("Tránh cao tốc", isOn: $settings.avoidHighways)
        }
        .navigationTitle("Tùy chọn")
    }
}
