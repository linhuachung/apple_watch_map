# Chính sách quyền riêng tư của VietNav (bản nháp)

> Bản nháp để chủ dự án rà soát trước khi công khai. Đây không phải tư vấn pháp lý; cần đối chiếu Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 và Nghị định 356/2025/NĐ-CP. Cập nhật lần cuối: 30/12/2026, theo mã nguồn ở thời điểm đó.
>
> Chính sách này áp dụng cho cả hai app: **VietNav trên Apple Watch** và **VietNav trên iPhone**. Hai app dùng chung phần lớn mã nguồn nên gửi và lưu dữ liệu giống nhau; chỗ nào khác nhau được ghi rõ.

## Tóm tắt
- VietNav **không có máy chủ riêng**, không có tài khoản, không có quảng cáo, không có công cụ phân tích hay theo dõi. Nhà phát triển không nhận được vị trí hay lịch sử của bạn.
- Để dẫn đường, app **gửi tọa độ và chữ bạn tìm** tới một số dịch vụ bên thứ ba (bảng bên dưới). Đây là phần quan trọng nhất của chính sách này.
- Cài đặt, nơi đã lưu và lịch sử nằm trên máy bạn. Có nút **"Xóa lịch sử và nơi đã lưu"** trong Cài đặt của cả hai app.

## Dữ liệu lưu trên máy bạn
| Dữ liệu | Nơi lưu | Ghi chú |
|---|---|---|
| Cài đặt (loại xe, tải trọng, công tắc, khóa Vietmap nếu bạn nhập) | UserDefaults trên máy | Khóa Vietmap lưu dạng chữ thường, không mã hóa riêng |
| Nhà, Cơ quan, nơi yêu thích (tên, địa chỉ, tọa độ) | UserDefaults trên máy | Tối đa 20 nơi yêu thích |
| Điểm đến gần đây (tên, địa chỉ, tọa độ) | UserDefaults trên máy | Tối đa 6 điểm |
| Các điểm dừng đang chờ khi đi nhiều điểm | Bộ nhớ, mất khi tắt app | |
| Bản file luật đã tải | Thư mục Application Support của app | Không chứa dữ liệu cá nhân |
| Nhật ký chẩn đoán | Thư mục Application Support của app, đánh dấu **không đưa vào bản sao lưu** | **Mặc định tắt.** Xem mục riêng bên dưới |

Đồng hồ và iPhone **không đồng bộ** cài đặt hay nơi đã lưu với nhau. Điểm đến bạn gửi từ iPhone sang đồng hồ đi qua kết nối giữa hai máy của Apple (WatchConnectivity), không qua máy chủ của VietNav.

## Ai nhận tọa độ và chữ bạn tìm
Chỉ những bên sau được app liên lạc. Mọi bên này thấy **địa chỉ IP** của bạn.

| Bên nhận | Máy chủ | Dữ liệu gửi | Khi nào | Để làm gì |
|---|---|---|---|---|
| Apple Maps (MapKit) | Dịch vụ của Apple | Điểm đi và điểm đến (tọa độ); chữ bạn tìm kèm vùng quanh vị trí hiện tại; vùng bản đồ đang xem (để tải bản đồ và giao thông) | Mỗi lần tìm đường, tìm địa điểm, hiện bản đồ | Tính đường, giao thông, tìm địa điểm |
| OpenStreetMap Overpass | `overpass-api.de`; nếu lỗi thì `overpass.kumi.systems` | **Các điểm dọc cả tuyến đường** (khoảng 150 m một điểm, gửi theo từng đoạn 3 đến 5 km khi xe còn cách dưới 5 km) và danh sách tên đường lấy từ file luật | Khi đang dẫn đường (không gửi lúc chỉ xem lộ trình) | Lấy camera, biển báo, giới hạn tốc độ, giờ cấm |
| Nominatim (OpenStreetMap) | `nominatim.openstreetmap.org` | Chữ bạn tìm và ngôn ngữ app. **Không** gửi vị trí của bạn | Chỉ khi Apple Maps không có kết quả | Tìm địa điểm dự phòng |
| Vietmap (tùy chọn) | `maps.vietmap.vn` | Điểm đi và điểm đến (tọa độ), loại xe, tải trọng chở nếu là xe tải, khóa API của bạn | Chỉ khi bạn bật "Dùng Vietmap" và có khóa. Lỗi thì app chuyển sang Apple Maps, khi đó Apple Maps nhận như dòng đầu | Tính đường cho xe máy, xe tải |
| Google (chỉ app iPhone) | Địa chỉ link bạn dán, thường là `maps.app.goo.gl` rồi chuyển hướng tới trang Google Maps | Chính link rút gọn bạn dán | Chỉ khi bạn dán link rút gọn của Google Maps | Mở link để lấy địa điểm đầy đủ |
| GitHub | `raw.githubusercontent.com` | Không gửi dữ liệu cá nhân, chỉ yêu cầu tải một file | Khi mở app, khi bắt đầu dẫn đường, khi mở màn xem trước lộ trình (tối đa một lần mỗi giờ), và mỗi lần bạn bấm "Cập nhật luật ngay" trong Cài đặt (không giới hạn một giờ) | Cập nhật file luật giờ cấm |

Nếu bạn đổi địa chỉ file luật trong Cài đặt, các yêu cầu ở dòng GitHub trên đi tới máy chủ ở địa chỉ bạn nhập (chỉ nhận địa chỉ `https`), và máy chủ đó thấy địa chỉ IP của bạn. Ngoài bảng này, app không gửi dữ liệu tới nơi nào khác. Các bên trên có chính sách riêng và VietNav không kiểm soát việc họ ghi hay giữ dữ liệu. Vì Overpass nhận toàn bộ tuyến đường, nó có thể suy ra nơi bạn định đến. Hiện chưa có công tắc riêng để tắt việc gửi tuyến tới Overpass khi dẫn đường (dự kiến thêm cùng bước xin đồng ý vị trí); công tắc "Cảnh báo khung giờ cấm" chỉ tắt phần truy vấn thẻ cấm theo giờ.

## Quyền truy cập vị trí
App chỉ xin vị trí khi đang dùng ("Khi dùng app") và dùng vị trí chính xác để dẫn đường. Khi đang dẫn đường, app có thể tiếp tục nhận vị trí nền để lời chỉ đường không bị ngắt lúc khóa màn hình hoặc hạ cổ tay. Bạn thu hồi quyền bất cứ lúc nào trong cài đặt của đồng hồ hoặc iPhone; khi đó vẫn tìm điểm đến và xem lộ trình từ một nơi bạn chọn được.

## Nhật ký chẩn đoán (tùy chọn)
- **Mặc định tắt.** Bật bằng công tắc "Nhật ký chẩn đoán" trong Cài đặt.
- Khi bật, app ghi trên máy: thời điểm và tên của các sự kiện cố định (ví dụ lệch tuyến, mất GPS, giọng nói bận phải thay bằng rung, tải dữ liệu lỗi), kèm tối đa một số nguyên nhỏ như số lần thử.
- Nhật ký **không bao giờ ghi tọa độ, địa chỉ, tên địa điểm, tên đường hay chữ bạn tìm.** Điều này được bảo đảm bằng cấu trúc mã (không có chỗ để ghi chữ tự do) và có kiểm thử tự động.
- Giữ tối đa 300 dòng, dòng cũ bị xóa trước. Với mỗi cảnh báo, nhật ký ghi đúng việc đã xảy ra: "đã đọc" chỉ khi máy thật sự đọc ra tiếng; khi giọng tắt hoặc máy không có giọng của ngôn ngữ đang dùng thì ghi là "không có tiếng" (chỉ có rung và chữ).
- File nhật ký được đánh dấu không đưa vào bản sao lưu iCloud hay máy tính. App không tự gửi nhật ký đi đâu; chỉ khi bạn bấm "Xuất nhật ký" và chọn nơi gửi thì nhật ký mới rời máy.

## Quyền của bạn
- **Xóa lịch sử và nơi đã lưu:** Cài đặt, mục "Dữ liệu của bạn", nút "Xóa lịch sử và nơi đã lưu" (có xác nhận). Xóa điểm đến gần đây, Nhà, Cơ quan, nơi yêu thích, điểm dừng đang chờ, điểm do iPhone gửi sang đồng hồ (kể cả điểm gửi gần nhất còn giữ trong kết nối giữa hai máy), nhật ký chẩn đoán và bộ nhớ đệm mạng của app trên máy đó; các màn đang mở cũng bỏ nội dung cũ. Không xóa cài đặt. Làm ở từng máy riêng: xóa trên iPhone cũng yêu cầu đồng hồ bỏ điểm đến đã nhận, còn xóa trên đồng hồ không đụng tới iPhone.
- Gỡ app sẽ xóa toàn bộ dữ liệu trên máy đó.
- Dữ liệu đã gửi tới các bên ở bảng trên nằm ngoài tầm của VietNav; hãy xem chính sách của từng bên.

## Liên hệ
**[CHƯA ĐIỀN: địa chỉ liên hệ của chủ dự án. Phải điền một địa chỉ thật trước khi công khai hoặc nộp App Store; không để trống.]**
