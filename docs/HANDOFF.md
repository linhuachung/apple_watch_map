# VietNav Watch: ghi chú bàn giao (cập nhật 23/12/2026; bản đầu 21/12/2026)

Tài liệu này ghi lại toàn bộ bối cảnh để làm tiếp vào ngày mai: yêu cầu của bạn, các quyết định đã chốt, trạng thái code, những gì chưa kiểm chứng, và việc phải làm tiếp. Khi mở phiên mới, đưa file này cho Claude đọc trước.

## 0. CẬP NHẬT 23/12/2026 (đọc phần này trước; các mục 1–9 bên dưới là bản 21/12, một số chỗ đã cũ)

### Việc đã xảy ra
- Họp 4 agent (tiếng nói người dùng, UI/UX, tính năng + luật + App Store, kỹ thuật), rồi vòng 2 (kiểm chứng sự thật, người dùng giả lập, phản biện, tiền kiểm App Review). Mọi ý kiến "người dùng" là **mô phỏng**, không phải người thật. Chưa có nguồn nào chứng minh nhu cầu SOS, complication, tìm bạn, lịch sử hay cảnh báo mưa.
- Bạn trả lời "Làm tất cả": mình hiểu là duyệt đề xuất: sửa lô lỗi (Đợt 1.5), **hoãn** tìm bạn và báo sự cố cộng đồng, **thu SOS thành một nút mở SOS của Apple**, chạy CI/unit test, rồi cho agent test. Câu hỏi "kế hoạch rộng hay cắt MVP" và "đã push + chạy CI chưa" vẫn **chưa được trả lời**.
- Phản biện chính: "CI xanh không có nghĩa là chạy được trên đồng hồ"; Overpass công cộng không ổn định; điểm khác biệt thật là dữ liệu giờ cấm xe tải/xe máy ở Việt Nam. MVP đề xuất: một loại xe, rung chỉ hướng, giờ cấm cho 5–10 tuyến đã xác minh. Nếu CI báo hơn 20 lỗi API thì cắt phạm vi mạnh hơn.

### Đợt 1.5: đã sửa (chưa biên dịch, chỉ qua tree-sitter 0 lỗi)
- Ngày hiệu lực dùng lịch Gregorian cố định (`Fmt.makeFormatter`), không còn sai trên máy dùng lịch Phật; xe tải mặc định 5000 kg; `RoadName.normalize` không còn cắt "Ngô"/"Hẻm"; cấm đỗ hai bên đường gộp một mục (hết trùng id).
- **Chạy nền**: bỏ hẳn `HKWorkoutSession`/HealthKit (Apple DevRel không chấp nhận workout chỉ để giữ app sống; rủi ro bị từ chối 2.5.1). Thay bằng chế độ nền `location` (`UIBackgroundModes` và `WKBackgroundModes`, **chưa biết khóa nào đúng cho watchOS**) + `allowsBackgroundLocationUpdates` chỉ bật khi Info.plist có khai báo (đặt mà thiếu khai báo thì app bị hệ thống tắt). Chưa kiểm chứng giọng nói có tiếp tục khi hạ cổ tay không.
- Tự đổi đường: cần mốc so sánh cùng điều kiện (tuyến hiện tại phải nằm trong kết quả mới), xe tải chỉ tự đổi khi có Vietmap, lùi dần khi mất mạng, bỏ vị trí GPS quá 10 giây. **Chưa kiểm giờ cấm/tải trọng của tuyến mới.**
- Giọng nói/rung: chỉ camera, biển dừng, đường sắt, giờ cấm, quá tốc độ được đọc to; cảnh báo không xếp hàng; nhường lời rẽ 6 giây; rung rẽ phải/trái khác nhịp; mốc rung 250 m.
- Giao diện: nút kết thúc 44 pt có hộp xác nhận, chữ tối thiểu 12 pt, màu đã tính tương phản (≥5,8:1), dải chip 2 cảnh báo kế tiếp, luật chưa xác minh = viền nét đứt + dấu "?", Always-On, nhãn VoiceOver, nút Bắt đầu ở thanh dưới, chọn tuyến kèm "+N phút", ghi chú "tuyến tính cho ô tô" khi chọn xe máy/xe tải không có Vietmap, khóa ô tìm kiếm khi chạy nhanh, xử lý từ chối vị trí, màn Giới thiệu (OSM ODbL, quyền riêng tư), công tắc Chạy thử tách riêng trong "Dành cho nhà phát triển".
- Phát hành: app icon, `PrivacyInfo.xcprivacy`, `PRIVACY.md` (bản nháp; **email liên hệ là chỗ trống, cần luật sư rà**), `Package.swift` (target `VietNavCore` gồm Geo, Models, TimeRules, RuleStore, RouteComparer, OverpassClient, RestrictionProcessor) + 6 file test trong `Tests/VietNavCoreTests`, job `test` (`swift test`, không chặn build) trong workflow. Giá trị kỳ vọng trong test do mình tính tay/Python, **chưa chạy thật**.

### Pháp lý (đã tra, không phải tư vấn pháp lý)
- Luật 36/2024/QH15 Điều 9 khoản 6 cấm cầm và dùng điện thoại/thiết bị điện tử khi lái xe; Điều 33 khoản 3 điểm c (sửa bởi Luật 118/2025) cấm người lái xe máy dùng ô và "thiết bị âm thanh, trừ thiết bị trợ thính"; NĐ 168/2024 Điều 7 khoản 4 điểm đ phạt 800.000–1.000.000 đ. Văn bản **không** có chữ "tai nghe" hay "đồng hồ thông minh"; việc tai nghe có là "thiết bị âm thanh" hay không là diễn giải. Hệ quả thiết kế: không khuyên đeo tai nghe khi đi xe máy; kênh chính là loa đồng hồ và rung cổ tay; app không được đòi chạm màn hình khi đang chạy.
- Dữ liệu cá nhân: Luật 91/2025/QH15 (hiệu lực 1/1/2026) và NĐ 356/2025 thay NĐ 13/2023 (Điều 20 chuyển dữ liệu ra nước ngoài, Điều 31 dữ liệu vị trí). Cần luật sư trước khi làm tìm bạn.
- QCVN 41:2024/BGTVT: P.124 là "Cấm quay đầu", biển dừng là R.122. Việc biển cấm xe có gạch chéo đỏ không, chữ trên biển dừng ("DỪNG LẠI" hay "STOP"), màu P.131/P.102 là **chưa kiểm chứng** (nằm trong ảnh phụ lục). Giữ nguyên biển hiện tại.
- App Store: bundle ID `com.example.VietNav` và Team trống phải thay; cần chính sách quyền riêng tư (5.1.1), phương án khi từ chối vị trí, ghi công OSM, ghi chú cho App Review; Xcode 26 Organizer có thể không hiện "App Store Connect" cho app chỉ-watch (có thể cần app iOS bọc ngoài); phát hành cần 99 USD/năm + TestFlight.

### Kết quả các agent test (23/12, tất cả chỉ đọc code/mô phỏng, chưa có Swift thật)
- Rà biên dịch bằng mắt: không thấy lỗi chắc chắn. Nghi ngờ nhẹ: `ForEach` làm nội dung `Map`, `Annotation` với tiêu đề rỗng; `project.pbxproj` tự sinh chưa được rà UUID/build phase (nếu CI hỏng ngay bước nạp project thì nghi file này); chưa có scheme chia sẻ (nếu `-scheme VietNavWatch` báo không thấy thì cần commit scheme).
- Chạy thử logic bằng bản Python: cả 29 test cũ có kỳ vọng đúng; đã thêm 7 test mới (ngưỡng đổi đường, tên đường "Phó/Phố", QL1A, "24:30", `activeEnd`, làm tròn khoảng cách), kỳ vọng tính tay, chưa chạy thật.

### Còn thiếu / chưa làm
Chuỗi quyền vị trí tiếng Anh (`InfoPlist.strings`), hoàn tác khi tự đổi đường, mức cảnh báo Ít/Vừa/Nhiều, gộp truy vấn Overpass, màn hướng dẫn giọng tiếng Việt, tóm tắt chuyến đi, cập nhật ảnh minh họa thiết kế theo UI mới.

### Phát hiện từ các agent test (mô phỏng + đọc code; đánh dấu [ĐÃ SỬA] / [CHƯA])
1. [ĐÃ SỬA] Banner giờ cấm độc chiếm màn hình (d=0 luôn xếp trước); nay nhường cảnh báo sát mặt trong 40 m và ghi "đến HH:mm". [CHƯA] Banner vẫn che mũi tên rẽ khi đang trong đoạn cấm.
2. [ĐÃ SỬA] Giờ cấm nay xét cả khoảng thời gian xe đi qua đoạn (mẫu 5 phút). [CHƯA] Luật khớp theo tên đường, không theo thành phố (trường `city` chưa dùng) nên "Nguyễn Văn Linh" ở Đà Nẵng cũng bị báo; cần hộp giới hạn theo thành phố.
3. [ĐÃ SỬA một phần] Xe máy luôn yêu cầu MapKit tránh cao tốc (chỉ là ưu tiên, không đảm bảo). [CHƯA] Chưa cảnh báo nếu tuyến vẫn có cao tốc.
4. [ĐÃ SỬA] Khóa tìm kiếm chỉ dùng vị trí dưới 10 giây tuổi; `stopAll` và các màn tìm kiếm/lộ trình xin vị trí mới; "Thử lại" xin vị trí mới.
5. [ĐÃ SỬA] Có dòng "Lệch tuyến"/"Chưa tìm được đường, đang thử lại"; đoạn cảnh báo tải lỗi được thử lại 4 vòng mỗi 30 giây; có cảnh báo "Mất GPS" sau 15 giây không có vị trí.
6. [CHƯA, cần bạn quyết] Luật từ OSM được coi là "đã xác minh" (đỏ, có tiếng) còn luật có dẫn báo chí lại "chưa xác minh" (xám, im lặng): ngược với độ tin cậy thực tế.
7. Phụ: [ĐÃ SỬA] giao diện sáng nay 07:00–17:00. [CHƯA] chỉ có chế độ nền "location", chưa có "audio" nên giọng có thể im khi hạ cổ tay (chỉ thử được trên đồng hồ thật); lời rẽ Apple Maps không có tên đường hay lối ra vòng xuyến; không có chế độ tiết kiệm pin/cảnh báo pin yếu.

### Phát hiện từ agent vòng đời + logic (đã sửa trong code, chưa biên dịch)
- Cảnh báo camera/đường sắt/biển dừng bị nuốt vĩnh viễn khi lời rẽ đang đọc (đã đánh dấu "đã báo" trước khi biết có đọc được không). Nay `speakAlert` trả về true/false và chỉ đánh dấu khi đã đọc (thử lại mỗi giây, bỏ cuộc khi còn dưới 30 m). Cùng sửa cho "Quá tốc độ" và giờ cấm.
- Bộ đếm `queued` có thể kẹt: thay bằng `synth.isSpeaking`; trả phiên âm thanh khi dừng để nhạc nền to lại.
- Tính lại đường cũ ghi đè chuyến mới: nay có mã `rerouteToken` + `routeEpoch`; `start()`/`stop()` đặt lại `rerouteFailures`, `lastReroute`, `isRerouting`.
- Đoạn cảnh báo tải lỗi 3 lần bị bỏ vĩnh viễn: nay được thử lại.
- `RuleStore` ưu tiên cache dù bản trong gói mới hơn: nay chọn bản có version/ngày cao hơn và từ chối lùi bản; `refresh` kiểm https không phân biệt hoa thường.
- Luật mới chỉ có tác dụng cho chuyến sau: nay làm mới ngay khi mở màn lộ trình.
- `.arrived` không dừng `warnings`: nay dừng. `notice` dùng mã riêng thay vì so `routeEpoch`.
- Lỗi logic nhỏ: `mergeAdjacent` gộp nhầm hai luật khác nguồn; đoạn cuối ngắn hơn 20 m; `minutes("24:30")`; "QL1A" thiếu biến thể; "Phó/Phổ" bị tước như "Phố"; `Fmt.distance(985)` ra "1000 m".
- Chưa sửa (đã biết): `ConditionalParser` bỏ im lặng các dạng `Mo-Fr 06:00-09:00,Sa 06:00-12:00`, `Sa,PH ...`, `; Su off`; `Schedule.summary` gộp sai khi các cửa sổ có tập ngày khác nhau; luật QL50 áp cho mọi xe tải dù văn bản chỉ cấm xe đầu kéo; pin (vẽ lại cả tuyến mỗi giây, MKDirections mỗi 120 giây, `TimelineView` mỗi phút) cần đo trên máy thật; chưa có `scenePhase`/`CLBackgroundActivitySession`.

### Việc bạn cần làm (mình không làm thay được)
1. Đổi `build-workflow.yml` thành `.github\workflows\build.yml` (zip đã có đúng đường dẫn), `git push`, chạy Actions "Build watchOS app" (nay có thêm job `test`) và gửi log.
2. Điền email trong `PRIVACY.md`; rà `data/restrictions.json`.
3. Trả lời: làm kế hoạch rộng hay cắt MVP? Không bắt đầu Đợt 2 trước khi CI xanh.

### Bổ sung buổi tối 23/12 (sau họp)
- Trong đoạn cấm giờ: banner trên cùng nhường cho lời rẽ, có chip nhỏ "đến HH:mm" (NavigationScreen.insideBanner / chipItems).
- Tự đổi đường: kiểm tra mỗi 5 phút khi còn trên 20 phút đường; thông báo giữ 20 giây kèm nút "Quay lại đường cũ" (NavigationEngine.undoSwitch, cao 44 pt).
- Canvas thiết kế đã dựng lại đủ 12 bảng: luồng, luồng chính, giao diện sáng, tìm kiếm, lộ trình, dẫn đường, cảnh báo, giờ cấm, trạng thái đặc biệt, cài đặt, biển báo và màu, giọng/rung. Đây là ảnh dựng từ code, không phải ảnh chụp đồng hồ thật. Hình bên trong biển và hình bát giác của biển dừng vẫn chưa đối chiếu ảnh phụ lục QCVN 41:2024.
- Biển báo: đã sửa theo QCVN 41:2024 (bỏ gạch chéo trên biển cấm xe, chữ biển dừng đổi thành STOP). Xem docs/SIGNS.md: danh sách khớp, chưa chắc và không phải biển QCVN.
- Ý kiến người dùng giả lập (5 vai): xem docs/USER_FEEDBACK.md. Không phải khảo sát thật.
- Chưa làm: ConditionalParser nhiều dạng và "off", Schedule.summary nhóm theo ngày, bbox theo thành phố cho luật, giảm vẽ tuyến trên bản đồ khi Always-On.

## 1. Mục tiêu sản phẩm

App dẫn đường chạy **độc lập trên Apple Watch (watchOS 26, Series 11 trở lên)**, giống Vietmap Live: bản đồ trực tiếp, chỉ đường từng bước bằng giọng tiếng Việt và rung, biển báo và cảnh báo trên đường, báo quá tốc độ. Hỗ trợ xe máy, ô tô, xe tải.

Người dùng: nói tiếng Việt, máy tính **Windows, không có Mac**, múi giờ Asia/Bangkok. Repo GitHub: `https://github.com/linhuachung/apple_watch_map.git`. Đường dẫn dự án trên máy: `C:\Users\chung\Documents\VietNavWatch\`.

## 2. Các quyết định đã chốt (đừng hỏi lại)

| Chủ đề | Quyết định |
|---|---|
| Nguồn dữ liệu | Trừu tượng hóa, chuyển được. **Mặc định miễn phí**: Apple Maps (MapKit) cho đường và tìm kiếm, OSM/Overpass cho biển báo, Nominatim dự phòng. Vietmap chỉ là tùy chọn khi có key, lỗi tự rơi về MapKit. Lý do: bạn nói "API nào free thì lấy luôn nếu Vietmap có phí". |
| Kiến trúc | Watch độc lập (standalone), không cần iPhone. |
| Phương tiện | Xe máy, ô tô, xe tải. |
| Giờ cấm | Cả 4 loại: cấm xe tải theo giờ, cấm xe máy/ô tô theo giờ, đường một chiều hoặc đổi chiều theo giờ, cấm đỗ theo giờ. Nguồn: **OSM thẻ `*:conditional` + file luật JSON tự cập nhật**. |
| Dữ liệu luật ban đầu | Claude tra cứu và nhập mẫu **có dẫn nguồn**, đánh dấu `verified:false`, bạn rà lại. Không điền từ trí nhớ. |
| Đổi đường khi có đường nhanh hơn | **Tự đổi luôn**, báo bằng giọng nói. |
| Tìm bạn | Mã mời + máy chủ riêng, **Supabase + mã ẩn danh** (mã thiết bị + tên hiển thị). Chia sẻ vị trí **tự tắt sau thời hạn** (1 giờ, 8 giờ, hoặc đến khi tắt), hai bên đồng ý, chế độ ẩn, dừng một chạm. |
| SOS | Gửi vị trí cho bạn bè trong app + mở SOS của Apple. Watch không tự gọi hay nhắn SMS được. |
| Tính năng thêm | Nhà/Cơ quan/địa điểm lưu, SOS, tránh thu phí và cao tốc, mặt đồng hồ phụ (complication), báo sự cố cộng đồng kiểu Waze, cảnh báo mưa và ngập, lịch sử hành trình và thống kê. **Tất cả là tùy chọn bật/tắt trong app**, nhưng phải làm đàng hoàng. |
| Cách làm | **Chia đợt, build xanh rồi mới sang đợt sau.** |
| Apple Developer | Chưa có. "Làm trước rồi tính." Push SOS tới bạn bè (APNs) chưa làm được; thiết kế để thêm sau. Tập trung build xanh trước. |

## 3. Trạng thái hiện tại

### Đợt 1: code đã viết xong, CHƯA BUILD
Không có Xcode trong môi trường làm việc nên **chưa từng biên dịch**. Đã kiểm tra: cú pháp 20 file Swift bằng tree-sitter (0 lỗi), `project.pbxproj` nạp được bằng thư viện `pbxproj` (1 target, 21 build files), logic đọc khung giờ thử bằng bản Python tương đương (đã bắt và sửa lỗi `weight>3.5` bị đọc thành thứ Tư).

Đã làm trong Đợt 1:
1. **Giao diện sáng/tối/tự động** (`Core/Theme.swift`): tự động sáng 06:00–18:00. `ThemedRoot` bọc app, tick mỗi phút bằng `TimelineView(.everyMinute)`, truyền `Palette` và `colorScheme` (bản đồ theo).
2. **Bản đồ luôn mới**: `.mapStyle(.standard(showsTraffic:))`, Overpass `cachePolicy = .reloadIgnoringLocalCacheData`, đọc `osm3s.timestamp_osm_base` để hiện giờ cập nhật, hiện "Cập nhật HH:mm" của tuyến. Không có bản đồ offline.
3. **Tự đổi đường nhanh hơn** (`Engine/RouteComparer.swift`, `NavigationEngine.checkForFasterRoute`): mỗi 120 giây hỏi lại các tuyến từ vị trí hiện tại; tuyến mới "trùng ≥85%" với phần còn lại của tuyến cũ được coi là ETA mới của tuyến cũ; đổi nếu tuyến khác nhanh hơn ≥ max(240 giây, 10%); chống đổi qua lại: cách lần đổi trước ≥ 300 giây; tắt khi chạy thử (simulate) và khi còn < 1,5 km.
4. **Khung giờ cấm**:
   - `Core/TimeRules.swift`: `TimeWindow`, `Schedule.isActive(at:)` (giờ VN, hỗ trợ qua nửa đêm), `ConditionalParser` đọc `no @ (Mo-Fr 06:00-09:00,16:00-19:00)`. Chỉ nhận ngày trong tuần + khung giờ; bỏ qua ngày lễ, mặt trời mọc/lặn, thời tiết, điều kiện tải trọng (không đoán).
   - `Providers/RestrictionProcessor.swift`: tìm đoạn tuyến chạy dọc một `way` (cách <14 m, cùng/ngược hướng), tạo `RouteRestriction` từ OSM (cấm xe theo khóa cụ thể nhất: motorcycle/motorcar/hgv/goods → motor_vehicle → vehicle → access; `oneway:conditional`; `parking:*:conditional`) và từ file luật (khớp theo tên hoặc `ref`, chuẩn hóa bỏ dấu).
   - `Engine/WarningEngine.swift`: đánh giá luật **theo lúc xe tới đoạn** (`now + khoảng cách × giây/mét`), banner + giọng nói; luật `verified:false` hiện xám, không đọc to trừ khi bật `speakUnverified`; cấm đỗ chỉ hiện banner thông tin trong 150 m.
   - `Core/RuleStore.swift`: nạp bản trong app (`Resources/restrictions.json`), cache ở Application Support, tải bản mới từ `AppSettings.defaultRulesURL` (raw GitHub của repo) khi mở app và khi bắt đầu dẫn đường (tối đa 1 lần/giờ); chỉ nhận nếu giải mã được và có ≥1 luật.
5. **Xe tải**: `VehicleType.truck`, tải trọng (`truckWeightKg`, mặc định 5000 từ 23/12), Vietmap nhận `capacity=<kg>` (docs ví dụ `capacity=2000`; đơn vị kg suy từ ví dụ, **chưa xác nhận hẳn**).
6. **Nhà/Cơ quan/yêu thích** (`SavedPlaces`), **tránh thu phí/cao tốc** (MapKit `tollPreference/highwayPreference`; Vietmap chưa hỗ trợ tùy chọn này trong code), chọn trong tối đa 3 tuyến thay thế ở màn lộ trình.
7. Biển báo mới `RestrictionSign` (cấm xe, cấm đỗ, cấm ngược chiều) trong `Views/Signs.swift`.

### Dữ liệu luật (`data/restrictions.json`, 2 luật + 3 ghi chú khu vực, tất cả `verified:false`)
- Nguyễn Văn Linh (TP.HCM), phần đường hỗn hợp từ Huỳnh Tấn Phát đến QL1: xe tải trên 2,5 tấn (`minWeightKg: 2501`), 06–08h, 11–13h, 17–19h, mọi ngày; áp dụng từ 9/5/2020 (Tuổi Trẻ 06/05/2020). **Chưa kiểm tra còn hiệu lực.** Vì khớp theo tên nên có thể báo cả ngoài đoạn này.
- QL50 (TP.HCM), đoạn Đa Phước đến Nguyễn Văn Linh: **xe đầu kéo**, 06–20h (Tuổi Trẻ 24/11/2023). App chưa phân biệt đầu kéo với xe tải thường nên báo cho mọi xe tải.
- Khu vực (chỉ hiển thị, không cảnh báo): Hà Nội QĐ 01/2026/QĐ-UBND (xe tải từ 2 tấn trong khu vực trong các đường bao; **nguồn mâu thuẫn**: 06:00–21:00 so với giờ cao điểm 6–9h và 16–19h30; đã ghi rõ trong file; chưa có URL gốc); Hà Nội vùng phát thải thấp trong Vành đai 1 từ 1/7/2026 (NQ 57/2025/NQ-HĐND, QĐ 3273/QĐ-UBND, 9 phường, giờ cao điểm 06:00–09:00 và 16:00–19:30); dự thảo TP.HCM hạ ngưỡng xe tải xuống 1 tấn (chưa có hiệu lực).
- Đã bỏ: Lê Thánh Tôn (chưa rõ nội dung điều chỉnh từ 26/7/2025), quy định TP.HCM cũ (121/2007/QĐ-UBND đã hết hiệu lực).

### Đã gửi và đang có
- `C:\Users\chung\Documents\VietNavWatch\` đã có toàn bộ code Đợt 1 (trừ `.github`; workflow đang ở `build-workflow.yml`, phải đổi thành `.github\workflows\build.yml`).
- `VietNavWatch.zip` chứa bản đầy đủ đúng cấu trúc, có `.github/workflows/build.yml`.
- Artifact thiết kế "VietNav giao diện Apple Watch": https://claude.ai/artifact/CNKdrQbeXWqtA5JaanbQei (2 bảng: 4 màn hình tối; và Đợt 1 gồm giao diện sáng, cấm xe đã có nguồn, luật chưa xác minh, đổi đường). Là ảnh minh họa dựng theo code, không phải ảnh chụp thật.

## 4. Việc phải làm đầu tiên (ngày mai)

1. **Đẩy lên GitHub.** Sandbox Claude không push được (token không hợp lệ, repo chưa cấp quyền cho Claude GitHub App). Tự làm trên PowerShell:
   ```powershell
   cd C:\Users\chung\Documents\VietNavWatch
   mkdir .github\workflows -Force
   Move-Item build-workflow.yml .github\workflows\build.yml -Force
   git init
   git add .
   git commit -m "VietNav Watch: Dot 1"
   git branch -M main
   git remote add origin https://github.com/linhuachung/apple_watch_map.git
   git push -u origin main
   ```
   Nếu repo đã có commit (README): `git pull --rebase --allow-unrelated-histories origin main` rồi push lại.
2. Vào tab **Actions** của repo, xem workflow "Build watchOS app" (runner `macos-26`, `xcodebuild build -project VietNavWatch.xcodeproj -scheme VietNavWatch -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO`). Nếu đỏ, tải artifact `build-log` hoặc copy phần "Tóm tắt lỗi biên dịch" gửi Claude để sửa. Lặp đến khi xanh.
3. Rà `data/restrictions.json`, dòng nào đã đối chiếu văn bản gốc còn hiệu lực thì đổi `verified` thành `true`. Thêm luật mới chỉ khi có nguồn.
4. Sau khi build xanh, mới bắt đầu Đợt 2.

## 5. Rủi ro biên dịch cần để ý khi đọc log CI

- `MKDirections.Request.tollPreference` / `highwayPreference`: chưa xác nhận có trên watchOS (trang Apple cần JavaScript, không đọc được). Nếu lỗi, bỏ hoặc bọc điều kiện, dùng cách khác (ví dụ không hỗ trợ tránh thu phí trên Apple Maps).
- `MapStyle.standard(showsTraffic:)` trên watchOS.
- `Map` SwiftUI trên watchOS: `MapCamera`, `MapPolyline`, `Annotation`, `interactionModes: []`.
- `.digitalCrownRotation`, `.containerBackground(_, for: .navigation)`, `TimelineView(.everyMinute)`.
- Tuple có nhãn và suy luận kiểu trong `RestrictionProcessor` (đã gán nhãn rõ), `guard let (r, d) = best` trong `WarningEngine`.
- Swift Concurrency: closure `Task.detached` bắt biến; `SWIFT_VERSION 5.0` nên chủ yếu là cảnh báo.
- `ThemedRoot` dùng `@ViewBuilder var content` với memberwise init.
- (Đã đổi 23/12) HealthKit/workout đã bỏ; thay bằng `location` background mode. Cài lên đồng hồ thật vẫn cần Team ký; CI dùng `CODE_SIGNING_ALLOWED=NO`.

## 6. Kế hoạch các đợt sau (tất cả tùy chọn bật/tắt trong Cài đặt)

### Đợt 2 (sau khi Đợt 1 xanh)
- **Tìm bạn** (Supabase, mã ẩn danh): bảng `devices` (id, display_name, created), `friendships` (a, b, trạng thái, hai bên đồng ý), `locations` (device_id, lat, lon, heading, speed, updated_at, `expires_at`). RLS: chỉ bạn bè đã xác nhận đọc được vị trí; xóa hàng khi hết hạn. Thời hạn chia sẻ: 1 giờ / 8 giờ / đến khi tắt; chế độ ẩn; nút dừng một chạm. Mã mời ngắn một lần dùng. Không thu số điện thoại hay email. Cần bạn tạo project Supabase (miễn phí) và đưa URL + anon key (không dán key vào chat nếu có thể; điền vào Info.plist/Settings).
- **SOS**: gửi vị trí cho bạn bè trong app (hiện chỉ thấy khi họ mở app, vì chưa có APNs) + hướng dẫn mở SOS của Apple. Thiết kế sẵn để thêm APNs khi có Apple Developer.
- **Mặt đồng hồ phụ (complication)**: cần thêm target WidgetKit, sửa `genproj.py` (hiện chỉ sinh một target) hoặc chuyển sang XcodeGen (`project.yml`).

### Đợt 3
- **Báo sự cố cộng đồng** kiểu Waze (cần kiểm duyệt, chống spam, hết hạn tự động).
- **Cảnh báo mưa và ngập**: cần chọn nguồn dữ liệu miễn phí (ví dụ Open-Meteo; nguồn ngập chưa chọn).
- **Lịch sử hành trình và thống kê**: lưu cục bộ trên đồng hồ.

### Việc mở khác
- Xem trước khung giờ cấm ngay ở màn lộ trình (hiện chỉ cảnh báo khi đang dẫn đường).
- Luật theo khu vực (ranh giới đa giác) để cảnh báo tự động cho Hà Nội/TP.HCM.
- Phân biệt xe đầu kéo với xe tải thường.
- Cách cài lên đồng hồ khi không có Mac: cần Apple Developer trả phí (99 USD/năm) và đường ký/phát hành qua GitHub Actions + TestFlight. Chưa làm.

## 7. Cấu trúc code

```
VietNavWatch/
  .github/workflows/build.yml        (CI, macos-26-intel)
  data/restrictions.json             (luật, app tải bản này)
  data/README.md                     (quy tắc nhập luật)
  docs/HANDOFF.md                    (file này)
  Supporting/Info.plist, VietNavWatch.entitlements
  project.yml                        (XcodeGen, tùy chọn)
  VietNavWatch.xcodeproj/            (sinh bằng tools/genproj.py, chưa mở bằng Xcode)
  VietNavWatch/
    VietNavApp.swift                 AppEnvironment, ThemedRoot, nối Combine
    Core/ Geo, Models, Settings(+SavedPlaces, Recents), Theme, TimeRules, RuleStore
    Providers/ RoutingProvider (MapKit, Vietmap v4, Fallback), PlaceSearch, OverpassClient, RestrictionProcessor
    Engine/ LocationService (+workout keep-alive), VoiceGuide, WarningEngine, NavigationEngine, RouteComparer
    Views/ Signs, SearchViews, NavigationScreen, SettingsView (+RulesListView)
    Resources/restrictions.json      (bản dự phòng gói trong app)
```

Công cụ ngoài repo (trong sandbox của Claude, có thể mất): `/home/claude/tools/genproj.py` sinh lại `project.pbxproj` từ cây thư mục (nhận swift và json trong `Resources`); khi thêm file Swift mới phải chạy lại hoặc thêm file vào Xcode. Nếu sandbox mất, tạo lại hoặc dùng XcodeGen: `xcodegen generate` (cần Mac) hoặc để CI dùng `.xcodeproj` hiện có.

## 8. Sự thật đã tra cứu (để khỏi tra lại)

- Vietmap Route v4: `GET https://maps.vietmap.vn/api/route/v4?apikey&point=lat,lng&point=...&vehicle=car|motorcycle|truck&points_encoded=true`; phản hồi `paths[].distance(m)/time(ms)/points(polyline5)/instructions[]{text,street_name,interval,sign}`; xe tải cần `capacity`; `alternative=true`; `annotations=toll,congestion`. Trial 60.000 giao dịch, 500 request/ngày/API. Autocomplete/place v3 chưa kiểm chứng nên tìm kiếm dùng MapKit/Nominatim.
- GitHub Actions `macos-26` GA từ 26/02/2026.
- Watch không gửi SMS/gọi điện được bằng code; SOS phải đi qua máy chủ + SOS của Apple.
- Apple Maps không có profile xe máy hay xe tải, không có dữ liệu cấm theo giờ → app chỉ cảnh báo, không tự né.
- Dữ liệu cảnh báo OSM ở Việt Nam còn thưa; app chỉ hiện biển khi có dữ liệu, không tự đoán.
- Nghị định 168/2024/NĐ-CP là mức phạt vi phạm giao thông (dẫn trong bài vietbao.vn), không dùng làm nguồn khung giờ.

## 9. Quy ước làm việc đã dùng

- Trả lời tiếng Việt. Gọi artifact là "đã tạo/cập nhật artifact", không nói "publish".
- Không tự gõ mật khẩu, key; không push/gửi/đăng khi chưa có yêu cầu rõ.
- Không điền dữ liệu luật từ trí nhớ; luôn dẫn nguồn và đánh dấu chưa xác minh.
- Mọi tính năng mới phải có công tắc trong Cài đặt.
- Mỗi đợt kết thúc bằng: kiểm tra cú pháp, chép file vào `Documents\VietNavWatch`, gửi zip, bạn push và chạy CI, gửi log lại.

## Cập nhật 28/12/2026 (đợt thử xe máy)
- Sửa an toàn: xe tải chỉ dùng `maxspeed:hgv` (không có thì không hiện số, không báo quá tốc độ); không có giọng vi-VN thì không đọc to (chỉ rung + chữ); phiên âm thanh chỉ coi là sẵn sàng khi hệ thống báo kích hoạt xong.
- Test mới: `Tests/VietNavCoreTests/SpeedLimitTests.swift`, lớp `MotorcycleRestrictionTests` trong `RestrictionProcessorTests.swift`. Chưa chạy (không có Swift trong sandbox); CI sẽ chạy.
- Thêm `VietNavPhone/` (app iPhone vỏ), `project.ios.yml`, job `ipa` (chỉ chạy tay) trong `.github/workflows/build.yml`, hướng dẫn `docs/INSTALL_REAL_WATCH.md`. Chưa kiểm chứng trên Xcode/đồng hồ thật.
- CHƯA làm: cảnh báo khi tuyến xe máy vẫn có đoạn cao tốc (hiện chỉ xin Apple Maps tránh cao tốc).
- Rủi ro mở: xe máy vẫn dùng `maxspeed` chung khi không có số riêng; số này có thể cao hơn mức được phép cho xe máy. Chưa xác minh số liệu luật.
- Canvas: thêm bảng 12 (thử xe máy) và 13 (cài thử).

## Cập nhật 29/12/2026 (tình hình CI)
Kết quả thật trên GitHub Actions (đây là bằng chứng biên dịch đầu tiên):
- Run #1 (`macos-26`, hai job): cả hai bị hủy sau 15 phút vì không có máy macOS.
- Run #2: job `test` **xanh, `swift test` chạy qua** (logic thuần và test xe máy biên dịch và đạt). Job `build` không bao giờ được cấp máy.
- Run #3 (một job `ci`, `macos-26`): không được cấp máy, bị hủy sau 15 phút. Ghi chú của GitHub: hàng đợi macOS arm64 đang quá tải.
- Run #4 (`macos-26-intel`): **có máy**. `swift test` xong trong 1 phút 35 giây. Bước `xcodebuild -list -project VietNavWatch.xcodeproj` **treo gần 45 phút** rồi báo "The hosted runner lost communication with the server". Chưa biết nguyên nhân (chưa có log chi tiết).
- App đồng hồ **chưa từng được biên dịch**: chưa có lỗi code nào được thấy.

Kiểm tra tĩnh `project.pbxproj` (sinh tay): ngoặc cân bằng, 71 đối tượng, mọi UUID được tham chiếu đều có định nghĩa. Không thấy lỗi cấu trúc, nên nghi máy chạy (thiếu SDK watchOS hoặc dịch vụ simulator đứng) chưa loại trừ được file project.

Run #5 (commit `c1a2cad`) vẫn dùng bản workflow cũ: file trong `Downloads` là bản cũ nên commit đó chỉ đổi máy từ Intel về `macos-26`, và lúc kiểm tra run vẫn chưa được cấp máy. Bản mới vào repo ở commit kế tiếp, chạy trên `macos-26-intel`.

Workflow bản mới: giới hạn thời gian từng bước, bước "Chẩn đoán máy" (SDK, runtime simulator, dung lượng), build bằng project sinh tay rồi build bằng project sinh từ `project.yml` (XcodeGen) để so sánh, in `BUILD SUCCEEDED/FAILED`, lưu log `test.log`, `build.log`, `build-xcodegen.log`.

Việc tiếp theo: đọc bước "Chẩn đoán máy" và các bước build trong run chạy bản workflow mới (kết quả và lỗi biên dịch hiện thành annotation ở trang run). Nếu cả hai build đều treo, thử `xcodebuild -downloadPlatform watchOS` hoặc đổi sang `macos-26` vào giờ ít người dùng. Chưa sửa code app khi chưa có log biên dịch. Không bắt đầu Đợt 2 trước khi CI xanh.

Run #6 (`e4112a0`, `macos-26-intel`): máy được cấp ngay, `swift test` xanh, app đồng hồ được biên dịch lần đầu và lỗi ở hai API không có trên watchOS: `Menu` (`SearchViews.swift`, đã thay bằng `confirmationDialog`) và `pausesLocationUpdatesAutomatically` (`LocationService.swift`, đã bỏ). Cả project sinh tay lẫn project XcodeGen đều biên dịch tới code, nên file project không phải nguyên nhân. Run #4 treo ở `xcodebuild -list` không lặp lại.

**Run #7 (`5159897`): CI xanh, `BUILD SUCCEEDED` cho watchOS Simulator (không ký).** Chưa chạy app trên Simulator hay đồng hồ thật. Việc tiếp theo thay cho đoạn ở trên: chạy tay workflow để tạo `.ipa` và thử cài theo `docs/INSTALL_REAL_WATCH.md`. GitHub sẽ bỏ máy macOS Intel trong năm 2027, khi đó phải đổi `runs-on`.

Lưu ý quy trình: `device_commit_files` không được ghi `.github/workflows/build.yml` (file được bảo vệ), nên người dùng tự chép file này.

### Đợt cải thiện sau khảo sát app đối thủ (29/12/2026)

Cả ba đợt đã vào `main` và CI xanh. **Chưa đợt nào được chạy trên Simulator hay đồng hồ thật.**

- Đợt 1 (`55f30ee`, run #8): mũi tên rẽ luôn hiện khi có cảnh báo, chế độ "Chỉ mũi tên", tải lại cảnh báo bị lỗi, giữ cảnh báo đã tải khi đổi đường, câu miễn trừ theo yêu cầu của Apple, CI đỏ khi `swift test` hỏng.
- Đợt 2 (`2d1cdf3`, run #9): app iPhone tìm địa điểm và đọc link Google/Apple Maps rồi gửi sang đồng hồ (`Core/PhoneLink.swift`); job `ipa` chạy ở mọi lần push và biên dịch app iPhone lần đầu.
- Đợt 3 (`3efe322`, run #10): tiếng Anh cho app đồng hồ (chữ và giọng đọc), nhiều điểm dừng (tối đa 5, chỉ giữ trong bộ nhớ), đều có công tắc trong Cài đặt.

Chuỗi hiển thị mới trong app đồng hồ phải viết bằng `tr("tiếng Việt", "English")` (định nghĩa ở `Core/Models.swift`). App iPhone và nội dung `data/restrictions.json` vẫn chỉ có tiếng Việt.

Chưa làm vì thiếu thứ bên ngoài: dữ liệu camera và tốc độ tốt hơn (cần nguồn có giấy phép), cảnh báo cộng đồng (cần máy chủ, kiểm duyệt, tuân thủ quy định dữ liệu cá nhân).

Cần thử trên đồng hồ thật: rung khi hạ cổ tay, giọng vi-VN và en-US, gửi điểm từ iPhone, nút "Đi tiếp" sau khi đến nơi, chữ tiếng Anh có bị cắt trên màn nhỏ không.

## Cập nhật 30/12/2026 (sửa lỗi đợt 1B)

Commit `57ed42e`, CI run #12 xanh (swift test, build đồng hồ, archive `.ipa` bản 12). **Chưa chạy trên máy thật.**

- Đã sửa: tính lại đường khi GPS về; iPhone báo thiếu dữ liệu cảnh báo; mất GPS có rung; lệch tuyến thì tạm ngừng cảnh báo; giọng bận thì rung; thẻ OSM ghi "Từ OSM, chưa đối chiếu" (vẫn đọc to); link `/dir` tới tên địa điểm; đến nơi thì iPhone tự khóa; số bản dựng ở mục Giới thiệu; luật tải về không tự nhận "đã xác minh".
- Chỉ có test tự động cho: link `/dir`, nhãn nguồn, cờ xác minh của file tải về. Phần còn lại mới biên dịch được.
- Thử đầu tiên trên đồng hồ: hạ cổ tay xem còn rung không.

## Cập nhật 30/12/2026 (đợt 2, nhánh `dot-2-test-va-rieng-tu`)

Commit `3281c15`, CI run #13 xanh (swift test, build đồng hồ, archive `.ipa` bản 13). **Chưa gộp vào `main`, chưa chạy trên máy thật.**

- `NavigationEngine` và `WarningEngine` chạy được trong `swift test` qua các giao thức ở `Core/EngineInterfaces.swift`.
- Xe tải tách hai số: `truckCargoKg` (file luật, Vietmap) và `truckGrossKg` (thẻ `hgv` của OSM, từ 3,5 tấn). `truckWeightKg` cũ (mục 3 bên trên) được chuyển sang cả hai rồi xóa.
- Nhật ký chẩn đoán (mặc định tắt, không tọa độ, không tên), nút xóa lịch sử và nơi đã lưu, `PRIVACY.md` viết lại.
- Sửa lỗi review: lệnh cấm xe không còn bị cấm đỗ hay luật im lặng che; đang trong đoạn cấm mà giọng bận thì đọc sau; mất GPS thì gỡ biển tốc độ; địa chỉ "123/4" không còn bị cắt.
- **Còn thiếu:** email liên hệ trong `PRIVACY.md` (đang để `[CHƯA ĐIỀN ...]`); màn đồng hồ chế độ chỉ mũi tên khi có nút hoàn tác giờ có thêm một chip, chưa ai xem bố cục; chưa có công tắc ngừng gửi lộ trình tới Overpass (chờ màn đồng ý); iPhone không kết nối được đồng hồ thì điểm đến đã gửi có thể còn trên đồng hồ.
