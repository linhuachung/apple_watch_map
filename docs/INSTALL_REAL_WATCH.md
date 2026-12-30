# Cài thử lên Apple Watch thật, không có Mac, chưa trả phí developer

Cập nhật 28/12/2026. **Chưa kiểm chứng trên máy thật.** Mọi bước dưới đây là kế hoạch; hãy ghi lại chỗ nào hỏng để sửa.

## App iPhone dùng được độc lập

Từ 29/12/2026, app iPhone tự dẫn đường (bản đồ, chỉ rẽ, giọng nói, cảnh báo), không cần đồng hồ. Vì vậy sau khi cài `.ipa` bạn thử được ngay trên iPhone, kể cả khi app đồng hồ chưa cài vào được. Chưa thử trên máy thật.

## Điều Apple xác nhận
- Tài khoản miễn phí được thử app trên thiết bị thật (Apple nói về cách làm qua Xcode; trang đó không nhắc Sideloadly hay AltStore).
- Giới hạn: tối đa 3 thiết bị, 3 app mỗi thiết bị, 10 App ID; hồ sơ ký **hết hạn sau 7 ngày** (phải cài lại).
- Nguồn: developer.apple.com/support/compare-memberships

## Điều chưa biết
1. Sideloadly/AltStore ký được app **iPhone**. Việc chúng ký và cài đúng app **đồng hồ** nằm bên trong app iPhone chưa được kiểm chứng.
2. Có công cụ cộng đồng cho Windows tên WatchBridge được nhắc trong README của một dự án khác; chưa rõ có chạy với app này và watchOS 26.
3. Cách nhúng app đồng hồ độc lập vào app iPhone (`project.ios.yml`) chưa được Xcode thật xác nhận.
4. Bản đồng hồ cần bật **Developer Mode** (Cài đặt > Quyền riêng tư & Bảo mật > Chế độ nhà phát triển) và đồng hồ phải ghép với iPhone.

## Yêu cầu
- iPhone chạy iOS 26 trở lên, đồng hồ chạy watchOS 26 trở lên, đồng hồ đã ghép với iPhone.
- Nên dùng **Apple ID phụ** chỉ để thử, không dùng Apple ID chính: bạn nhập mật khẩu vào công cụ của bên thứ ba.

## Các bước thử
1. Trên GitHub: tab Actions > "Build watchOS app" > chọn lần chạy xanh mới nhất (mỗi lần push đều chạy). Job `ipa` tạo `VietNav-unsigned-run<số>.ipa` trong mục Artifacts (`ipa-unsigned`). Số bản và mã commit xem trong app ở Cài đặt > Quyền riêng tư và ghi công > Phiên bản; ghi lại khi báo kết quả thử.
2. Tải Artifact về: GitHub bọc trong file .zip, giải nén ra file `.ipa` trước khi dùng.
3. Windows: cài iTunes và iCloud bản tải từ trang Apple (không dùng bản Microsoft Store), cài Sideloadly.
4. iPhone: bật Chế độ nhà phát triển (Cài đặt > Quyền riêng tư & Bảo mật), khởi động lại.
5. Cắm iPhone, kéo `.ipa` vào Sideloadly, nhập Apple ID, bấm Start. Dùng mật khẩu Apple ID thường và nhập mã xác minh nếu được hỏi. Các nguồn không thống nhất về mật khẩu riêng cho app, nên làm theo hướng dẫn hiện tại của Sideloadly. **Bạn tự nhập mật khẩu; không gửi cho Claude hay ai khác.**
6. Chưa kiểm chứng: một dự án khác khuyên tắt "Use automatic bundle ID" và đặt bundle id cố định, vì app đồng hồ phải khớp bundle id của app iPhone (`WKCompanionAppBundleIdentifier`). Nếu app đồng hồ không xuất hiện, thử tùy chọn này.
7. iPhone: Cài đặt > Cài đặt chung > VPN & Quản lý thiết bị > tin cậy Apple ID.
8. Trên iPhone mở app Watch > My Watch > tìm VietNav và cài lên đồng hồ (theo hướng dẫn của dự án khác, chưa kiểm chứng với app này). Đồng hồ: bật Chế độ nhà phát triển, khởi động lại nếu được hỏi.
9. Hết 7 ngày: cài lại bằng Sideloadly.

## Rủi ro đã biết (chưa kiểm chứng)
- Hồ sơ ký phát triển của app đồng hồ có thể cần mã UDID của đồng hồ, mà Sideloadly chỉ biết UDID iPhone. Một dự án khác dùng công cụ cộng đồng WatchBridge trên Windows để ghép đồng hồ. Đó là phần mềm bên thứ ba mình chưa kiểm tra an toàn; chỉ cân nhắc nếu bạn tự chấp nhận rủi ro và dùng Apple ID phụ.
- Mỗi lần cài lại dùng thêm App ID (app iPhone và app đồng hồ ít nhất 2); giới hạn 10 App ID dễ chạm nếu cài đi cài lại.

## Nếu bước 3 hoặc 5 không được
Ghi lại thông báo lỗi nguyên văn và gửi lại. Khi đó hướng dự phòng là đăng ký Apple Developer Program (99 USD/năm) và dùng TestFlight. Hướng này cũng cần đổi bundle id (com.example có thể đã bị người khác dùng), thêm icon iOS và upload từ CI; chưa làm.

## Thử xe máy: an toàn
- Lần đầu: ngồi sau xe, hoặc đi bộ/đi chậm ở đường vắng.
- Khi lái chỉ dựa vào rung và giọng đọc từ loa đồng hồ. Không nhìn màn hình khi xe đang chạy.
- Không khuyến nghị tai nghe khi đi xe máy; hãy tự kiểm tra quy định.
- App không né được đường cấm theo giờ; nó chỉ cảnh báo. Giờ cấm đang `chưa xác minh`.
