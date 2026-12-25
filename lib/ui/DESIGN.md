# Giao diện di động Trọ Tốt

Đặc tả này áp dụng cho Flutter từ 25/12/2026, thay thế các ví dụ giao diện di động trong tài liệu thiết kế cũ ở thư mục gốc. Màn hình và thao tác quản trị nằm trong dashboard web. Khi đăng nhập trên điện thoại, mọi tài khoản dùng cùng các chức năng dành cho người tìm phòng và người đăng tin.

## Nhận diện và điều khiển

- Dùng [bộ điều khiển chung](kit.dart) trên Flutter Widgets và Cupertino. Giữ `uses-material-design: false`. Tránh các thành phần Material, màu theo hình nền và giao diện AOSP mặc định.
- Màu và kiểu chữ lấy từ [design_system.dart](design_system.dart). Đầu trang dùng nền bạc hà nhạt với biểu tượng mái nhà xanh petrol và dấu kiểm trắng.
- Dùng Be Vietnam Pro 400, 600 và 700. Tiêu đề trang 27, tiêu đề nhóm 20, tên phòng 18, giá 21, nội dung 15 và chữ phụ 13–14. Thẻ nhỏ dùng tên phòng 15,5 và giá 16,5. Đơn vị tính theo điểm ảnh logic của Flutter.
- Lề ngang 20, cách nhóm 24. Bo góc ô nhập 13, nút 14, bảng thông tin 16, thanh điều hướng 34. Chừa 100 điểm ở cuối nội dung có thanh nổi, cộng phần an toàn của thiết bị.

| Vai trò | Màu |
| --- | --- |
| Nền trang | `#F3F7F9` |
| Bề mặt | `#FFFFFF` |
| Chữ chính, chữ phụ | `#0B2330`, `#405965` |
| Đầu trang chủ và đăng nhập | `#E1F9F3` |
| Giá, nút chính, mục đang mở | `#006B70` |
| Diện tích và bộ lọc đang chọn | `#00584F` trên `#DCF4F0`, viền chọn `#006B70` |
| Nền phụ, đường phân cách, viền ô nhập | `#EEF3F6`, `#D6E2E8`, `#778F9B` |
| Phòng đã lưu | Tim đặc `#C33255` |
| Chờ xác nhận, đã xác nhận, lỗi | `#89500F`, `#146643`, `#B1263F` kèm nhãn trạng thái |

Kiểm tra tương phản chữ và viền bằng `test/mobile_palette_test.dart`. Luôn đọc được trạng thái từ nhãn, hình dạng hoặc biểu tượng khi không phân biệt được màu.

## Luồng chính

- Trang chủ đặt mốc, bán kính và thông báo ở đầu trang. Tiếp theo là tìm kiếm, loại phòng, bản đồ có số lượng và danh sách kết quả. Mỗi phòng xuất hiện một lần. Số cột thay đổi theo chiều rộng và cỡ chữ.
- Mỗi phòng có một thẻ trắng bao trọn ảnh và chữ. Trang chủ và Đã lưu dùng thẻ bo góc 19, đặt giá và diện tích ngay dưới ảnh, tiếp theo là tên phòng và khoảng cách. Kết quả tìm kiếm dùng thẻ bo góc 16 với ảnh bên trái khi đủ chỗ. Màn hình hẹp hoặc cỡ chữ lớn chuyển sang xếp dọc.
- Trang chi tiết gom ảnh, tên, giá, địa chỉ và diện tích vào thẻ đầu tiên. Các nhóm thông tin bên dưới có nền trắng riêng. Nhấn ảnh để xem toàn màn hình.
- Bộ lọc hiển thị số tin dự kiến. Chỉ **Áp dụng** mới thay đổi danh sách. Bản đồ gộp các ghim gần nhau và cho chọn phòng nếu trùng tọa độ.
- Năm mục chính gồm Trang chủ, Đã lưu, Đăng tin, Tin nhắn và Cá nhân. Khi màn hình hẹp hoặc chữ lớn, giữ biểu tượng và nhãn đọc màn hình. Vùng chạm của mỗi mục tối thiểu 48 × 48.
- Người đăng tạo tin qua bốn bước, lưu nháp và xem trước khi gửi. Tin liên kết đến nguồn ngoài chỉ hiển thị các thao tác được hỗ trợ. Tin trong ứng dụng cho phép nhắn tin, hẹn xem và gửi yêu cầu ở ghép khi phù hợp.

## Kiểm tra

Chạy `flutter analyze --no-pub` và `flutter test --no-pub`. Các bài kiểm tra trong `test/ui_breakpoint_audit_test.dart` duyệt màn hình nhỏ, ngang, rộng và chữ lớn. Kiểm tra thêm bàn phím, phóng to ảnh, tương tác bản đồ và thao tác quay lại trên thiết bị.
