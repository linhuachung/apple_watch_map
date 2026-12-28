# Ý kiến người dùng giả lập (23/12/2026)

Đây là 5 agent đóng vai người dùng, đọc ảnh thiết kế. **Không phải khảo sát thật**, không có số liệu thống kê. Chỉ dùng để tìm lỗ hổng; cần cho chủ xe thật dùng thử.

Vai: chủ xe máy (GrabBike, TP.HCM), chủ xe tải 5 tấn, tài xế GrabCar, shipper xe máy (Hà Nội), điều phối xe tải 8 tấn (6 xe).

## Điều cả 5 vai cùng nói (ưu tiên cao nhất)
1. **Tuyến tính cho ô tô, không phải xe máy/xe tải.** Họ sợ bị dẫn vào đường cấm hoặc hẻm không đi được. (Đã ghi rõ trong app, nhưng người dùng vẫn coi là rủi ro số 1.)
2. **Không tin được độ mới của dữ liệu.** Ngày cập nhật bản đồ và luật nằm sâu trong Cài đặt; luật giờ cấm mới có 2 mục, nguồn báo 2020, nhiều mục "chưa xác minh".
3. **Tự đổi đường nhanh hơn làm họ lo.** Không cho xem đường mới khác ở đâu; nút "Quay lại đường cũ" chỉ 20 giây; với xe tải có thể đổi vào đường cấm.
4. **Đổi điểm đến giữa chuyến phải dừng xe, kết thúc rồi tìm lại.** Ô nhập khóa khi xe chạy trên 10 km/h; không có thêm điểm dừng.
5. **Không có đường lui khi mất mạng hoặc vào hầm.** Cần mạng liên tục, không có bản đồ ngoại tuyến.

## Đề xuất, xếp theo mức lặp lại giữa các vai
| # | Đề xuất | Vai nêu |
|---|---|---|
| 1 | Màn hình hoặc dải "độ mới dữ liệu" ngay lúc xem lộ trình và đang đi (ngày bản đồ, ngày luật, nguồn) | cả 5 |
| 2 | Tự đổi đường: hiện đổi ở đâu và nhanh hơn bao nhiêu; chế độ "Hỏi trước"; giữ nút quay lại lâu hơn (45 giây hoặc tới ngã rẽ kế); mặc định tắt cho xe tải | 4 |
| 3 | Đổi điểm đến, thêm điểm dừng, nhiều đơn khi đang chạy (giọng nói) | 3 |
| 4 | Nút báo nhanh "đường cấm, đang sửa, camera sai" một chạm | 4 |
| 5 | Chế độ xe máy thật (hẻm, tránh cao tốc, tránh đường cấm xe máy) và xe tải thật (kích thước) | 4 |
| 6 | Xe tải: nhập thêm chiều cao, rộng, dài, số trục; cảnh báo cầu và hầm hạn chế | 2 |
| 7 | Cảnh báo đường đóng, rào chắn tạm, ngập | 1 |
| 8 | Bản đồ ngoại tuyến cho khu vực, vẫn dẫn khi mất 4G hoặc GPS | 3 |
| 9 | Nhãn "chưa xác minh" đổi thành chữ dễ hiểu ("CHƯA CHẮC, tự xem biển"); không im lặng khi tắt luật chưa xác minh | 3 |
| 10 | Luật: số quyết định, ngày hiệu lực và hết hạn, thứ trong tuần, nhật ký thay đổi, báo trước 7 ngày | 2 |
| 11 | Đẩy luật cho cả đội xe (6 đồng hồ) | 1 |
| 12 | Chữ, nút to hơn, khóa nhầm chạm, đồng hồ tay phải | 2 |
| 13 | Nói rõ lệch tuyến lần 3 ("Đang tính lại, cứ đi tiếp") | 1 |
| 14 | Biển cấm rẽ, cấm quay đầu | 1 |

## Việc nào làm được ngay, việc nào cần quyết định
- **Làm được ngay, không cần dữ liệu mới** (đợt sau khi CI xanh): dải độ mới dữ liệu (1); nút quay lại đường cũ giữ lâu hơn và tuỳ chọn "Hỏi trước" (2); nhãn "CHƯA CHẮC" (9); thông báo lệch tuyến (13); ngày hiệu lực và thứ trong tuần trên banner giờ cấm (10, một phần).
- **Cần thiết kế và có thể cần dữ liệu hoặc máy chủ:** đổi điểm đến và nhiều điểm (3); nút báo cộng đồng (4, trùng với tính năng đã hoãn); đồng bộ đội xe (11).
- **Cần công nghệ chưa có trong Apple Maps:** tuyến xe máy, xe tải thật (5, 6), cảnh báo đường đóng (7). Cần nhà cung cấp khác (Vietmap có khóa) hoặc dữ liệu riêng.
- **Cần quyết định của bạn:** có làm bản đồ ngoại tuyến (8) trong MVP không; có nhận khách là đội xe (11) không.

---

# Đợt 2 (28/12/2026): 6 reviewer giả lập thêm

Đây là 6 agent đóng vai, đọc bảng thiết kế và code. **Không phải khảo sát thật.** Không ai chạy được app (chưa dịch trên Xcode, chưa có đồng hồ thật). Báo cáo gốc nằm ở `reviews/` trong phiên làm việc, không nằm trong repo. Các ô "Mình đã đối chiếu code" là chỗ mình tự kiểm tra lại bằng grep; còn lại là nhận định của reviewer, chưa kiểm chứng.

Vai: bác tài 62 tuổi (Đà Nẵng), Mark (người Úc mới sang TP.HCM), thầy Hùng (giáo viên dạy lái, Hà Nội), chị Lan (xe máy đêm mưa, Thủ Đức), chuyên gia trợ năng, kỹ sư watchOS.

## Điều nhiều vai cùng nói
1. **Giọng và rung có thể không đến được người lái.** Giọng có thể im khi hạ cổ tay, có thể thiếu giọng vi-VN; rung bị xe và găng át; rung trái/phải chỉ khác nhịp. (bác tài, chị Lan, trợ năng, dev) Mình đã đối chiếu code: `VoiceGuide` dùng giọng ngôn ngữ máy khi thiếu vi-VN (dòng 69) và đặt `sessionReady = true` ngay trước khi kích hoạt xong (dòng 38).
2. **Chữ cố định và nhỏ** (10 đến 13 pt), không theo Dynamic Type; HANDOFF ghi tối thiểu 12 pt. (bác tài, trợ năng)
3. **Biển báo có thể bị hiểu sai.** Biển tốc độ giống biển thật nhưng lấy từ OSM không ghi nguồn; P.111a (xe gắn máy) chưa vẽ; biển cấm xe tải không có số tấn; một số hình bên trong chưa đối chiếu. (thầy Hùng, Mark)
4. **Tự đổi đường gây hoảng** (đồng ý với đợt 1): đề nghị mặc định "Hỏi trước" cho người lớn tuổi. (bác tài)

## Việc có vẻ nên sửa trước (mình xếp theo an toàn, chưa làm)
| # | Việc | Vai nêu | Ghi chú |
|---|---|---|---|
| 1 | Xe tải không có giới hạn riêng thì KHÔNG hiện số tốc độ (hiện đọc `maxspeed:motorcar`) | thầy Hùng | Mình đối chiếu: `OverpassClient.swift:165-166` chỉ tách xe máy, còn lại dùng `maxspeed:motorcar`. Đúng |
| 2 | Thiếu giọng vi-VN: không đọc bằng giọng khác, chỉ rung và hiện chữ, báo một lần lúc bắt đầu | Mark, dev, chị Lan | Đúng như code |
| 3 | Sửa `sessionReady` (chỉ đặt sau khi kích hoạt thành công, thử lại) | dev | Đúng như code |
| 4 | Biển tốc độ: ghi nguồn "theo dữ liệu bản đồ", mất dữ liệu thì hiện "?" | thầy Hùng | |
| 5 | Ngưỡng quá tốc độ tối đa +5 thay vì +20 | thầy Hùng | Quyết định của bạn |
| 6 | Màn đồng ý trách nhiệm người lái ở lần mở đầu | thầy Hùng | Hiện chỉ nằm trong Giới thiệu |
| 7 | Chữ tối thiểu 12 đến 16 pt, thêm "Chữ lớn" | bác tài, trợ năng | |
| 8 | Nút chọn loại xe thêm trait "đã chọn" và dấu tích, không chỉ đổi màu | trợ năng | |
| 9 | Banner xanh và đỏ: thêm viền hoặc biểu tượng cố định (mù màu) | trợ năng | Độ sáng 0,13 là ước tính của reviewer |
| 10 | "Rung mạnh", thử rung riêng trong Cài đặt, hàng đợi rung | chị Lan, trợ năng | Chưa thử trên đồng hồ thật |
| 11 | Màn lộ trình ghi "App chưa báo ngập, đường vắng" | chị Lan | Câu giống "không cảnh báo không có nghĩa là không cấm" |
| 12 | Giao diện "Luôn tối"; khóa cảm ứng và tắt zoom bằng Crown khi đang đi | chị Lan | |
| 13 | Báo pin yếu một lần ("Pin còn 20 phần trăm"); vào hầm nói "Mất tín hiệu" | bác tài | |

## Cần bạn quyết (không tự làm)
- **Chế độ tiếng Anh** (Mark): thêm câu Anh ngắn cho rẽ và cảnh báo, hay chỉ dành cho người nói tiếng Việt.
- **Tìm địa điểm không dấu, số hẻm** (Mark): chưa kiểm chứng `PlaceSearch` có xử lý không.
- **Vẽ P.111a** (xe gắn máy): cần xem hình trong phụ lục QCVN trước, chưa xác minh ranh giới với P.104.
- **Lọc hướng cho biển dừng và camera** (thầy Hùng): code chưa lọc, có thể báo biển của đường ngang. Việc báo camera có hợp pháp: chưa xác minh.
- **Điểm lưu có tên** ngoài Nhà và Cơ quan (bác tài).
- **SOS thu gọn** (một nút mở SOS của Apple) nên đứng đầu trong Phase 2 theo chị Lan, rồi tới cảnh báo mưa/ngập, cuối cùng báo cáo cộng đồng.

## Rủi ro kỹ thuật (kỹ sư watchOS)
- Không thấy lỗi biên dịch chắc chắn nào; cấu trúc pbxproj nhất quán. Điều này **không** chứng minh build xanh.
- **Chạy nền:** `Info.plist` khai cả `WKBackgroundModes` và `UIBackgroundModes` = location. Reviewer không tìm thấy `location` trong danh sách `WKBackgroundModes` của Apple (cần kiểm tra); đề nghị `LocationService` chỉ đọc `UIBackgroundModes`. Cần thử trên đồng hồ thật.
- **Âm thanh:** `.playback` có ra loa trần của đồng hồ hay không: cần kiểm tra trên máy thật.
- **CI:** scheme có thể không tìm thấy do pbxproj viết tay; đề nghị thêm bước `xcodegen generate` trước khi build, hoặc commit scheme chung.
- Nhẹ: `Task.detached` bắt giá trị không Sendable (chỉ cảnh báo ở Swift 5); vài API MapKit/SwiftUI cần kiểm tra trên watchOS (`mapStyle`, `Annotation`, `containerBackground`). Nếu CI báo lỗi, xem các chỗ này trước.

## Nhận định chung
Không vai nào dám dùng đường dài hoặc cho học viên dùng khi chưa thử giọng và rung trên đồng hồ thật. Điều đó phù hợp thứ tự đã thống nhất: CI xanh, thử trên đồng hồ thật, rồi mới sang Phase 2.

