import SwiftUI

// Hướng dẫn cài thử và giải thích cảnh báo theo loại xe.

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

struct GuideView: View {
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
                Label(tr("VietNav dẫn đường ngay trên iPhone, hoặc trên Apple Watch.",
                         "VietNav navigates on iPhone or on Apple Watch."),
                      systemImage: "applewatch.radiowaves.left.and.right")
                NavigationLink(tr("Cảnh báo theo loại xe", "Alerts by vehicle")) { VehiclesView() }
            }

            Section(tr("Hạn bản cài thử", "Test install expiry")) {
                if let left = daysLeft {
                    Label(left == 0 ? tr("Có thể đã hết hạn. Cài lại bằng Sideloadly.", "May have expired. Reinstall with Sideloadly.")
                                    : tr("Còn khoảng \(left) ngày", "About \(left) days left"),
                          systemImage: left <= 1 ? "exclamationmark.triangle.fill" : "clock")
                    Button(tr("Đặt lại: tôi vừa cài hôm nay", "Reset: installed today")) {
                        installTime = Date().timeIntervalSince1970
                    }
                } else {
                    Text(tr("Tài khoản Apple miễn phí chỉ cài thử được 7 ngày. Bấm nút dưới để app nhắc bạn.",
                            "A free Apple account allows 7 days of testing. Tap below to get a countdown."))
                        .font(.footnote).foregroundStyle(.secondary)
                    Button(tr("Tôi vừa cài hôm nay", "I installed today")) {
                        installTime = Date().timeIntervalSince1970
                    }
                }
            }

            Section(tr("Cài lên đồng hồ (tự đánh dấu)", "Install on the watch (your checklist)")) {
                StepRow(key: "step1", title: tr("Bật Chế độ nhà phát triển", "Turn on Developer Mode"),
                        detail: tr("iPhone: Cài đặt → Quyền riêng tư và bảo mật → Chế độ nhà phát triển. Đồng hồ cũng cần bật.",
                                   "iPhone: Settings → Privacy & Security → Developer Mode. The watch needs it too."))
                StepRow(key: "step2", title: tr("Tin cậy tài khoản Apple ID", "Trust your Apple ID"),
                        detail: tr("Cài đặt → Cài đặt chung → VPN và quản lý thiết bị → chọn Apple ID của bạn → Tin cậy.",
                                   "Settings → General → VPN & Device Management → your Apple ID → Trust."))
                StepRow(key: "step3", title: tr("Cài app lên đồng hồ", "Install the watch app"),
                        detail: tr("App Watch trên iPhone → Đồng hồ của tôi → VietNav → Cài đặt.",
                                   "Watch app on iPhone → My Watch → VietNav → Install."))
                StepRow(key: "step6", title: tr("Thử ở nơi an toàn trước", "Test somewhere safe first"),
                        detail: tr("Đi bộ hoặc ngồi xe do người khác lái. Không nhìn màn hình khi đang lái.",
                                   "Walk, or ride as a passenger. Do not look at the screen while riding."))
            }

            Section(tr("Lưu ý", "Note")) {
                Text(tr("iPhone và đồng hồ có cài đặt, địa điểm đã lưu riêng, chưa đồng bộ.",
                        "iPhone and watch keep separate settings and saved places; they do not sync yet."))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(tr("Hướng dẫn", "Guide"))
    }
}

private struct VehicleInfo: Identifiable {
    let id: String
    let title: String
    let symbol: String
    let points: [String]
}

struct VehiclesView: View {
    private var vehicles: [VehicleInfo] {
        [
            VehicleInfo(id: "moto", title: VehicleType.motorcycle.title, symbol: "scooter", points: [
                tr("Tốc độ giới hạn ưu tiên số liệu dành riêng cho xe máy trên bản đồ. Nếu không có, app dùng số liệu chung và số này có thể cao hơn quy định cho xe máy.",
                   "Speed limits prefer motorbike-specific map data. Otherwise the general value is used, which may be higher than the motorbike limit."),
                tr("Có nhắc giờ cấm theo loại xe, nhưng dữ liệu chưa xác minh được đánh dấu rõ.",
                   "Time bans are shown per vehicle; unverified data is clearly marked."),
                tr("Apple Maps không tự né đường cấm theo giờ, app chỉ cảnh báo.",
                   "Apple Maps does not avoid time-banned roads; the app only warns."),
                tr("App ưu tiên tránh cao tốc khi tìm đường, nhưng tuyến vẫn có thể còn đoạn cao tốc và chưa có cảnh báo riêng cho đoạn đó.",
                   "Highways are avoided where possible, but a route may still include one and there is no separate alert for it.")
            ]),
            VehicleInfo(id: "car", title: VehicleType.car.title, symbol: "car.fill", points: [
                tr("Tốc độ giới hạn ưu tiên số liệu dành cho ô tô, sau đó dùng số liệu chung.",
                   "Speed limits prefer car-specific data, then the general value."),
                tr("Nhắc biển cấm, giờ cấm và cảnh báo vượt tốc độ bằng giọng nói và rung.",
                   "Signs, time bans and speeding are announced with voice and haptics.")
            ]),
            VehicleInfo(id: "truck", title: VehicleType.truck.title, symbol: "truck.box.fill", points: [
                tr("Chỉ đọc giới hạn tốc độ khi bản đồ có số liệu riêng cho xe tải. Không có thì app không đưa ra con số.",
                   "Speed limits are shown only when the map has truck-specific data."),
                tr("Có nhắc biển cấm xe tải và giờ cấm. Quy định theo tải trọng cần bạn đối chiếu với biển báo thật.",
                   "Truck bans and time bans are shown. Check weight rules against real signs.")
            ])
        ]
    }

    var body: some View {
        List {
            ForEach(vehicles) { v in
                Section {
                    ForEach(v.points, id: \.self) { p in
                        Text(p).font(.subheadline)
                    }
                } header: {
                    Label(v.title, systemImage: v.symbol).font(.headline)
                }
            }
        }
        .navigationTitle(tr("Xe và cảnh báo", "Vehicles and alerts"))
    }
}
