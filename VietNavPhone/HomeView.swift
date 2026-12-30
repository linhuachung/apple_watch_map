import SwiftUI

/// Màn đầu trên iPhone: tìm điểm đến, dán link bản đồ, chọn nơi đã lưu.
struct HomeView: View {
    @EnvironmentObject var location: LocationService
    @EnvironmentObject var saved: SavedPlaces
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var nav: NavigationEngine

    @State private var path: [Place] = []
    @State private var query = ""
    @State private var link = ""
    @State private var results: [Place] = []
    @State private var recents: [Place] = []
    @State private var searching = false
    @State private var message = ""

    private var locationDenied: Bool {
        location.authorization == .denied || location.authorization == .restricted
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if locationDenied {
                    Section {
                        Label(tr("Chưa cấp quyền vị trí. Bật trong Cài đặt của iPhone > VietNav > Vị trí.",
                                 "Location not allowed. Turn it on in iPhone Settings > VietNav > Location."),
                              systemImage: "location.slash.fill")
                            .foregroundStyle(.orange)
                    }
                }

                Section {
                    TextField(tr("Tìm tên hoặc địa chỉ", "Search name or address"), text: $query)
                        .submitLabel(.search)
                        .onSubmit { Task { await search(query) } }
                    if searching { ProgressView() }
                    if !message.isEmpty { Text(message).foregroundStyle(.secondary) }
                }

                if !results.isEmpty {
                    Section(tr("Kết quả", "Results")) {
                        ForEach(results) { p in row(p, symbol: "mappin.circle") }
                        Button(tr("Xóa kết quả", "Clear results"), role: .destructive) {
                            results = []
                            query = ""
                        }
                    }
                }

                Section(tr("Từ link Google Maps", "From a Google Maps link")) {
                    PasteButton(payloadType: String.self) { strings in
                        guard let text = strings.first else { return }
                        Task { @MainActor in
                            link = text
                            await open(text)
                        }
                    }
                    TextField(tr("Hoặc dán link, toạ độ", "Or paste a link or coordinates"), text: $link)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit { Task { await open(link) } }
                }

                if settings.multiStop && !nav.queue.stops.isEmpty {
                    Section(tr("Đi sau", "Later stops")) {
                        ForEach(nav.queue.stops) { p in row(p, symbol: "flag") }
                            .onDelete { offsets in
                                offsets.map { nav.queue.stops[$0] }.forEach { nav.queue.remove($0) }
                            }
                    }
                }

                Section(tr("Đã lưu", "Saved")) {
                    if let p = saved.home { row(p, symbol: "house.fill") }
                    if let p = saved.work { row(p, symbol: "building.2.fill") }
                    ForEach(saved.favorites) { p in row(p, symbol: "star.fill") }
                    if saved.home == nil && saved.work == nil && saved.favorites.isEmpty {
                        Text(tr("Chưa có. Lưu địa điểm ở màn lộ trình.", "Nothing yet. Save places on the route screen."))
                            .foregroundStyle(.secondary)
                    }
                }

                if !recents.isEmpty {
                    Section(tr("Gần đây", "Recent")) {
                        ForEach(recents) { p in row(p, symbol: "clock") }
                    }
                }
            }
            .navigationTitle("VietNav")
            .navigationDestination(for: Place.self) { PreviewView(place: $0) }
            .onAppear {
                recents = Recents.load()
                location.requestOnce()
            }
            // Đã xóa lịch sử và nơi đã lưu trong Cài đặt: bỏ các bản sao còn trong bộ nhớ của màn này.
            .onReceive(NotificationCenter.default.publisher(for: .vietNavDataCleared)) { _ in
                recents = []
                results = []
                query = ""
                link = ""
                message = ""
                path = []           // đóng màn xem trước đang mở (nó mang tên và tọa độ của một điểm đã xóa)
                // Dòng "Đã gửi ..." và điểm đến gửi gần nhất trong ngữ cảnh WatchConnectivity do WatchSender tự xóa.
            }
        }
    }

    private func row(_ p: Place, symbol: String) -> some View {
        NavigationLink(value: p) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(p.name).lineLimit(2)
                    if !p.subtitle.isEmpty {
                        Text(p.subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            } icon: {
                Image(systemName: symbol)
            }
        }
    }

    private func search(_ text: String) async {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        searching = true
        message = ""
        results = []
        results = await PlaceSearch.search(q, near: location.location?.coordinate)
        searching = false
        if results.isEmpty { message = tr("Không tìm thấy", "Nothing found") }
    }

    private func open(_ text: String) async {
        message = ""
        results = []
        var input = text
        if let url = SharedMapLink.firstURL(in: text), SharedMapLink.isShortLink(url) {
            searching = true
            let full = await Self.expand(url)
            searching = false
            guard let full else {
                message = tr("Không mở được link rút gọn. Kiểm tra mạng rồi thử lại.",
                             "Could not open the short link. Check the network and retry.")
                return
            }
            input = full.absoluteString
        }
        switch SharedMapLink.parse(input) {
        case .place(let p):
            results = [p]
            path.append(p)
        case .query(let q):
            query = q
            await search(q)
        case nil:
            message = tr("Không đọc được địa điểm từ nội dung này.", "No place found in this text.")
        }
    }

    /// Mở link rút gọn; URLSession tự theo chuyển hướng, ta lấy địa chỉ cuối.
    private static func expand(_ url: URL) async -> URL? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let response = try? await PrivateSession.shared.data(for: request).1
        return response?.url
    }
}
