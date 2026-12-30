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
                Text(tr("Vị trí của bạn chỉ dùng trong lúc dẫn đường và không được lưu trên máy chủ nào của VietNav. Để lấy đường và biển báo, tọa độ dọc tuyến được gửi tới: Apple Maps (đường, giao thông), OpenStreetMap Overpass (camera, biển báo, giờ cấm), Nominatim (tìm địa điểm) và Vietmap nếu bạn bật. Cài đặt, địa điểm đã lưu và gần đây chỉ nằm trên máy của bạn. Link rút gọn bạn dán trên iPhone được mở tại Google.", "Your location is used only for navigation and is not stored on any VietNav server. To get routes and signs, coordinates along the route are sent to: Apple Maps (roads, traffic), OpenStreetMap Overpass (cameras, signs, time bans), Nominatim (place search) and Vietmap if you turn it on. Settings, saved and recent places stay on your device. Short links you paste on iPhone are opened at Google."))
                    .font(.system(size: 12))
                Text(AppSettings.privacyURL).font(.system(size: 11)).foregroundStyle(.secondary)
            }

            Section(tr("Ghi công dữ liệu", "Data credits")) {
                Text(tr("Dữ liệu bản đồ © những người đóng góp OpenStreetMap, giấy phép ODbL. Đường đi và giao thông: Apple Maps. Vietmap (tùy chọn) thuộc về Vietmap.", "Map data © OpenStreetMap contributors, ODbL licence. Routes and traffic: Apple Maps. Vietmap (optional) belongs to Vietmap."))
                    .font(.system(size: 12))
            }

            Section(tr("Phiên bản", "Version")) {
                Text(buildLabel).font(.system(size: 12))
            }
        }
        .navigationTitle(tr("Giới thiệu", "About"))
    }

    /// "1.0 (12) · abc1234": số lần chạy CI và commit, để kết quả thử gắn đúng bản dựng.
    private var buildLabel: String {
        func value(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }
        let sha = value("VNBuildSHA")
        let base = "\(value("CFBundleShortVersionString")) (\(value("CFBundleVersion")))"
        return sha.isEmpty ? base : "\(base) · \(sha)"
    }
}
