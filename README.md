# VietNav cho Apple Watch

App dẫn đường chạy độc lập trên Apple Watch (watchOS 26, Series 11 trở lên), có bản đồ live, chỉ đường từng bước bằng giọng tiếng Việt và rung, biển báo và cảnh báo trên đường (camera tốc độ, camera đèn đỏ, biển dừng, nhường đường, đường sắt, gờ giảm tốc, vạch qua đường), hiển thị giới hạn tốc độ và báo khi chạy quá tốc độ. Có chế độ xe máy, ô tô và xe tải, giao diện sáng và tối, cảnh báo khung giờ cấm, tự đổi sang đường nhanh hơn, địa điểm đã lưu (Nhà, Cơ quan, yêu thích).

## Nguồn dữ liệu (mặc định miễn phí, không cần key)
| Việc | Nguồn |
|---|---|
| Tìm địa điểm | Apple Maps, rơi về Nominatim (OpenStreetMap) |
| Tìm đường, chỉ dẫn rẽ | Apple Maps (MapKit) |
| Camera, biển báo, giới hạn tốc độ | OpenStreetMap qua Overpass API |
| Khung giờ cấm | Thẻ `*:conditional` của OpenStreetMap và file luật `data/restrictions.json` (app tự tải bản mới) |
| Giao thông trực tiếp | Lớp giao thông của Apple Maps, tuyến tính lại theo giao thông hiện tại |
| Tùy chọn | Vietmap Route v4 (có key trial 60.000 giao dịch, 500 request/ngày), lỗi tự rơi về Apple Maps |

## Project đã có sẵn `VietNavWatch.xcodeproj`
Mở thẳng bằng Xcode 26 trên Mac, không cần chạy XcodeGen (`project.yml` giữ lại để bạn tái tạo project nếu muốn).

### Nếu có Mac
1. Mở `VietNavWatch.xcodeproj`, chọn target VietNavWatch > Signing & Capabilities, chọn Team của bạn và đổi Bundle Identifier (đang là `com.example.VietNav`).
2. Chọn Apple Watch (hoặc Simulator watchOS 26) và Run. Cho phép Vị trí và Sức khỏe (workout) khi được hỏi.

### Nếu không có Mac
Windows không build được app Apple Watch. Có thể kiểm tra build trên máy Mac ảo của GitHub (miễn phí cho kho public):
1. Tạo kho trên github.com, giải nén file zip rồi đưa toàn bộ nội dung lên (kể cả thư mục `.github`). Dùng `git push`, hoặc nút Add file > Upload files trên web.
2. Vào tab Actions, mở workflow "Build watchOS app". Xanh nghĩa là code biên dịch được; đỏ thì mở bước "Tóm tắt lỗi biên dịch" hoặc tải artifact `build-log`, gửi lại để sửa.
3. Để cài lên đồng hồ vẫn cần ký app: cần tài khoản Apple Developer trả phí và một đường phát hành không qua Mac (ví dụ TestFlight tự động từ GitHub Actions). Phần này chưa có trong project.

## Thử không cần ra đường
Cài đặt > Thử nghiệm > bật "Chạy thử". Xe ảo chạy dọc tuyến 55 km/h để xem chỉ dẫn, cảnh báo và báo quá tốc độ. Trên Simulator, chưa có GPS thì lấy trung tâm TP.HCM làm điểm xuất phát.

## Tính năng của Đợt 1
- **Giao diện sáng, tối, tự động.** Tự động: sáng từ 06:00 đến 18:00, tối còn lại. Bản đồ đổi theo. Biển báo giữ nguyên màu quy định.
- **Bản đồ luôn mới.** Bản đồ, lớp giao thông và tuyến đường đều tải trực tuyến mỗi lần dùng, không lưu bản đồ cũ trên đồng hồ (cần có mạng). Dữ liệu OSM lấy bằng truy vấn không dùng cache; thời điểm dữ liệu OSM và thời điểm tính tuyến hiển thị trong app. Tuyến được tính lại khi lệch đường, và kiểm tra lại mỗi 2 phút (xem bên dưới).
- **Tự đổi sang đường nhanh hơn.** Cứ 2 phút app hỏi lại các tuyến từ vị trí hiện tại, so với tuyến đang đi theo cùng điều kiện giao thông. Chỉ đổi khi tiết kiệm ít nhất 4 phút và 10% thời gian còn lại, cách lần đổi trước ít nhất 5 phút, rồi báo bằng giọng nói. Tắt được trong Cài đặt.
- **Khung giờ cấm**: cấm xe theo loại xe (xe máy, ô tô, xe tải kèm tải trọng), đường một chiều theo giờ, cấm đỗ theo giờ. Việc có đang cấm hay không được tính theo **lúc xe tới đoạn đó**, không phải lúc bấm đi, theo giờ Việt Nam. Hai nguồn: thẻ OSM, và file luật `data/restrictions.json`.
- **Xe tải**: chọn tải trọng; Vietmap nhận tải trọng để né đường cấm; luật có ngưỡng tải trọng được lọc theo đó.
- **Nhà, Cơ quan, yêu thích**: đặt từ màn lộ trình. **Tránh thu phí, tránh cao tốc**: bật ở màn lộ trình hoặc Cài đặt.

### Về khung giờ cấm: đọc kỹ
- App **chỉ cảnh báo**, không tự né đường cấm (Apple Maps không có dữ liệu cấm theo giờ). Luôn theo biển báo thực tế.
- Luật trong `data/restrictions.json` mới nhập mẫu từ bài báo có dẫn nguồn, **chưa xác minh với văn bản gốc**. Luật chưa xác minh hiện màu xám, ghi "chưa xác minh" và mặc định không đọc to. Bạn rà từng dòng rồi đổi `verified` thành `true`.
- Luật khớp theo tên đường nên có thể báo cả ngoài đoạn áp dụng; đoạn áp dụng được ghi trong `segment`.
- Quy định theo khu vực (Hà Nội, TP.HCM) chỉ hiện để tham khảo trong Cài đặt > Khung giờ cấm > Xem luật đang dùng, chưa tự cảnh báo vì chưa có ranh giới khu vực.
- Sửa `data/restrictions.json` trên GitHub rồi push, app tự tải bản mới khi mở hoặc khi bắt đầu dẫn đường (địa chỉ đổi được trong code: `AppSettings.defaultRulesURL`). Xem `data/README.md`.
- Thẻ OSM chỉ hỗ trợ dạng ngày trong tuần và khung giờ ("Mo-Fr 06:00-09:00"). Thẻ có ngày lễ, mặt trời mọc lặn, thời tiết hoặc tải trọng trong điều kiện bị bỏ qua, không đoán.

## Cấu trúc
- `Core/` hình học, model, cài đặt, giao diện sáng/tối, đọc khung giờ, kho luật
- `Resources/restrictions.json` bản luật dự phòng gói trong app
- `Providers/` tìm đường (MapKit, Vietmap), tìm địa điểm, Overpass và xử lý cảnh báo
- `Engine/` so sánh tuyến để tự đổi đường; GPS và phiên workout giữ nền, dẫn đường (bám tuyến, lệch tuyến, tính lại đường), cảnh báo, giọng nói và rung
- `Views/` tìm kiếm, xem lộ trình, màn hình dẫn đường, biển báo vẽ bằng SwiftUI, cài đặt

## Hạn chế cần biết
- **Chưa build được trong môi trường tạo ra nó** (không có Xcode). Mã đã qua kiểm tra cú pháp, nhưng lần build đầu có thể có vài lỗi biên dịch nhỏ do khác phiên bản SDK, ví dụ API MapKit bị đánh dấu deprecated.
- **Dữ liệu cảnh báo phụ thuộc OpenStreetMap.** Ở Việt Nam, camera phạt nguội và giới hạn tốc độ trên OSM còn thưa và không đầy đủ như dữ liệu riêng của Vietmap Live. App chỉ hiện biển giới hạn khi có dữ liệu, không tự đoán.
- Một số API MapKit mới dùng trong Đợt 1 chưa được thử biên dịch: `tollPreference`, `highwayPreference`, `MapStyle.standard(showsTraffic:)`. Nếu CI báo lỗi ở đó, gửi log để sửa.
- Apple Maps không có profile xe máy, nên chế độ xe máy dùng tuyến ô tô (Vietmap có profile xe máy thật).
- Cảnh báo được tải theo đoạn 10 km qua Overpass, cần Wi-Fi hoặc LTE trên đồng hồ. Mất mạng thì vẫn dẫn đường được nhưng không có cảnh báo của đoạn chưa tải.
- Giọng nói đọc qua loa đồng hồ hoặc tai nghe Bluetooth tùy trạng thái; rung luôn hoạt động. Cần kiểm tra thực tế trên đồng hồ.
- Mã không chặn theo đời máy: watchOS 26 cũng chạy trên vài đời cũ hơn Series 11.
- Đây là công cụ hỗ trợ, không thay thế quan sát đường và biển báo thật. Đừng nhìn đồng hồ khi đang lái.
