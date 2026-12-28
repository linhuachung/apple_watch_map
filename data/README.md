# File luật khung giờ cấm

`restrictions.json` được app tải về mỗi lần mở và mỗi lần bắt đầu dẫn đường (mặc định từ nhánh `main` của repo này).
Sửa file rồi push thì app trên đồng hồ tự nhận bản mới. Bản trong app (`VietNavWatch/Resources/restrictions.json`) chỉ là bản dự phòng khi chưa tải được.

## Quy tắc nhập liệu
- Chỉ nhập khi có văn bản hoặc bài báo dẫn nguồn rõ ràng. Điền `sourceTitle` và `sourceURL`.
- `verified`: để `false` cho tới khi bạn đã đối chiếu với văn bản gốc còn hiệu lực. Luật `false` hiện màu xám, ghi "chưa xác minh", mặc định không đọc to.
- `roadNames`: tên đường hoặc số hiệu, không phân biệt dấu và hoa thường ("Nguyễn Văn Linh", "QL50"). App khớp theo tên nên có thể báo cả đoạn ngoài phạm vi; hãy ghi đoạn áp dụng vào `segment`.
- `vehicles`: `motorcycle`, `car`, `truck`. `minWeightKg` chỉ dùng cho `truck` ("trên 2,5 tấn" = 2501).
- `windows[].days`: 1 = thứ Hai ... 7 = Chủ nhật. Giờ theo múi giờ Việt Nam. `to` nhỏ hơn `from` nghĩa là qua nửa đêm.
- `effectiveFrom`, `expires`: `yyyy-MM-dd`, để trống nếu không rõ.
- `zones`: quy định theo khu vực, chỉ hiện để tham khảo trong Cài đặt, chưa dùng để cảnh báo.
- Không điền từ trí nhớ. Khi nguồn mâu thuẫn, ghi rõ mâu thuẫn trong `text` hoặc `note`.
