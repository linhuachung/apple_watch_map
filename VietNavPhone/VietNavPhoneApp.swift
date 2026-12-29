import SwiftUI

/// App iPhone đi kèm: tìm điểm đến rồi gửi sang đồng hồ, hướng dẫn cài thử và giải thích cảnh báo.
/// Dẫn đường và cài đặt vẫn nằm trên Apple Watch; đồng hồ chạy được mà không cần app này.
@main
struct VietNavPhoneApp: App {
    var body: some Scene {
        WindowGroup { PhoneRootView() }
    }
}

struct PhoneRootView: View {
    var body: some View {
        TabView {
            NavigationStack { SendView() }
                .tabItem { Label("Tìm đường", systemImage: "paperplane") }
            NavigationStack { StartView() }
                .tabItem { Label("Bắt đầu", systemImage: "checklist") }
            NavigationStack { VehiclesView() }
                .tabItem { Label("Xe và cảnh báo", systemImage: "bell.badge") }
            NavigationStack { AboutPhoneView() }
                .tabItem { Label("Giới thiệu", systemImage: "info.circle") }
        }
    }
}

// MARK: - Bắt đầu

private struct StepRow: View {
    let title: String
    let detail: String
    @AppStorage private var done: Bool

    init(key: String, title: String, detail: String) {
        self.title = title
        self.detail = detail
        _done = AppStorage(wrappedValue: false, key)
    }

    var body: some View {
        Toggle(isOn: $done) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

struct StartView: View {
    @AppStorage("installTime") private var installTime: Double = 0

    /// Số ngày còn lại của bản cài thử (tài khoản miễn phí hết hạn sau 7 ngày). nil nếu chưa đặt ngày cài.
    private var daysLeft: Int? {
        guard installTime > 0 else { return nil }
        let installed = Date(timeIntervalSince1970: installTime)
        let used = Calendar.current.dateComponents([.day], from: installed, to: Date()).day ?? 0
        return max(0, 7 - used)
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    Image(systemName: "applewatch.radiowaves.left.and.right")
                        .font(.system(size: 40))
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("VietNav chạy trên Apple Watch")
                            .font(.headline)
                        Text("Tìm đường ngay trên đồng hồ, hoặc tìm ở tab Tìm đường trên iPhone rồi gửi sang.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section("Hạn bản cài thử") {
                if let left = daysLeft {
                    HStack {
                        Image(systemName: left <= 1 ? "exclamationmark.triangle.fill" : "clock")
                            .foregroundStyle(left <= 1 ? Color.orange : Color.secondary)
                        Text(left == 0 ? "Có thể đã hết hạn. Cài lại bằng Sideloadly." : "Còn khoảng \(left) ngày")
                    }
                    Button("Đặt lại: tôi vừa cài hôm nay") {
                        installTime = Date().timeIntervalSince1970
                    }
                } else {
                    Text("Tài khoản Apple miễn phí chỉ cài thử được 7 ngày. Bấm nút dưới để app nhắc bạn.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Button("Tôi vừa cài hôm nay") {
                        installTime = Date().timeIntervalSince1970
                    }
                }
            }

            Section("Việc cần làm (chỉ để bạn tự đánh dấu)") {
                StepRow(key: "step1", title: "Bật Chế độ nhà phát triển",
                        detail: "iPhone: Cài đặt → Quyền riêng tư và bảo mật → Chế độ nhà phát triển. Đồng hồ cũng cần bật.")
                StepRow(key: "step2", title: "Tin cậy tài khoản Apple ID",
                        detail: "Cài đặt → Cài đặt chung → VPN và quản lý thiết bị → chọn Apple ID của bạn → Tin cậy.")
                StepRow(key: "step3", title: "Cài app lên đồng hồ",
                        detail: "App Watch trên iPhone → Đồng hồ của tôi → VietNav → Cài đặt.")
                StepRow(key: "step4", title: "Cho phép vị trí trên đồng hồ",
                        detail: "Chọn “Khi dùng app” lần đầu mở VietNav.")
                StepRow(key: "step5", title: "Chọn loại xe trong Cài đặt của app đồng hồ",
                        detail: "Xe máy, ô tô hoặc xe tải. Lựa chọn nằm trên đồng hồ, iPhone chưa đổi được.")
                StepRow(key: "step6", title: "Thử ở nơi an toàn trước",
                        detail: "Đi bộ hoặc ngồi xe do người khác lái. Không nhìn đồng hồ khi đang lái.")
            }

            Section {
                Text("Hướng dẫn đầy đủ nằm trong tệp docs/INSTALL_REAL_WATCH.md của dự án.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("VietNav")
    }
}

// MARK: - Xe và cảnh báo

private struct VehicleInfo: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let points: [String]
}

struct VehiclesView: View {
    private let vehicles: [VehicleInfo] = [
        VehicleInfo(id: "moto", title: "Xe máy", symbol: "scooter", points: [
            "Tốc độ giới hạn ưu tiên số liệu dành riêng cho xe máy trên bản đồ. Nếu không có, app dùng số liệu chung và số này có thể cao hơn quy định cho xe máy.",
            "Có nhắc giờ cấm theo loại xe, nhưng dữ liệu chưa xác minh được đánh dấu rõ.",
            "Apple Maps không tự né đường cấm theo giờ, app chỉ cảnh báo.",
            "App ưu tiên tránh cao tốc khi tìm đường, nhưng tuyến vẫn có thể còn đoạn cao tốc và chưa có cảnh báo riêng cho đoạn đó."
        ]),
        VehicleInfo(id: "car", title: "Ô tô", symbol: "car.fill", points: [
            "Tốc độ giới hạn ưu tiên số liệu dành cho ô tô, sau đó dùng số liệu chung.",
            "Nhắc biển cấm, giờ cấm và cảnh báo vượt tốc độ bằng giọng nói và rung."
        ]),
        VehicleInfo(id: "truck", title: "Xe tải", symbol: "truck.box.fill", points: [
            "Chỉ đọc giới hạn tốc độ khi bản đồ có số liệu riêng cho xe tải. Không có thì app không đưa ra con số.",
            "Có nhắc biển cấm xe tải và giờ cấm. Quy định theo tải trọng cần bạn đối chiếu với biển báo thật."
        ])
    ]

    var body: some View {
        List {
            Section {
                Text("Chọn loại xe trong Cài đặt của app trên đồng hồ. Màn hình này chỉ giải thích cách app cảnh báo cho từng loại xe.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(vehicles) { v in
                Section {
                    ForEach(v.points, id: \.self) { p in
                        Label {
                            Text(p).font(.subheadline)
                        } icon: {
                            Image(systemName: "circle.fill").font(.system(size: 6)).foregroundStyle(.tertiary)
                        }
                    }
                } header: {
                    Label(v.title, systemImage: v.symbol).font(.headline)
                }
            }
            Section("Cách đồng hồ báo cho bạn") {
                Label("Giọng nói tiếng Việt, nếu đồng hồ có giọng vi-VN", systemImage: "speaker.wave.2")
                Label("Rung khi sắp rẽ và khi có cảnh báo", systemImage: "hand.tap")
                Label("Tự đổi đường khi lệch tuyến, có thông báo bằng giọng nói", systemImage: "arrow.triangle.turn.up.right.diamond")
            }
            .font(.subheadline)
        }
        .navigationTitle("Xe và cảnh báo")
    }
}

// MARK: - Giới thiệu

struct AboutPhoneView: View {
    var body: some View {
        List {
            Section("An toàn") {
                Text("Cảnh báo chỉ hỗ trợ, không thay biển báo và luật giao thông. Không nhìn đồng hồ khi đang lái. Không khuyến khích đeo tai nghe khi đi xe máy.")
                    .font(.subheadline)
            }
            Section("Dữ liệu bản đồ") {
                Label("Apple Maps: tìm đường và tìm địa điểm", systemImage: "map")
                Label("OpenStreetMap: biển báo, giới hạn tốc độ, giờ cấm", systemImage: "globe.asia.australia")
                Label("Vietmap: tùy chọn, cần khóa API của bạn", systemImage: "key")
            }
            .font(.subheadline)
            Section("Quyền riêng tư") {
                Text("Vị trí chỉ dùng trên đồng hồ để dẫn đường. Tọa độ dọc tuyến được gửi tới máy chủ bản đồ để lấy đường và biển báo. Nội dung bạn tìm trên iPhone được gửi tới Apple Maps hoặc OpenStreetMap; link rút gọn bạn dán được mở tại Google. App không lưu các nội dung này.")
                    .font(.subheadline)
            }
            Section("Trạng thái bản thử") {
                Text("Gửi điểm đến từ iPhone sang đồng hồ chưa được thử trên máy thật. Cài đặt chưa đồng bộ giữa hai máy. Giờ cấm chưa xác minh sẽ được ghi rõ là “chưa xác minh”.")
                    .font(.subheadline)
            }
        }
        .navigationTitle("Giới thiệu")
    }
}
