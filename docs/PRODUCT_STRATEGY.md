# Chiến lược sản phẩm: nhập điểm đến, iPhone–Watch, và "thiếu là mất" (28/12/2026)

**Đây là kết quả của 20 người dùng giả lập và 10 PO giả lập (agent đóng vai). KHÔNG phải khảo sát thật.** Không có số liệu thống kê. Mọi chỗ ghi "chưa xác minh" là chưa thử trên máy thật hoặc chưa tra được nguồn. Không phải tư vấn pháp lý hoặc tài chính. Báo cáo gốc nằm ngoài repo (thư mục làm việc của phiên).

## 1. Kết luận một câu
Cả 20 người dùng giả lập đều nói thẳng: **với bản hiện tại, app chỉ là "có cũng được"**. Nó chỉ thành "thiếu là mất" ở một chỗ: **báo ĐÚNG giờ cấm theo loại xe, trên tuyến của mình, có nguồn và ngày kiểm, trước khi vào đoạn cấm.** Hiện dữ liệu mới có 2 luật, đều `verified:false`, nên chưa đạt. Đây là điều kiện sống còn, không phải tính năng phụ.

## 2. Nhập điểm đến
Đa số người dùng giả lập chọn D (nút Chia sẻ từ Zalo/Maps) và C (gõ trên iPhone rồi gửi sang) làm cách chính; B (điểm đã lưu) cho tuyến lặp lại; A (giọng/Scribble trên đồng hồ) chỉ dự phòng. Gõ địa chỉ dài trên đồng hồ gần như không ai muốn.

| Cách | Cần gì | Đợt |
|---|---|---|
| B Đã lưu + gần đây + ghim vị trí hiện tại + ghi chú ngắn | Chỉ đồng hồ | 1 |
| A Giọng/Scribble | Đã có; khóa khi xe chạy trên 10 km/h | đã có |
| C Gõ trên iPhone, bấm Gửi | App iPhone + WatchConnectivity | 2 |
| D Chia sẻ từ Zalo/Maps/Messenger | App iPhone có Share Extension (cần ký số) hoặc nút "Dán link" | 3 |
| E iCloud đồng bộ điểm lưu | Có thể cần tài khoản trả phí (chưa xác minh) | 3 |
| F Siri, G Lịch, H Plus Code/QR | Ngách | 4 |

Quy tắc an toàn (PO an toàn): điểm nhận từ iPhone vào mục **"Chờ xác nhận"**, chỉ bắt đầu khi xe dừng và bằng một chạm, không tự dẫn đường. Giữ khóa nhập trên 10 km/h.

## 3. Đồng bộ iPhone–Watch và "mirror"
- **Làm được, không cần máy chủ riêng:** app iPhone bọc app watch; WatchConnectivity gửi điểm chờ (`transferUserInfo`, xếp hàng khi đồng hồ ngủ/ngoài tầm) và điểm lưu/cài đặt (`updateApplicationContext`). Độ trễ thực tế: chưa xác minh.
- **Nhận link từ app khác:** link Google Maps rút gọn `maps.app.goo.gl` cần theo chuyển hướng rồi đọc tọa độ; link Apple Maps và ghim Zalo: chưa xác minh dạng chính xác; địa chỉ chữ thì geocode bằng MapKit. Luôn có màn xác nhận.
- **"Mirror" nghĩa là chiếu màn hình đồng hồ:** không làm được. Hiện tóm tắt tuyến trên iPhone thì làm được nhưng giá trị thấp và khuyến khích nhìn điện thoại khi lái, nên bỏ khỏi MVP.
- **Chặn lớn nhất (Bước 0):** CI hiện `CODE_SIGNING_ALLOWED=NO`, chỉ ra bản mô phỏng. Share Extension, App Group, iCloud cần ký số; tài khoản miễn phí có cho phép không và bản ký miễn phí hết hạn sau khoảng 7 ngày: chưa xác minh. Phương án ít phụ thuộc ký: nút "Dán link" trong app iPhone, hoặc Phím tắt nhận từ Share Sheet (chưa xác minh). **Nếu chưa cài được lên đồng hồ thật thì toàn bộ phần iPhone và người dùng thật đều chưa thể thử.**

## 4. "Nơi cần đến" (đánh dấu địa điểm; mình hiểu "markdown" là đánh dấu/lưu nơi hay đến)
Nhà, Cơ quan; Yêu thích (tối đa 8); Gần đây (5); Gợi ý theo giờ (1 mục, chỉ khi lịch sử lặp lại, có công tắc, xóa được, không máy chủ); Ghim vị trí hiện tại (rất cần cho vùng không có tên đường, hẻm, điểm giao); ghi chú 20 ký tự. Lưu **tọa độ**, không chỉ chuỗi địa chỉ (sáp nhập hành chính). Mở app, chạm đích, chạm Bắt đầu: 2 chạm. Tìm không dấu: chuẩn hóa NFD, đ thành d, bảng viết tắt (chưa xác minh MapKit hiểu không dấu).

## 5. Điều kiện để người dùng đổi ý (lặp lại giữa các vai)
1. **Giờ cấm đúng, có nguồn, có ngày kiểm** (taxi, xe khách, container, xe tải nhỏ, mẹ đưa đón, người khiếm thính).
2. **Dẫn được khi mất sóng/offline** (phượt, cán bộ vùng sâu, nhà báo, gia đình): chưa xác minh khả thi.
3. **Chia sẻ từ Zalo/Maps sang đồng hồ dưới vài giây** (gần như mọi vai).
4. **Ghim vị trí kèm ghi chú, lưu lâu dài** (shipper, cán bộ vùng sâu, xe tải).
5. **Nhập nhiều điểm/chuỗi điểm trong ngày** (shipper 40-60 điểm, nhân viên kinh doanh từ Lịch): chưa có.
6. Ngoài phạm vi hiện tại, ghi lại để quyết: chế độ xe đạp/đi bộ (người đạp xe, cô đi bộ phố cổ), trạm sạc xe điện, bản đồ offline.

Pin đồng hồ cả ca 8-10 tiếng: chưa xác minh, vai shipper nghi là không đủ.

## 6. Thị trường (tra web 28/12/2026, theo kết quả tìm kiếm; nhiều trang tiếng Việt không đọc được)
- Vietmap Live: trang App Store VN liệt kê iPhone/iPod/Vision, không thấy Apple Watch. Có cảnh báo tốc độ, camera, cấm đỗ/cấm rẽ theo giờ; gói Pro 12 tháng được một nơi bán ghi 400.000đ. **Giờ cấm xe tải/xe máy và chế độ xe tải: không tìm thấy.**
- Apple Maps (watchOS 26): có chỉ đường lái xe từng bước; xe máy, giới hạn tốc độ, camera: không tìm thấy.
- Google Maps trên Watch: nguồn mâu thuẫn, chưa xác minh. Waze: bài cũ nói không có. Grab Driver/be: không nhắc Apple Watch.
- App dẫn đường lái xe độc lập trên Watch tại VN: không tìm thấy. (Chỉ thấy WristRoute cho đi bộ/đạp xe.)
- **Dễ bị sao chép:** dẫn đường chung và camera. **Khó sao chép:** dữ liệu giờ cấm theo loại xe có người rà, và độ tin cậy.

Nguồn: apps.apple.com/vn/app/id1574847851 (Vietmap Live), cellphones.com.vn/vietmap-live-pro-12-thang.html, support.apple.com/en-mo/guide/watch/apd0111bf788/26/watchos/26, support.google.com/maps/answer/9773173, apps.apple.com/vn/app/wristroute/id1419513295.

## 7. Dữ liệu và niềm tin (PO dữ liệu)
- `restrictions.json` ở repo công khai; mỗi luật là một Pull Request có: số văn bản, URL gốc, ngày ban hành, `effectiveFrom`, `expires`, đoạn đường (thành phố, hai đầu), ngày "kiểm lại lần cuối". Cần 2 người duyệt độc lập, một người đối chiếu văn bản gốc. Hiện chỉ có bạn duyệt; nói thẳng quy mô nhỏ.
- Dải một dòng ở màn lộ trình và khi đi: "Luật cập nhật dd/mm, bản đồ OSM dd/mm". Luật quá hạn kiểm tự về "CHƯA CHẮC, tự xem biển".
- Không làm: hứa "chính xác/đầy đủ"; im lặng khi luật chưa chắc; điền luật từ trí nhớ; tự báo "đường không cấm"; áp luật khi không biết thành phố; nhận đóng góp ẩn danh vào bản chính.
- OSM tại VN chính xác đến đâu: chưa đo, chỉ có thể tự lấy mẫu thực địa.

## 8. Mô hình bền vững (PO, mọi giá "chưa xác minh")
- Khoản chi chắc chắn duy nhất: Apple Developer (HANDOFF ghi 99 USD/năm, chưa xác minh lại). Chi phí biến đổi: Vietmap (nếu bật), máy chủ (chỉ khi làm đợt 2/3). Chặn "càng thành công càng lỗ": Vietmap chỉ cho người trả tiền hoặc có hạn mức.
- Thứ tự gợi ý: miễn phí khi thử nghiệm; nếu có tín hiệu thật từ tài xế chuyên nghiệp thì Pro (độ phủ tuyến đã xác minh, Vietmap, đồng bộ); ủng hộ chỉ là phụ; B2B đội xe để sau (không làm ở giai đoạn này).
- Phải miễn phí mãi: cảnh báo an toàn cơ bản, giờ cấm cho luật đã xác minh, SOS, khóa thao tác khi chạy, quyền riêng tư, sửa luật sai.
- Vài vai nói nếu miễn phí thì có thể ủng hộ một lần; không vai nào đồng ý thuê bao trước khi dùng thử.

## 9. Phát triển người dùng thật
- Người ngoài chỉ cài được khi có tài khoản trả phí + TestFlight (bản dựng hết hạn khoảng 90 ngày; giới hạn số tester: chưa xác minh). Cài ngoài bằng Apple ID miễn phí cho app watch: chưa xác minh, không hợp cho 100 người.
- 100 người đầu: tài xế xe tải/xe tải nhẹ/chạy dịch vụ có Apple Watch Series 11 trở lên (nhóm Facebook/Zalo theo dòng xe, hội tài xế; nhờ quản trị viên cho đăng, không spam; không hứa "chính xác" khi luật còn chưa xác minh).
- Vòng lan truyền thật nhất: chia sẻ cảnh báo giờ cấm của một tuyến.
- 3 chỉ số: tỷ lệ người cài hoàn thành một chuyến thật trong 7 ngày; số chuyến mỗi người ở tuần 2; số báo "cảnh báo sai" trên tổng cảnh báo. Không đặt mục tiêu số khi chưa có cơ sở.

## 10. Thí nghiệm rẻ nhất, 2 tuần, KHÔNG cần code (PO hoài nghi)
Tìm 8-10 tài xế/điều phối xe tải qua nhóm Zalo. Hỏi lần gần nhất bị phạt hoặc bị chặn vì giờ cấm. Mỗi sáng gửi tay giờ cấm **đã xác minh** cho tuyến của họ. Cuối tuần 2 ngừng gửi, hỏi họ có tiếc không, có trả tiền không. Tín hiệu tốt: họ tự hỏi lại, nhờ thêm tuyến, giới thiệu người khác. Tiêu chí dừng/xoay: sau 2 tuần không ai kể được một lần bị phạt/chặn thì bỏ hướng xe tải; sau 6-8 tuần có bản thử trên đồng hồ thật mà người thử dùng một lần rồi không mở lại, hoặc không giữ được luật đúng, thì xoay thành công cụ tra giờ cấm trên điện thoại.

## 11. Thứ tự đề xuất (cần bạn duyệt, chưa làm)
0. CI xanh và có đường cài lên đồng hồ thật (chặn mọi thứ).
1. Sửa các lỗi an toàn từ đợt đánh giá trước (xe tải không có giới hạn riêng thì không hiện số; thiếu giọng vi-VN thì chỉ rung; `sessionReady`).
2. **Dữ liệu giờ cấm: 5-10 tuyến đã xác minh có nguồn**, dải độ mới, nhãn "CHƯA CHẮC".
3. Trên đồng hồ: điểm lưu, Yêu thích, Gần đây, Ghim vị trí hiện tại, ghi chú, chuẩn hóa không dấu.
4. App iPhone tối giản: tìm, Gửi, "Chờ xác nhận"; rồi "Dán link" và đọc link Apple/Google; rồi đồng bộ điểm lưu.
5. Share Extension hoặc Phím tắt.
6. Lịch sử, Siri, Lịch, gợi ý theo giờ, SOS thu gọn.
Hoãn: tìm bạn bè, báo cáo cộng đồng, cảnh báo mưa/ngập, B2B, complication.
