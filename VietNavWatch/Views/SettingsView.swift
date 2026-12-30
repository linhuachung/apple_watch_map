import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @EnvironmentObject var rules: RuleStore
    @EnvironmentObject var saved: SavedPlaces
    @EnvironmentObject var warnings: WarningEngine
    @EnvironmentObject var nav: NavigationEngine
    @State private var confirmDelete = false
    /// Tăng khi xóa nhật ký hoặc dữ liệu, để số dòng hiện trên màn hình cập nhật (nhật ký không phải ObservableObject).
    @State private var refresh = 0

    var body: some View {
        List {
            Section(tr("Giao diện", "Appearance")) {
                // Nhãn ghi cả hai thứ tiếng để ai lỡ đổi nhầm vẫn tìm lại được.
                Picker("Ngôn ngữ / Language", selection: $settings.lang) {
                    ForEach(Lang.allCases) { Text($0.title).tag($0) }
                }
                Picker(tr("Giao diện", "Appearance"), selection: $settings.themeMode) {
                    ForEach(ThemeMode.allCases) { m in
                        Label(m.title, systemImage: m.symbol).tag(m)
                    }
                }
                if settings.themeMode == .auto {
                    Text(tr("Sáng từ 07:00 đến 17:00, tối còn lại. Bản đồ đổi theo.", "Light from 07:00 to 17:00, dark otherwise. The map follows."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Toggle(tr("Chỉ mũi tên", "Arrow only"), isOn: $settings.arrowOnly)
                Text(tr("Ẩn bản đồ khi dẫn đường, mũi tên và khoảng cách to hơn.", "Hide the map while navigating; bigger arrow and distance."))
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Section(tr("Phương tiện", "Vehicle")) {
                Picker(tr("Loại xe", "Type"), selection: $settings.vehicle) {
                    ForEach(VehicleType.allCases) { v in
                        Label(v.title, systemImage: v.symbol).tag(v)
                    }
                }
                if settings.vehicle == .truck {
                    Stepper(tr("Tải trọng chở: \(Fmt.tons(settings.truckCargoKg))", "Cargo capacity: \(Fmt.tons(settings.truckCargoKg))"),
                            value: $settings.truckCargoKg, in: TruckWeights.cargoRange, step: TruckWeights.step)
                    Text(tr("Tải trọng chuyên chở. Dùng để lọc luật cấm theo tải trọng trong file luật và gửi cho Vietmap.", "Payload capacity. Used to filter weight-based rules in the rules file and sent to Vietmap."))
                        .font(.caption2).foregroundStyle(.secondary)
                    Stepper(tr("Tổng trọng lượng: \(Fmt.tons(settings.truckGrossKg))", "Gross weight: \(Fmt.tons(settings.truckGrossKg))"),
                            value: $settings.truckGrossKg,
                            in: max(settings.truckCargoKg, TruckWeights.grossRange.lowerBound)...TruckWeights.grossRange.upperBound,
                            step: TruckWeights.step)
                    Text(tr("Tổng trọng lượng xe cả hàng, không nhỏ hơn tải trọng chở. Từ \(Fmt.tons(TruckWeights.osmHeavyKg)) trở lên thì áp thẻ cấm xe tải nặng (hgv) của OpenStreetMap. Apple Maps không có chế độ xe tải nên chỉ cảnh báo, không tự né đường cấm.", "Weight of the truck with its load, never below the cargo capacity. From \(Fmt.tons(TruckWeights.osmHeavyKg)) up, OpenStreetMap heavy-truck (hgv) bans apply. Apple Maps has no truck mode, so you get alerts but routes do not avoid banned roads."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            Section(tr("Tuyến đường", "Route")) {
                Toggle(tr("Nhiều điểm dừng", "Multiple stops"), isOn: $settings.multiStop)
                Toggle(tr("Tránh thu phí", "Avoid tolls"), isOn: $settings.avoidTolls)
                Toggle(tr("Tránh cao tốc", "Avoid highways"), isOn: $settings.avoidHighways)
                Toggle(tr("Lớp giao thông trực tiếp", "Live traffic layer"), isOn: $settings.showTraffic)
                Toggle(tr("Tự đổi sang đường nhanh hơn", "Auto switch to faster route"), isOn: $settings.autoReroute)
                if settings.autoReroute {
                    Text(tr("Cứ 5 phút kiểm tra lại (khi còn trên 20 phút đường). Chỉ đổi khi nhanh hơn ít nhất 4 phút và 10%, rồi báo bằng giọng nói; có nút quay lại đường cũ trong 20 giây. App chưa kiểm tra giờ cấm của tuyến mới trước khi đổi, hãy để ý cảnh báo sau khi đổi. Xe tải chỉ tự đổi khi dùng Vietmap, vì Apple Maps không có tuyến xe tải.", "Checks every 5 minutes (when more than 20 minutes remain). Switches only if at least 4 minutes and 10% faster, announces it, and offers the previous route for 20 seconds. Time bans on the new route are not checked before switching, so watch for alerts. Trucks switch only with Vietmap, since Apple Maps has no truck routes."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            Section(tr("Cảnh báo", "Alerts")) {
                ForEach(HazardGroup.allCases) { g in
                    Toggle(g.title, isOn: Binding(
                        get: { settings.isEnabled(g) },
                        set: { settings.setEnabled(g, $0) }
                    ))
                }
                Stepper(tr("Quá tốc độ: +\(settings.speedTolerance) km/h", "Speeding: +\(settings.speedTolerance) km/h"),
                        value: $settings.speedTolerance, in: 0...20, step: 1)
            }

            Section(tr("Khung giờ cấm", "Time bans")) {
                Toggle(tr("Cảnh báo khung giờ cấm", "Time ban alerts"), isOn: $settings.restrictionsEnabled)
                if settings.restrictionsEnabled {
                    Toggle(tr("Hiện cả luật chưa xác minh", "Show unverified rules"), isOn: $settings.showUnverified)
                    if settings.showUnverified {
                        Toggle(tr("Đọc to luật chưa xác minh", "Speak unverified rules"), isOn: $settings.speakUnverified)
                    }
                    NavigationLink(tr("Xem luật đang dùng", "View current rules")) { RulesListView() }
                    Text(rulesStatus).font(.caption2).foregroundStyle(.secondary)
                    Button(tr("Cập nhật luật ngay", "Update rules now")) {
                        Task { await rules.refresh(urlString: settings.rulesURL, force: true) }
                    }
                }
                Text(tr("Nguồn: thẻ cấm theo giờ trên OpenStreetMap và file luật tự cập nhật. Thẻ OpenStreetMap do cộng đồng ghi, chưa đối chiếu với văn bản, vẫn được đọc to. Luật chưa xác minh trong file chỉ để tham khảo. Hãy luôn theo biển báo thực tế.", "Source: OpenStreetMap time-ban tags and an auto-updated rules file. OpenStreetMap tags are community entries, not checked against official texts, and are still spoken. Unverified rules in the file are for reference only. Always follow road signs."))
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Section(tr("Địa điểm đã lưu", "Saved places")) {
                if let h = saved.home {
                    Button(role: .destructive) { saved.setHome(nil) } label: {
                        Label(tr("Xóa Nhà: \(h.name)", "Delete Home: \(h.name)"), systemImage: "house")
                    }
                }
                if let w = saved.work {
                    Button(role: .destructive) { saved.setWork(nil) } label: {
                        Label(tr("Xóa Cơ quan: \(w.name)", "Delete Work: \(w.name)"), systemImage: "building.2")
                    }
                }
                if saved.home == nil && saved.work == nil {
                    Text(tr("Tìm một địa điểm, rồi bấm biểu tượng nhà hoặc cơ quan ở màn lộ trình.", "Search for a place, then tap the save button on the route screen."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }

            Section(tr("Âm thanh", "Sound")) {
                Toggle(tr("Giọng nói", "Voice"), isOn: $settings.voiceEnabled)
                if settings.voiceEnabled && !VoiceGuide.hasVoice {
                    Label(tr("Máy chưa có giọng tiếng Việt nên app sẽ không đọc to. Chỉ có chữ và rung.", "This device has no English voice, so nothing is spoken. Text and haptics still work."),
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 12)).foregroundStyle(.orange)
                }
                Toggle("Rung", isOn: $settings.hapticsEnabled)
                Text(tr("Khi lái xe máy, hãy nghe giọng nói và cảm nhận rung thay vì nhìn màn hình. Tự kiểm tra quy định về thiết bị âm thanh trước khi dùng tai nghe.", "On a motorbike, rely on voice and haptics instead of the screen. Check the rules on audio devices before riding with earphones."))
                    .font(.caption2).foregroundStyle(.secondary)
            }

            Section(tr("Nguồn dữ liệu", "Data source")) {
                Toggle(tr("Dùng Vietmap", "Use Vietmap"), isOn: $settings.useVietmap)
                if settings.useVietmap {
                    TextField("Vietmap API key", text: $settings.vietmapKey)
                    Text(settings.vietmapAvailable ? tr("Đang dùng Vietmap, lỗi sẽ tự chuyển sang Apple Maps.", "Using Vietmap; falls back to Apple Maps on errors.")
                                                   : tr("Chưa có key, đang dùng Apple Maps.", "No key yet, using Apple Maps."))
                        .font(.caption2).foregroundStyle(.secondary)
                } else {
                    Text(tr("Đường: Apple Maps. Camera, biển báo: OpenStreetMap.", "Roads: Apple Maps. Cameras and signs: OpenStreetMap."))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Text(tr("Bản đồ và giao thông tải trực tuyến mỗi lần dùng, không lưu bản đồ cũ trên máy. Cần có mạng khi dẫn đường.", "Map and traffic load online each time; no offline map on the device. Navigation needs a network."))
                    .font(.caption2).foregroundStyle(.secondary)
                if let t = warnings.osmDataTime {
                    Text(tr("Dữ liệu biển báo OSM cập nhật lúc \(Fmt.dateTime(t))", "OSM sign data updated \(Fmt.dateTime(t))"))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                if !warnings.dataStatus.isEmpty {
                    Label(warnings.dataStatus, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption2).foregroundStyle(.orange)
                }
            }

            // ViewBuilder chỉ nhận tối đa 10 phần tử cùng cấp, nên gom các mục cuối vào một Group.
            Group {
                Section(tr("Dữ liệu của bạn", "Your data")) {
                    Button(role: .destructive) { confirmDelete = true } label: {
                        Label(tr("Xóa lịch sử và nơi đã lưu", "Delete history and saved places"), systemImage: "trash")
                    }
                    Text(tr("Xóa điểm đến gần đây, Nhà, Cơ quan, nơi yêu thích, điểm dừng đang chờ, điểm do iPhone gửi sang, nhật ký chẩn đoán và bộ nhớ đệm mạng trên máy này. Không xóa cài đặt.", "Deletes recent destinations, Home, Work, favorites, pending stops, destinations sent from iPhone, the diagnostic log and cached network responses on this device. Settings are kept."))
                        .font(.caption2).foregroundStyle(.secondary)
                }

                Section(tr("Chẩn đoán", "Diagnostics")) {
                    Toggle(tr("Nhật ký chẩn đoán", "Diagnostic log"), isOn: $settings.diagnosticsEnabled)
                    Text(tr("Mặc định tắt. Khi bật, app ghi trên máy các sự kiện như lệch tuyến, mất GPS, giọng bận. Không ghi tọa độ, địa chỉ, tên địa điểm hay chữ bạn tìm. App không tự gửi nhật ký đi đâu: chỉ rời máy khi bạn bấm Xuất.", "Off by default. When on, the app records events on this device such as off route, GPS lost, voice busy. It never records coordinates, addresses, place names or search text, and never sends the log anywhere: it leaves the device only when you tap Export."))
                        .font(.caption2).foregroundStyle(.secondary)
                    if settings.diagnosticsEnabled || DiagnosticLog.shared.count > 0 {
                        Text(tr("\(DiagnosticLog.shared.count) dòng (tối đa \(DiagnosticLog.maxEntries))", "\(DiagnosticLog.shared.count) entries (max \(DiagnosticLog.maxEntries))"))
                            .font(.caption2).foregroundStyle(.secondary)
                            .id(refresh)
                        ShareLink(item: DiagnosticLog.shared.exportText(build: AboutView.buildLabel, lang: settings.lang,
                                                                        vehicle: settings.vehicle)) {
                            Label(tr("Xuất nhật ký", "Export log"), systemImage: "square.and.arrow.up")
                        }
                        Button(role: .destructive) {
                            DiagnosticLog.shared.clear()
                            refresh += 1
                        } label: {
                            Label(tr("Xóa nhật ký", "Clear log"), systemImage: "trash")
                        }
                    }
                }

                Section(tr("Giới thiệu", "About")) {
                    NavigationLink(tr("Quyền riêng tư và ghi công", "Privacy and credits")) { AboutView() }
                }

                Section(tr("Dành cho nhà phát triển", "Developer")) {
                    Toggle(tr("Chạy thử (giả lập xe)", "Test drive (simulated)"), isOn: $settings.simulate)
                    Text(tr("Chỉ để xem thử ở nhà hoặc trên Simulator, đừng bật khi đang lái xe thật. Xe ảo chạy dọc tuyến 55 km/h, tự đổi đường tạm tắt và không dùng GPS.", "For trying at home or in the Simulator only; never while really riding. A virtual vehicle follows the route at 55 km/h; auto switching is off and GPS is not used."))
                        .font(.caption2).foregroundStyle(.orange)
                }
            }
        }
        .navigationTitle(tr("Cài đặt", "Settings"))
        .confirmationDialog(tr("Xóa lịch sử và nơi đã lưu? Không hoàn tác được.", "Delete history and saved places? This cannot be undone."),
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(tr("Xóa", "Delete"), role: .destructive) {
                UserDataReset.deleteHistoryAndSavedPlaces(saved: saved, nav: nav, log: DiagnosticLog.shared)
                refresh += 1
            }
            Button(tr("Hủy", "Cancel"), role: .cancel) {}
        }
    }

    private var rulesStatus: String {
        var parts = [tr("\(rules.rules.count) luật", "\(rules.rules.count) rules")]
        if !rules.updated.isEmpty { parts.append(tr("bản ngày \(rules.updated)", "dated \(rules.updated)")) }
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
            Section(tr("Theo tuyến đường", "By road")) {
                ForEach(rules.rules) { r in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.roadNames.first ?? r.id).font(.headline)
                        Text("\(r.city) · \(vehicleText(r))").font(.caption2)
                        if let s = r.schedule { Text(s.summary).font(.caption2.bold()) }
                        if let seg = r.segment { Text(tr("Đoạn: \(seg)", "Segment: \(seg)")).font(.caption2).foregroundStyle(.secondary) }
                        if let n = r.note { Text(n).font(.caption2).foregroundStyle(.secondary) }
                        Text(r.verified ? tr("Đã xác minh", "Verified") : tr("Chưa xác minh, hãy theo biển báo", "Unverified, follow road signs"))
                            .font(.caption2).foregroundStyle(r.verified ? .green : .orange)
                        if let t = r.sourceTitle { Text(tr("Nguồn: \(t)", "Source: \(t)")).font(.system(size: 10)).foregroundStyle(.secondary) }
                    }
                }
            }
            if !rules.zones.isEmpty {
                Section(tr("Theo khu vực (tham khảo)", "By area (reference)")) {
                    ForEach(rules.zones) { z in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(z.title).font(.headline)
                            Text(z.text).font(.caption2)
                            Text(z.verified ? tr("Đã xác minh", "Verified") : tr("Chưa xác minh", "Unverified"))
                                .font(.caption2).foregroundStyle(z.verified ? .green : .orange)
                            if let t = z.sourceTitle { Text(tr("Nguồn: \(t)", "Source: \(t)")).font(.system(size: 10)).foregroundStyle(.secondary) }
                        }
                    }
                }
            }
        }
        .navigationTitle(tr("Luật", "Rules"))
    }

    private func vehicleText(_ r: RestrictionRule) -> String {
        var s = r.vehicles.compactMap { VehicleType(rawValue: $0)?.title }.joined(separator: ", ")
        if let m = r.minWeightKg { s += tr(" từ \(Fmt.tons(m))", " from \(Fmt.tons(m))") }
        return s
    }
}
