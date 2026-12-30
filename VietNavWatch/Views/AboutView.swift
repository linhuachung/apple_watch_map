import SwiftUI

/// Cảnh báo an toàn, quyền riêng tư và ghi công dữ liệu.
struct AboutView: View {
    var body: some View {
        List {
            Section(tr("An toàn", "Safety")) {
                Label(tr("Đừng nhìn hay chạm màn hình khi đang lái. Hãy dùng giọng nói và rung, dừng xe an toàn để nhập điểm đến.", "Do not look at or touch the screen while riding. Rely on voice and haptics, and stop safely to enter a destination."),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.orange)
                Text(tr("Cảnh báo camera và giờ cấm chỉ để hỗ trợ tuân thủ luật. Dữ liệu có thể thiếu hoặc sai; luôn theo biển báo thực tế và hiệu lệnh của người điều khiển giao thông.", "Camera and time-ban alerts only help you follow the law. Data may be missing or wrong; always obey road signs and traffic officers."))
                    .font(.system(size: 12))
                Text(tr("Luật có nhãn \"Chưa xác minh\" hoặc \"Từ OSM, chưa đối chiếu\" chưa được đối chiếu với văn bản gốc còn hiệu lực. Không có cảnh báo không có nghĩa là đường không cấm.", "Rules marked \"Unverified\" or \"From OSM, not checked\" have not been checked against the official text in force. No alert does not mean no ban."))
                    .font(.system(size: 12))
                Text(tr("Bạn tự chịu rủi ro khi dùng chỉ đường theo thời gian thực. Dữ liệu vị trí có thể không chính xác.", "You use real-time route guidance at your own risk. Location data may be inaccurate."))
                    .font(.system(size: 12, weight: .semibold))
                // Câu tiếng Anh giữ nguyên văn theo điều khoản Apple Developer cho app dẫn đường.
                Text("YOUR USE OF THIS REAL TIME ROUTE GUIDANCE APPLICATION IS AT YOUR SOLE RISK. LOCATION DATA MAY NOT BE ACCURATE.")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }

            Section(tr("Quyền riêng tư", "Privacy")) {
                Text(tr("VietNav không có máy chủ riêng và không có tài khoản. Để lấy đường và biển báo, app gửi dữ liệu tới bên thứ ba: Apple Maps (điểm đi, điểm đến, chữ bạn tìm, vùng bản đồ), OpenStreetMap Overpass (các điểm dọc cả tuyến khi dẫn đường), Nominatim (chữ bạn tìm, chỉ khi Apple Maps không có kết quả) và Vietmap nếu bạn bật (điểm đi, điểm đến). Link Google Maps rút gọn bạn dán trên iPhone được mở tại Google. Cài đặt, nơi đã lưu và gần đây chỉ nằm trên máy của bạn; xóa bằng \"Xóa lịch sử và nơi đã lưu\" trong Cài đặt. Nhật ký chẩn đoán mặc định tắt và không ghi tọa độ, địa chỉ hay chữ bạn tìm.", "VietNav has no server of its own and no accounts. To get routes and signs, the app sends data to third parties: Apple Maps (start, destination, what you search, map area), OpenStreetMap Overpass (points along the whole route while navigating), Nominatim (what you search, only when Apple Maps has no result) and Vietmap if you turn it on (start, destination). Short Google Maps links you paste on iPhone are opened at Google. Settings, saved and recent places stay on your device; delete them with \"Delete history and saved places\" in Settings. The diagnostic log is off by default and never records coordinates, addresses or search text."))
                    .font(.system(size: 12))
                Text(AppSettings.privacyURL).font(.system(size: 11)).foregroundStyle(.secondary)
            }

            Section(tr("Ghi công dữ liệu", "Data credits")) {
                Text(tr("Dữ liệu bản đồ © những người đóng góp OpenStreetMap, giấy phép ODbL. Đường đi và giao thông: Apple Maps. Vietmap (tùy chọn) thuộc về Vietmap.", "Map data © OpenStreetMap contributors, ODbL licence. Routes and traffic: Apple Maps. Vietmap (optional) belongs to Vietmap."))
                    .font(.system(size: 12))
            }

            Section(tr("Phiên bản", "Version")) {
                Text(Self.buildLabel).font(.system(size: 12))
            }
        }
        .navigationTitle(tr("Giới thiệu", "About"))
    }

    /// "1.0 (12) · abc1234": số lần chạy CI và commit, để kết quả thử gắn đúng bản dựng.
    static var buildLabel: String {
        func value(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
        let sha = value("VNBuildSHA")
        let base = "\(value("CFBundleShortVersionString")) (\(value("CFBundleVersion")))"
        return sha.isEmpty ? base : "\(base) · \(sha)"
    }
}
