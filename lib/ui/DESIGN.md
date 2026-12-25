# Giao diện di động Trọ Tốt

Đặc tả này áp dụng cho Flutter từ 25/12/2026, thay thế các ví dụ giao diện di động trong tài liệu thiết kế cũ ở thư mục gốc. Màn hình và thao tác quản trị nằm trong dashboard web. Khi đăng nhập trên điện thoại, mọi tài khoản dùng cùng các chức năng dành cho người tìm phòng và người đăng tin.

## Nhận diện và điều khiển

- Dùng [bộ điều khiển chung](kit.dart) trên Flutter Widgets và Cupertino. Giữ `uses-material-design: false`. Tránh các thành phần Material, màu theo hình nền và giao diện AOSP mặc định.
- Màu và kiểu chữ lấy từ [design_system.dart](design_system.dart). Biểu tượng mái nhà có dấu kiểm dùng chung nhận diện với dashboard.
- Dùng Be Vietnam Pro 400, 600 và 700. Tiêu đề trang 27, tiêu đề nhóm 20, tên phòng 16, giá 19, nội dung 15 và chữ phụ 13. Đơn vị tính theo điểm ảnh logic của Flutter.
- Lề ngang 20, cách nhóm 24. Bo góc ô nhập 13, nút 14, bảng thông tin 16, thanh điều hướng 34. Chừa 100 điểm ở cuối nội dung có thanh nổi, cộng phần an toàn của thiết bị.

| Vai trò | Màu |
| --- | --- |
| Nền trang | `#FAF9F6` |
| Bề mặt | `#FFFFFF` |
| Chữ chính, chữ phụ | `#182E2B`, `#596965` |
| Giá, nút chính, mục đang mở | `#C64229` |
| Vị trí và trạng thái tích cực | `#156353` trên `#DCF1E8` |
| Lựa chọn bộ lọc | `#FFE9DD` viền `#C64229` |
| Nền phụ, đường phân cách | `#F0F2EE`, `#DCE3DF` |

## Luồng chính

- Trang chủ đặt mốc, bán kính và thông báo ở đầu trang. Tiếp theo là tìm kiếm, loại phòng, bản đồ có số lượng và danh sách kết quả. Mỗi phòng xuất hiện một lần. Số cột thay đổi theo chiều rộng và cỡ chữ.
- Ảnh phòng từ dữ liệu tin đăng. Ở trang chủ, giá, diện tích, tiêu đề và khoảng cách nằm dưới ảnh. Kết quả tìm kiếm dùng ảnh nhỏ trên màn đủ rộng. Trang chi tiết có ảnh mở toàn màn hình, địa chỉ, chi phí, bản đồ và nguồn.
- Bộ lọc hiển thị số tin dự kiến. Chỉ **Áp dụng** mới thay đổi danh sách. Bản đồ gộp các ghim gần nhau và cho chọn phòng nếu trùng tọa độ.
- Năm mục chính gồm Trang chủ, Đã lưu, Đăng tin, Tin nhắn và Cá nhân. Khi màn hình hẹp hoặc chữ lớn, giữ biểu tượng và nhãn đọc màn hình. Vùng chạm của mỗi mục tối thiểu 48 × 48.
- Người đăng tạo tin qua bốn bước, lưu nháp và xem trước khi gửi. Tin liên kết đến nguồn ngoài chỉ hiển thị các thao tác được hỗ trợ. Tin trong ứng dụng cho phép nhắn tin, hẹn xem và gửi yêu cầu ở ghép khi phù hợp.

## Kiểm tra

Chạy `flutter analyze --no-pub` và `flutter test --no-pub`. Các bài kiểm tra trong `test/ui_breakpoint_audit_test.dart` duyệt màn hình nhỏ, ngang, rộng và chữ lớn. Kiểm tra thêm bàn phím, phóng to ảnh, tương tác bản đồ và thao tác quay lại trên thiết bị.
