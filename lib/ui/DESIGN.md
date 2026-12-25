# Giao diện di động Trọ Tốt

Đặc tả này áp dụng cho Flutter từ 25/12/2026, thay thế các ví dụ giao diện di động trong tài liệu thiết kế cũ ở thư mục gốc. Màn hình và thao tác quản trị nằm trong dashboard web. Khi đăng nhập trên điện thoại, mọi tài khoản dùng cùng các chức năng dành cho người tìm phòng và người đăng tin.

## Nhận diện và điều khiển

- Dùng [bộ điều khiển chung](kit.dart) trên Flutter Widgets và Cupertino. Giữ `uses-material-design: false`. Tránh các thành phần Material, màu theo hình nền và giao diện AOSP mặc định.
- Màu và kiểu chữ lấy từ [design_system.dart](design_system.dart). Đầu trang dùng nền bạc hà nhạt với biểu tượng mái nhà xanh petrol và dấu kiểm trắng.
- Dùng Be Vietnam Pro 400, 600 và 700. Tiêu đề trang 27, tiêu đề nhóm 20, tên phòng 17, giá 22, nội dung 15 và chữ phụ 13–14. Thẻ nhỏ dùng tên phòng 15,5 và giá 17. Đơn vị tính theo điểm ảnh logic của Flutter.
- Lề ngang 16 cho danh sách phòng, 20 cho biểu mẫu, cách nhóm 24. Bo góc ô nhập 15, nút và bảng thông tin 16, thanh điều hướng 26. Chừa 100 điểm ở cuối nội dung có thanh nổi, cộng phần an toàn của thiết bị.

| Vai trò | Màu |
| --- | --- |
| Nền trang | `#F3F7F9` |
| Bề mặt | `#FFFFFF` |
| Chữ chính, chữ phụ | `#12252D`, `#506470` |
| Đầu trang chủ và đăng nhập | `#E3F8F3` |
| Giá, nút chính, lựa chọn trong bộ lọc | `#006B70` |
| Mục điều hướng đang chọn | `#005D58` trên `#DCF5EC` |
| Nền phụ, đường phân cách, viền ô nhập | `#EEF3F6`, `#D6E2E8`, `#778F9B` |
| Phòng đã lưu | Tim đặc `#C33255` |
| Chờ xác nhận, đã xác nhận, lỗi | `#89500F`, `#146643`, `#B1263F` kèm nhãn trạng thái |

Kiểm tra tương phản chữ và viền bằng `test/mobile_palette_test.dart`. Luôn đọc được trạng thái từ nhãn, hình dạng hoặc biểu tượng khi không phân biệt được màu.

## Luồng chính

- Trang chủ đặt vị trí, bán kính, bản đồ và thông báo ở đầu trang. Ô tìm kiếm có sẵn nút mở bộ lọc. Dãy biểu tượng loại phòng cuộn ngang khi không đủ chỗ. Số phòng nằm cạnh tiêu đề kết quả. Mỗi phòng xuất hiện một lần. Số cột thay đổi theo chiều rộng và cỡ chữ.
- Mỗi phòng có một thẻ trắng bao trọn ảnh và chữ. Trang chủ và Đã lưu dùng thẻ bo góc 16, đặt giá và diện tích ngay dưới ảnh, tiếp theo là tên phòng, loại phòng, khu vực và khoảng cách. Đơn vị tính tiền dùng cỡ chữ nhỏ hơn giá. Kết quả tìm kiếm dùng thẻ bo góc 16 với ảnh bên trái khi đủ chỗ. Màn hình hẹp hoặc cỡ chữ lớn chuyển sang xếp dọc.
- Trang chi tiết gom ảnh, tên, giá, địa chỉ và diện tích vào thẻ đầu tiên. Các nhóm thông tin bên dưới có nền trắng riêng. Khi có nhiều ảnh, vuốt ngang để chọn ảnh ngay trên thẻ. Chạm ảnh để mở chi tiết và chạm lần nữa để xem toàn màn hình. Cả hai lần đều mở đúng ảnh vừa chọn.
- Màn chọn khu vực đặt tìm kiếm và hai cách lấy vị trí ở trên cùng. Bản đồ, địa chỉ và bán kính nằm trong một thẻ. Nút **Xác nhận khu vực** hiển thị số phòng theo mốc dự kiến và bộ lọc hiện tại. Khi đang nhập từ khóa, chọn một kết quả hoặc xóa từ khóa để trở về thẻ. Quay lại trước khi xác nhận giữ nguyên mốc cũ.
- Bộ lọc hiển thị số tin dự kiến. Chỉ **Áp dụng** mới thay đổi danh sách. Bản đồ gộp các ghim gần nhau và cho chọn phòng nếu trùng tọa độ.
- Năm mục chính gồm Trang chủ, Đã lưu, Đăng tin, Tin nhắn và Cá nhân. Khi màn hình hẹp hoặc chữ lớn, giữ biểu tượng và nhãn đọc màn hình. Vùng chạm của mỗi mục tối thiểu 48 × 48.
- Thẻ Cá nhân đặt ảnh đại diện trên mép ảnh bìa, kèm nút Sửa hồ sơ khi có thể chỉnh sửa. Khi chưa có ảnh hoặc ảnh lỗi, hiển thị chữ cái đầu của họ và tên. Tên dài tự xuống dòng.
- Màn đăng tin và bộ lọc dùng chung lưới tiện nghi. Các ô có cùng kích thước, cách nhau 10 điểm theo cả hai chiều. Lưới có tối đa ba cột và giảm số cột khi tăng cỡ chữ. Ô đã chọn có dấu tích và viền xanh.
- Người đăng tạo tin qua bốn bước, lưu nháp và xem trước khi gửi. Tin liên kết đến nguồn ngoài chỉ hiển thị các thao tác được hỗ trợ. Tin trong ứng dụng cho phép nhắn tin, hẹn xem và gửi yêu cầu ở ghép khi phù hợp.

## Kiểm tra

Chạy `flutter analyze --no-pub` và `flutter test --no-pub`. Các bài kiểm tra trong `test/ui_breakpoint_audit_test.dart` duyệt màn hình nhỏ, ngang, rộng và chữ lớn. Kiểm tra thêm bàn phím, phóng to ảnh, tương tác bản đồ và thao tác quay lại trên thiết bị.
