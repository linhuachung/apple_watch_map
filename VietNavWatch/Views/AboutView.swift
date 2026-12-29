import SwiftUI

/// Cảnh báo an toàn, quyền riêng tư và ghi công dữ liệu.
struct AboutView: View {
    var body: some View {
        List {
            Section("An toàn") {
                Label("Đừng nhìn hay chạm đồng hồ khi đang lái. Hãy dùng giọng nói và rung, dừng xe an toàn để nhập điểm đến.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.orange)
                Text("Cảnh báo camera và giờ cấm chỉ để hỗ trợ tuân thủ luật. Dữ liệu có thể thiếu hoặc sai; luôn theo biển báo thực tế và hiệu lệnh của người điều khiển giao thông.")
                    .font(.system(size: 12))
                Text("Luật có nhãn \"Chưa xác minh\" chưa được đối chiếu với văn bản gốc còn hiệu lực. Không có cảnh báo không có nghĩa là đường không cấm.")
                    .font(.system(size: 12))
                Text("Bạn tự chịu rủi ro khi dùng chỉ đường theo thời gian thực. Dữ liệu vị trí có thể không chính xác.")
                    .font(.system(size: 12, weight: .semibold))
                // Câu tiếng Anh giữ nguyên văn theo điều khoản Apple Developer cho app dẫn đường.
                Text("YOUR USE OF THIS REAL TIME ROUTE GUIDANCE APPLICATION IS AT YOUR SOLE RISK. LOCATION DATA MAY NOT BE ACCURATE.")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
            }

            Section("Quyền riêng tư") {
                Text("Vị trí của bạn chỉ dùng trong lúc dẫn đường và không được lưu trên máy chủ nào của VietNav. Để lấy đường và biển báo, tọa độ dọc tuyến được gửi tới: Apple Maps (đường, giao thông), OpenStreetMap Overpass (camera, biển báo, giờ cấm), Nominatim (tìm địa điểm) và Vietmap nếu bạn bật. Cài đặt, địa điểm đã lưu và gần đây chỉ nằm trên đồng hồ.")
                    .font(.system(size: 12))
                Text(AppSettings.privacyURL).font(.system(size: 11)).foregroundStyle(.secondary)
            }

            Section("Ghi công dữ liệu") {
                Text("Dữ liệu bản đồ © những người đóng góp OpenStreetMap, giấy phép ODbL. Đường đi và giao thông: Apple Maps. Vietmap (tùy chọn) thuộc về Vietmap.")
                    .font(.system(size: 12))
            }
        }
        .navigationTitle("Giới thiệu")
    }
}
