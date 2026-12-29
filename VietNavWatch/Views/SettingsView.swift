import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var rules: RuleStore
    @EnvironmentObject var saved: SavedPlaces
    @EnvironmentObject var warnings: WarningEngine

    var body: some View {
        List {
            Section("Giao diện") {
                Picker("Giao diện", selection: $settings.themeMode) {
                    ForEach(ThemeMode.allCases) { m in
                        Label(m.title, systemImage: m.symbol).tag(m)
                    }
                }
                if settings.themeMode == .auto {
                    Text("Sáng từ 07:00 đến 17:00, tối còn lại. Bản đồ đổi theo.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Toggle("Chỉ mũi tên", isOn: $settings.arrowOnly)
                Text("Ẩn bản đồ khi dẫn đường, mũi tên và khoảng cách to hơn.")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Section("Phương tiện") {
                Picker("Loại xe", selection: $settings.vehicle) {
                    ForEach(VehicleType.allCases) { v in
                        Label(v.title, systemImage: v.symbol).tag(v)
                    }
                }
                if settings.vehicle == .truck {
                    Stepper("Tải trọng: \(Fmt.tons(settings.truckWeightKg))",
                            value: $settings.truckWeightKg, in: 500...40_000, step: 500)
                    Text("Dùng để lọc luật cấm theo tải trọng và gửi cho Vietmap. Apple Maps không có chế độ xe tải nên chỉ cảnh báo, không tự né đường cấm.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            Section("Tuyến đường") {
                Toggle("Tránh thu phí", isOn: $settings.avoidTolls)
                Toggle("Tránh cao tốc", isOn: $settings.avoidHighways)
                Toggle("Lớp giao thông trực tiếp", isOn: $settings.showTraffic)
                Toggle("Tự đổi sang đường nhanh hơn", isOn: $settings.autoReroute)
                if settings.autoReroute {
                    Text("Cứ 5 phút kiểm tra lại (khi còn trên 20 phút đường). Chỉ đổi khi nhanh hơn ít nhất 4 phút và 10%, rồi báo bằng giọng nói; có nút quay lại đường cũ trong 20 giây. App chưa kiểm tra giờ cấm của tuyến mới trước khi đổi, hãy để ý cảnh báo sau khi đổi. Xe tải chỉ tự đổi khi dùng Vietmap, vì Apple Maps không có tuyến xe tải.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            Section("Cảnh báo") {
                ForEach(HazardGroup.allCases) { g in
                    Toggle(g.title, isOn: Binding(
                        get: { settings.isEnabled(g) },
                        set: { settings.setEnabled(g, $0) }
                    ))
                }
                Stepper("Quá tốc độ: +\(settings.speedTolerance) km/h",
                        value: $settings.speedTolerance, in: 0...20, step: 1)
            }

            Section("Khung giờ cấm") {
                Toggle("Cảnh báo khung giờ cấm", isOn: $settings.restrictionsEnabled)
                if settings.restrictionsEnabled {
                    Toggle("Hiện cả luật chưa xác minh", isOn: $settings.showUnverified)
                    if settings.showUnverified {
                        Toggle("Đọc to luật chưa xác minh", isOn: $settings.speakUnverified)
                    }
                    NavigationLink("Xem luật đang dùng") { RulesListView() }
                    Text(rulesStatus).font(.caption2).foregroundStyle(.secondary)
                    Button("Cập nhật luật ngay") {
                        Task { await rules.refresh(urlString: settings.rulesURL, force: true) }
                    }
                }
                Text("Nguồn: thẻ cấm theo giờ trên OpenStreetMap và file luật tự cập nhật. Luật chưa xác minh chỉ để tham khảo, hãy luôn theo biển báo thực tế.")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Section("Địa điểm đã lưu") {
                if let h = saved.home {
                    Button(role: .destructive) { saved.setHome(nil) } label: {
                        Label("Xóa Nhà: \(h.name)", systemImage: "house")
                    }
                }
                if let w = saved.work {
                    Button(role: .destructive) { saved.setWork(nil) } label: {
                        Label("Xóa Cơ quan: \(w.name)", systemImage: "building.2")
                    }
                }
                if saved.home == nil && saved.work == nil {
                    Text("Tìm một địa điểm, rồi bấm biểu tượng nhà hoặc cơ quan ở màn lộ trình.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            Section("Âm thanh") {
                Toggle("Giọng nói", isOn: $settings.voiceEnabled)
                if settings.voiceEnabled && !VoiceGuide.hasVietnameseVoice {
                    Label("Đồng hồ chưa có giọng tiếng Việt nên app sẽ không đọc to. Chỉ có chữ và rung.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 12)).foregroundStyle(.orange)
                }
                Toggle("Rung", isOn: $settings.hapticsEnabled)
                Text("Loa đồng hồ và rung cổ tay là kênh chính khi lái xe máy. Hãy tự kiểm tra quy định về thiết bị âm thanh khi lái xe máy trước khi dùng tai nghe.")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Section("Nguồn dữ liệu") {
                Toggle("Dùng Vietmap", isOn: $settings.useVietmap)
                if settings.useVietmap {
                    TextField("Vietmap API key", text: $settings.vietmapKey)
                    Text(settings.vietmapAvailable ? "Đang dùng Vietmap, lỗi sẽ tự chuyển sang Apple Maps."
                                                   : "Chưa có key, đang dùng Apple Maps.")
                        .font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text("Đường: Apple Maps. Camera, biển báo: OpenStreetMap.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Text("Bản đồ và giao thông tải trực tuyến mỗi lần dùng, không lưu bản đồ cũ trên đồng hồ. Cần có mạng khi dẫn đường.")
                    .font(.caption2).foregroundStyle(.secondary)
                if let t = warnings.osmDataTime {
                    Text("Dữ liệu biển báo OSM cập nhật lúc \(Fmt.dateTime(t))")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                if !warnings.dataStatus.isEmpty {
                    Label(warnings.dataStatus, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption2).foregroundStyle(.orange)
                }
            }

            Section("Giới thiệu") {
                NavigationLink("Quyền riêng tư và ghi công") { AboutView() }
            }

            Section("Dành cho nhà phát triển") {
                Toggle("Chạy thử (giả lập xe)", isOn: $settings.simulate)
                Text("Chỉ để xem thử ở nhà hoặc trên Simulator, đừng bật khi đang lái xe thật. Xe ảo chạy dọc tuyến 55 km/h, tự đổi đường tạm tắt và không dùng GPS.")
                    .font(.caption2).foregroundStyle(.orange)
            }
        }
        .navigationTitle("Cài đặt")
    }

    private var rulesStatus: String {
        var parts = ["\(rules.rules.count) luật"]
        if !rules.updated.isEmpty { parts.append("bản ngày \(rules.updated)") }
        if !rules.status.isEmpty { parts.append(rules.status) }
        return parts.joined(separator: " · ")
    }
}

/// Danh sách luật và quy định theo khu vực, ghi rõ nguồn và trạng thái xác minh.
struct RulesListView: View {
    @EnvironmentObject var rules: RuleStore
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        List {
            Section("Theo tuyến đường") {
                ForEach(rules.rules) { r in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.roadNames.first ?? r.id).font(.headline)
                        Text("\(r.city) · \(vehicleText(r))").font(.caption2)
                        if let s = r.schedule { Text(s.summary).font(.caption2.bold()) }
                        if let seg = r.segment { Text("Đoạn: \(seg)").font(.caption2).foregroundStyle(.secondary) }
                        if let n = r.note { Text(n).font(.caption2).foregroundStyle(.secondary) }
                        Text(r.verified ? "Đã xác minh" : "Chưa xác minh, hãy theo biển báo")
                            .font(.caption2).foregroundStyle(r.verified ? .green : .orange)
                        if let t = r.sourceTitle { Text("Nguồn: \(t)").font(.system(size: 10)).foregroundStyle(.secondary) }
                    }
                }
            }
            if !rules.zones.isEmpty {
                Section("Theo khu vực (tham khảo)") {
                    ForEach(rules.zones) { z in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(z.title).font(.headline)
                            Text(z.text).font(.caption2)
                            Text(z.verified ? "Đã xác minh" : "Chưa xác minh")
                                .font(.caption2).foregroundStyle(z.verified ? .green : .orange)
                            if let t = z.sourceTitle { Text("Nguồn: \(t)").font(.system(size: 10)).foregroundStyle(.secondary) }
                        }
                    }
                }
            }
        }
        .navigationTitle("Luật")
    }

    private func vehicleText(_ r: RestrictionRule) -> String {
        var s = r.vehicles.compactMap { VehicleType(rawValue: $0)?.title }.joined(separator: ", ")
        if let m = r.minWeightKg { s += " từ \(Fmt.tons(m))" }
        return s
    }
}
