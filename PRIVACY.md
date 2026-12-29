# Chính sách quyền riêng tư của VietNav Watch (bản nháp)

> Bản nháp để chủ dự án rà soát trước khi công khai. Đây không phải tư vấn pháp lý; cần đối chiếu Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 và Nghị định 356/2025/NĐ-CP.

## Dữ liệu app dùng
- **Vị trí chính xác:** chỉ khi bạn đang dẫn đường hoặc tìm địa điểm. VietNav không có máy chủ riêng và không lưu vị trí của bạn.
- **Địa điểm đã lưu, địa điểm gần đây, cài đặt:** lưu trên chính đồng hồ hoặc iPhone đang dùng (UserDefaults), không gửi đi đâu. Hai máy không đồng bộ với nhau.
- **Điểm đến gửi từ iPhone sang đồng hồ:** đi qua kết nối giữa hai máy của Apple (WatchConnectivity).
- **Nội dung bạn dán trên iPhone:** chỉ đọc khi bạn bấm Dán hoặc nhập vào ô link; link rút gọn được mở tại Google để lấy địa chỉ đầy đủ.
- **Khóa Vietmap (nếu bạn nhập):** lưu trên máy bạn nhập, chỉ gửi tới Vietmap khi bạn bật dùng Vietmap.

## Bên thứ ba nhận tọa độ
| Bên nhận | Gửi gì | Để làm gì |
|---|---|---|
| Apple Maps (MapKit) | điểm đi, điểm đến | tính đường, giao thông |
| OpenStreetMap Overpass (overpass-api.de, overpass.kumi.systems) | các điểm dọc tuyến (khoảng 150 m một điểm) | camera, biển báo, giới hạn tốc độ, giờ cấm |
| Nominatim (OpenStreetMap) | cụm từ tìm kiếm, vị trí gần bạn | tìm địa điểm |
| Vietmap (tùy chọn) | điểm đi, điểm đến, loại xe | tính đường |
| GitHub (raw.githubusercontent.com) | không gửi dữ liệu cá nhân; chỉ tải file luật | cập nhật khung giờ cấm |

Các bên này có chính sách riêng. GitHub và các máy chủ trên thấy địa chỉ IP của kết nối.

## Quyền của bạn
Xóa địa điểm đã lưu trong Cài đặt, tắt app hoặc gỡ app để xóa toàn bộ dữ liệu trên máy đó. Có thể thu hồi quyền vị trí bất cứ lúc nào trong cài đặt của đồng hồ hoặc iPhone.

## Liên hệ
Điền địa chỉ email hỗ trợ của chủ dự án tại đây trước khi công khai.
