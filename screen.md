# Đặc tả màn hình ứng dụng kết nối phòng trọ sinh viên

## 1. Mục tiêu và người dùng

Ứng dụng giúp sinh viên tìm phòng trọ, chủ trọ quảng cáo phòng và người đang thuê tìm bạn ở ghép. Trải nghiệm khám phá lấy cảm hứng từ giao diện khách hàng của GrabFood: chọn khu vực, tìm kiếm, lọc và xem các thẻ tin trực quan.

Một tài khoản có thể tìm phòng, đăng phòng cho thuê và đăng tin tìm người ở ghép.

**Bản đồ là chức năng bắt buộc theo yêu cầu giảng viên và được nhúng trực tiếp trên trang chủ.** Bản đồ phục vụ tìm phòng quanh trường, xem vị trí phòng, lọc theo khoảng cách và hỗ trợ chỉ đường.

## 2. Quy chuẩn giao diện và điều hướng

- Nền trắng `#FFFFFF`, màu vàng chính `#FFC928`.
- Vàng nhạt `#FFF7D6` cho nhãn và vùng thông tin nổi bật.
- Xám nhạt `#F5F5F5` cho ô tìm kiếm và nền phụ.
- Chữ chính `#222222`; nút vàng dùng chữ đen để dễ đọc.
- Thẻ tin có ảnh lớn, góc bo nhẹ; giá, đơn vị tính và vị trí dễ nhận biết.
- Không chỉ dùng màu để thể hiện trạng thái: luôn có chữ hoặc biểu tượng đi kèm.

Thanh điều hướng dưới cùng:

| Mục | Khi bấm |
| --- | --- |
| Trang chủ | Mở bản đồ và danh sách phòng |
| Đã lưu | Mở các tin đã lưu |
| Đăng tin | Chọn đăng phòng cho thuê hoặc tìm người ở ghép |
| Tin nhắn | Mở danh sách cuộc trò chuyện |
| Cá nhân | Mở hồ sơ, quản lý tin, lịch hẹn và cài đặt |

## 3. Chào, đăng nhập và đăng ký

### Nội dung

Logo, câu giới thiệu “Tìm phòng gần trường, tìm người cùng ở”, hình minh họa và các lựa chọn truy cập.

### Nút và hành vi

- **Đăng nhập:** nhập số điện thoại và mật khẩu để đăng nhập.
- **Đăng ký:** nhập tên, số điện thoại, mật khẩu; xác minh số điện thoại bằng OTP.
- **Quên mật khẩu:** xác minh số điện thoại và đặt mật khẩu mới.
- **Khám phá ngay:** xem trang chủ và chi tiết tin mà chưa cần đăng nhập.
- **Xác nhận OTP:** kiểm tra mã; mã sai hoặc hết hạn có thông báo rõ ràng.
- **Gửi lại mã:** gửi OTP mới sau thời gian chờ hiển thị trên màn hình.

Khách phải đăng nhập khi lưu tin, nhắn tin, hẹn xem, gửi yêu cầu ở ghép hoặc đăng tin. Sau đăng nhập, quay lại đúng nội dung đang thao tác; biểu mẫu hoặc hành động gửi vẫn cần người dùng xác nhận.

## 4. Thiết lập nhu cầu lần đầu

### Nội dung

Trường hoặc khu vực muốn ở, ngân sách mỗi tháng, nhu cầu thuê phòng hay ở ghép và ngày dự kiến chuyển vào.

### Nút và hành vi

- **Chọn trường:** mở danh sách trường có tìm kiếm.
- **Chọn ngân sách:** chọn mức có sẵn hoặc khoảng giá tùy chỉnh.
- **Xem phòng phù hợp:** lưu nhu cầu và mở trang chủ với điều kiện tương ứng.
- **Bỏ qua:** mở trang chủ với khu vực mặc định được ghi rõ, cho phép đổi sau.

## 5. Trang chủ có bản đồ nhúng

### Bố cục từ trên xuống

1. Khu vực hoặc trường đang chọn, kèm nút thông báo.
2. Thanh tìm kiếm: “Tìm theo trường, khu vực, tên đường…”.
3. Danh mục và bộ lọc nhanh: Phòng trọ, Ở ghép, Căn hộ mini, Ký túc xá tư nhân; giá, khoảng cách và tiện nghi.
4. Bản đồ tương tác, chiếm khoảng nửa vùng nội dung trên điện thoại.
5. Danh sách phòng thuộc khu vực và bộ lọc đang áp dụng.
6. Thanh điều hướng dưới cùng.

Bản đồ hiển thị trường hoặc vị trí làm mốc và các ghim giá phòng. Ví dụ: “2,5 triệu/phòng” hoặc “1,2 triệu/người”; thẻ xem nhanh luôn ghi đầy đủ đơn vị theo tháng. Ghim đang chọn dùng màu vàng nổi bật. Khi nhiều ghim gần nhau, gom thành cụm và hiển thị số lượng.

### Thẻ phòng

- Ảnh đại diện, tiêu đề và giá thuê.
- Đơn vị rõ ràng: phòng/tháng hoặc người/tháng.
- Khu vực, diện tích và khoảng cách tới mốc đang chọn.
- Tiện ích nổi bật, tình trạng và thời gian cập nhật.
- Nút trái tim để lưu.
- Nhãn “Được tài trợ” nếu là tin quảng cáo trả phí.

### Nút và hành vi

| Thao tác hoặc nút | Kết quả |
| --- | --- |
| Bấm khu vực | Mở chọn khu vực hoặc trường |
| Bấm thanh tìm kiếm | Mở tìm kiếm |
| Chọn danh mục hoặc bộ lọc | Cập nhật đồng thời ghim và danh sách |
| Bấm ghim giá | Hiện thẻ xem nhanh gồm ảnh, giá, diện tích và địa chỉ |
| Bấm cụm ghim | Phóng to để xem các phòng trong cụm |
| Bấm thẻ xem nhanh hoặc thẻ danh sách | Mở chi tiết tin |
| Kéo hoặc thu phóng bản đồ | Thay đổi vùng xem, hiện nút “Tìm ở khu vực này” |
| Tìm ở khu vực này | Áp dụng vùng bản đồ hiện tại và tải lại ghim cùng danh sách |
| Vị trí của tôi | Xin quyền vị trí khi cần và đưa bản đồ về vị trí hiện tại |
| Toàn màn hình | Mở bản đồ lớn, giữ vị trí, ghim đang chọn và bộ lọc |
| Trái tim | Lưu hoặc bỏ lưu tin, không mở chi tiết |
| Chuông | Mở thông báo |

Khi chỉ kéo bản đồ, kết quả chưa thay đổi cho tới khi bấm “Tìm ở khu vực này”. Màn hình cần chỉ rõ khi vùng đang xem khác vùng kết quả đã tải. Bộ lọc vẫn được giữ khi tìm ở vùng mới.

### Trạng thái cần xử lý

- Đang tải: hiện trạng thái tải cho bản đồ hoặc danh sách tương ứng.
- Không có phòng: cho phép mở rộng vùng hoặc xóa bộ lọc.
- Từ chối quyền vị trí: vẫn chọn trường, địa chỉ và dùng bản đồ thủ công.
- Không tải được bản đồ: hiện lỗi và nút thử lại; danh sách phòng đã tải vẫn có thể xem.

## 6. Chọn khu vực hoặc trường

### Nội dung

Ô tìm kiếm trường hoặc địa chỉ, vị trí đang chọn, trường phổ biến, khu vực gần đây và bán kính tìm kiếm.

### Nút và hành vi

- **Dùng vị trí hiện tại:** xin quyền, lấy vị trí để làm mốc.
- **Chọn gợi ý địa chỉ hoặc trường:** đặt mốc tại địa điểm đó.
- **Chọn bán kính:** 1 km, 3 km, 5 km hoặc tùy chỉnh.
- **Xác nhận:** cập nhật bản đồ và danh sách trên trang chủ.

Khoảng cách luôn ghi rõ tới trường hay vị trí hiện tại. Khoảng cách theo tọa độ phải ghi là khoảng cách đường thẳng, không trình bày như quãng đường di chuyển thực tế.

## 7. Tìm kiếm và kết quả

### Nội dung

Thanh tìm kiếm, lịch sử và gợi ý, số kết quả, bộ lọc đang áp dụng, nút sắp xếp, nút bản đồ và danh sách thẻ tin.

### Nút và hành vi

- **Tìm kiếm:** tìm theo trường, địa chỉ hoặc nội dung tin.
- **Bộ lọc:** mở bảng điều kiện.
- **Sắp xếp:** mới nhất, giá tăng dần, giá giảm dần hoặc gần nhất.
- **Bản đồ:** xem các kết quả hiện tại trên bản đồ toàn màn hình.
- **Xóa một điều kiện:** bỏ điều kiện đó rồi cập nhật kết quả.
- **Mở rộng bán kính / Xóa bộ lọc:** hỗ trợ khi không có kết quả.

Giá phòng và giá chỗ ở ghép có đơn vị khác nhau; giao diện phải giữ đơn vị rõ ràng khi hiển thị và sắp xếp.

## 8. Bảng bộ lọc

### Điều kiện

- Loại tin: cho thuê hoặc ở ghép.
- Giá theo đơn vị của loại tin; diện tích.
- Khoảng cách tới trường hoặc vị trí đã chọn.
- Tiện nghi: gác, máy lạnh, nội thất, bếp, chỗ để xe, nhà vệ sinh riêng.
- Quy định: giờ giấc tự do, nuôi thú cưng, không chung chủ.
- Ngày có thể chuyển vào.
- Tin ở ghép: số chỗ trống, giới tính phù hợp theo thông tin người đăng.

### Nút và hành vi

- **Áp dụng:** đóng bảng, cập nhật bản đồ và kết quả.
- **Đặt lại:** xóa các điều kiện trong bảng.
- **Đóng:** thoát mà chưa áp dụng thay đổi.

## 9. Bản đồ toàn màn hình

### Nội dung

Bản đồ lớn, ghim giá, mốc trường hoặc vị trí, bộ lọc và thẻ xem nhanh khi chọn phòng.

### Nút và hành vi

- **Bấm ghim hoặc cụm:** xem nhanh phòng hoặc phóng to cụm.
- **Bấm thẻ xem nhanh:** mở chi tiết.
- **Tìm ở khu vực này:** cập nhật kết quả theo vùng mới.
- **Vị trí của tôi:** đưa bản đồ về vị trí hiện tại nếu được cấp quyền.
- **Bộ lọc:** chỉnh điều kiện tìm kiếm.
- **Thu nhỏ / Quay lại:** về màn hình trước, giữ vị trí bản đồ và bộ lọc.

## 10. Chi tiết phòng cho thuê

### Nội dung

- Bộ ảnh hoặc video, tiêu đề, giá và tình trạng còn phòng.
- Địa chỉ, bản đồ nhỏ và khoảng cách tới trường đã chọn.
- Diện tích, số người tối đa và ngày có thể chuyển vào.
- Tiện nghi, mô tả và nội quy.
- Bảng chi phí: tiền phòng, điện, nước, internet, gửi xe, dịch vụ và tiền cọc.
- Hồ sơ người đăng, thông tin xác minh và thời gian cập nhật.

Chi phí thiếu phải ghi “Chưa cung cấp”, không hiểu là miễn phí. Tổng chi phí ước tính phải ghi số người và giả định sử dụng. Tiền cọc trình bày riêng với chi phí mỗi tháng.

### Nút và hành vi

- **Bấm ảnh:** xem toàn màn hình và vuốt qua ảnh khác.
- **Lưu:** thêm hoặc bỏ tin khỏi danh sách đã lưu.
- **Chia sẻ:** chia sẻ liên kết tin.
- **Bấm bản đồ:** mở vị trí phòng trên bản đồ lớn.
- **Xem đường đi:** mở ứng dụng bản đồ với đích đến là phòng.
- **Hồ sơ người đăng:** xem hồ sơ công khai và các tin khác.
- **Báo cáo và Phản ánh môi trường:** gửi phản ánh thực tế về môi trường sống (an ninh, ngập nước, tiếng ồn...) hoặc báo cáo vi phạm.
- **Gọi điện:** mở trình gọi; chỉ hiện nếu người đăng công khai số điện thoại.

Thanh cố định phía dưới có **Nhắn tin** và **Hẹn xem phòng**. Nhắn tin mở cuộc trò chuyện kèm thẻ phòng; hẹn xem mở biểu mẫu lịch hẹn.

Tin hết phòng có nhãn rõ ràng và không nhận lịch hẹn mới.

## 11. Chi tiết tin ở ghép

### Nội dung

Thông tin và bản đồ tương tự chi tiết phòng, bổ sung:

- Giá mỗi người mỗi tháng, cọc và cách chia các khoản chi phí.
- Số người đang ở và số chỗ cần tìm thêm.
- Ngày chuyển vào; chỗ ngủ riêng hay chung.
- Giới thiệu người đang ở và mong muốn với bạn cùng phòng.
- Nếp sinh hoạt: giờ ngủ, hút thuốc, thú cưng, nấu ăn và khách đến chơi.

### Nút và hành vi

- **Nhắn tin làm quen:** mở chat kèm tin ở ghép.
- **Gửi yêu cầu ở ghép:** nhập giới thiệu, ngày chuyển vào, kiểm tra và gửi.
- **Hẹn xem phòng:** mở biểu mẫu lịch hẹn.
- **Lưu / Chia sẻ / Báo cáo / Xem đường đi:** tương tự tin cho thuê.

Yêu cầu có trạng thái: Đang chờ, Được đồng ý, Bị từ chối hoặc Đã rút. Được đồng ý chỉ là đồng ý trao đổi tiếp, chưa phải xác nhận thuê. Tin đã đủ người ngừng nhận yêu cầu mới.

## 12. Đặt lịch xem phòng

### Nội dung

Thẻ phòng, địa điểm gặp, ngày giờ, thông tin liên hệ và ghi chú.

### Nút và hành vi

- **Chọn ngày giờ:** chọn khung giờ người đăng đã mở.
- **Đề xuất thời gian:** dùng khi chưa có khung giờ phù hợp hoặc người đăng chưa thiết lập lịch.
- **Gửi yêu cầu:** tạo lịch Chờ xác nhận và thông báo cho người đăng.
- **Đổi lịch:** gửi đề xuất giờ mới để bên còn lại xác nhận; hiển thị rõ lịch hiện tại và đề xuất đang chờ.
- **Hủy lịch:** xác nhận hủy và thông báo cho bên còn lại.

Trạng thái: Chờ xác nhận → Đã xác nhận → Đã hoàn thành; hoặc Bị từ chối / Đã hủy. Chỉ báo đặt lịch thành công sau khi người đăng xác nhận. Khung giờ không còn khả dụng phải được thông báo để chọn lại.

## 13. Tin nhắn

### Danh sách trò chuyện

Ảnh đại diện, tên, tin gần nhất, thời gian và số tin chưa đọc. Bấm một dòng để mở cuộc trò chuyện.

### Cuộc trò chuyện

Thẻ tin liên quan, nội dung chat, ô nhập, nút gửi, gửi ảnh và hẹn xem phòng.

- **Gửi:** gửi nội dung đã nhập; báo trạng thái thất bại và cho thử lại nếu mất mạng.
- **Gửi ảnh:** chọn ảnh và xác nhận gửi.
- **Câu hỏi nhanh:** điền sẵn “Phòng còn không?”, “Chi phí mỗi tháng bao nhiêu?” hoặc “Mình muốn xem phòng” để người dùng kiểm tra rồi gửi.
- **Bấm thẻ phòng:** mở chi tiết tin.
- **Hẹn xem:** mở biểu mẫu lịch hẹn.
- **Menu:** chặn người dùng hoặc báo cáo.

## 14. Đã lưu

### Nội dung

Hai tab Phòng cho thuê và Ở ghép; mỗi thẻ hiển thị tình trạng mới nhất.

### Nút và hành vi

- **Bấm thẻ:** mở chi tiết.
- **Trái tim:** bỏ lưu.
- **Tìm phòng ngay:** về trang chủ khi danh sách trống.

Tin hết phòng vẫn có thể được lưu nhưng hiển thị nhãn “Đã hết phòng”. Tin bị gỡ hiển thị trạng thái không còn khả dụng và cho phép bỏ lưu.

## 15. Đăng tin

Bấm Đăng tin để chọn “Tôi có phòng cho thuê” hoặc “Tôi cần tìm người ở ghép”.

### Bốn bước nhập thông tin

| Bước | Nội dung |
| --- | --- |
| 1. Thông tin cơ bản | Tiêu đề, loại phòng, địa chỉ, tọa độ trên bản đồ và diện tích |
| 2. Giá và điều kiện | Giá, cọc, chi phí phụ, tiện nghi, nội quy và ngày còn trống |
| 3. Ảnh và mô tả | Tải ảnh, chọn ảnh bìa, mô tả; bổ sung người đang ở và người muốn tìm nếu là ở ghép |
| 4. Liên hệ và xem trước | Liên hệ, công khai số điện thoại hay không, khung giờ xem phòng và bản xem trước |

### Chọn vị trí phòng bằng bản đồ — bắt buộc

- Nhập địa chỉ để tìm vị trí gợi ý.
- Bản đồ hiển thị ghim; người đăng có thể kéo ghim hoặc chạm để đặt đúng vị trí.
- **Dùng vị trí hiện tại:** hỗ trợ đặt ghim nếu người đăng đang ở phòng, cần quyền vị trí.
- **Xác nhận vị trí:** lưu tọa độ cùng địa chỉ; nếu địa chỉ gợi ý chưa chính xác, người đăng chỉnh lại.
- Tin phải có vị trí hợp lệ trước khi gửi duyệt để hiển thị được trên bản đồ trang chủ.

### Nút và hành vi

- **Tiếp tục:** kiểm tra dữ liệu bắt buộc trước khi sang bước sau.
- **Quay lại:** giữ dữ liệu và về bước trước.
- **Lưu nháp:** lưu để tiếp tục sau.
- **Thêm ảnh / Xóa ảnh / Chọn ảnh bìa:** quản lý ảnh của tin.
- **Xem trước:** xem giao diện tin như người tìm phòng.
- **Gửi duyệt:** gửi tin và chuyển sang Chờ duyệt.

Tin cho thuê ghi giá theo phòng/tháng; tin ở ghép ghi theo người/tháng, số chỗ cần tìm và cách chia chi phí. Khi thoát biểu mẫu có dữ liệu chưa lưu, cho chọn tiếp tục nhập, lưu nháp hoặc bỏ thay đổi.

## 16. Quản lý tin đăng

### Nội dung

Số tin đang hiển thị, lượt xem, lượt lưu, lượt liên hệ. Các nhóm: Đang hiển thị, Chờ duyệt, Bản nháp, Tạm ẩn, Đã đóng và Cần chỉnh sửa.

### Nút và hành vi

- **Xem tin:** mở trang chi tiết.
- **Chỉnh sửa:** mở biểu mẫu có dữ liệu hiện tại; nội dung thay đổi cần được duyệt trước khi công khai.
- **Tạm ẩn:** ngừng xuất hiện trong tìm kiếm và bản đồ.
- **Hiển thị lại:** khôi phục tin đã duyệt, còn chỗ; tin thay đổi nội dung cần được duyệt lại.
- **Đánh dấu hết phòng / Đã đủ người:** đóng nhận yêu cầu mới.
- **Đăng lại:** cập nhật tình trạng còn chỗ và gửi duyệt lại.
- **Xem yêu cầu:** mở lịch hẹn hoặc yêu cầu ở ghép liên quan.
- **Xem lý do cần sửa:** đọc phản hồi duyệt tin và sửa để gửi lại.

Khi đóng tin, các lịch đã xác nhận vẫn được hiển thị để hai bên chủ động xử lý, không tự động biến mất.

## 17. Quản lý lịch hẹn và yêu cầu ở ghép

### Nội dung

Hai nhóm Tôi đã gửi và Tôi nhận được, lọc theo trạng thái. Mỗi mục có tin liên quan, người liên hệ, ngày giờ và trạng thái.

### Lịch hẹn

- **Đồng ý:** xác nhận lịch, thông báo cho người gửi.
- **Đề xuất giờ khác:** gửi thời gian mới chờ bên còn lại xác nhận.
- **Từ chối:** đóng yêu cầu và thông báo kết quả.
- **Xem chi tiết:** xem địa điểm, ghi chú và các thao tác phù hợp với trạng thái.
- **Nhắn tin:** mở cuộc trò chuyện liên quan.
- **Đánh dấu hoàn thành:** ghi nhận buổi xem đã diễn ra.

### Yêu cầu ở ghép

- **Xem hồ sơ:** mở hồ sơ công khai và lời giới thiệu.
- **Đồng ý trao đổi:** cập nhật trạng thái và mở chat.
- **Từ chối:** thông báo kết quả cho người gửi.
- **Rút yêu cầu:** người gửi hủy yêu cầu khi không còn nhu cầu.

## 18. Thông báo

### Nội dung

Tin đăng được duyệt hoặc cần sửa; yêu cầu xem phòng; lịch được xác nhận, thay đổi hoặc hủy; nhắc lịch; yêu cầu ở ghép và phản hồi; tin đã lưu thay đổi giá hoặc tình trạng.

### Nút và hành vi

- **Bấm thông báo:** mở đúng tin, lịch hẹn hoặc yêu cầu liên quan.
- **Đánh dấu đã đọc tất cả:** xóa trạng thái chưa đọc.
- Nếu nội dung đã bị gỡ, thông báo rõ và cho quay lại.

## 19. Cá nhân và hồ sơ công khai

### Cá nhân

Ảnh đại diện, tên, liên hệ và các mục:

- **Sửa hồ sơ:** cập nhật tên, ảnh, trường và giới thiệu.
- **Nhu cầu tìm phòng:** chỉnh khu vực, ngân sách và ngày chuyển vào.
- **Tin đã đăng:** mở quản lý tin.
- **Lịch hẹn của tôi:** mở danh sách lịch hẹn.
- **Yêu cầu ở ghép:** mở các yêu cầu đã gửi và nhận.
- **Xác minh tài khoản:** xem tình trạng và thực hiện các bước xác minh được hỗ trợ.
- **Cài đặt thông báo:** bật hoặc tắt từng loại thông báo.
- **Quyền riêng tư:** chọn thông tin công khai.
- **Phản ánh của tôi:** theo dõi tiến độ các phản ánh môi trường sống và báo cáo vi phạm.
- **Trợ giúp:** xem hướng dẫn và gửi yêu cầu hỗ trợ.
- **Đăng xuất:** kết thúc phiên và trở về chế độ khách.

### Hồ sơ công khai của người đăng

Hiển thị thông tin được phép công khai, ngày tham gia, loại xác minh đã hoàn thành và các tin còn hoạt động. Bấm tin để xem chi tiết; bấm Nhắn tin để liên hệ.

Nhãn phải ghi chính xác như “Đã xác minh số điện thoại” hoặc “Đã xác minh danh tính”. Không dùng nhãn khiến người xem hiểu nhầm rằng chất lượng phòng đã được kiểm chứng thực tế.

## 20. Phản ánh môi trường sống sinh viên

### Mục tiêu

Cho phép sinh viên đã hoặc đang ở, hoặc khảo sát thực tế gửi phản hồi khách quan về môi trường sống quanh khu trọ. Giúp cộng đồng sinh viên cảnh giác trước khi thuê và cung cấp dữ liệu cho ban quản trị kiểm duyệt gán nhãn cảnh báo trên bản đồ và chi tiết phòng.

### Bố cục giao diện từ trên xuống

1. **Thanh tiêu đề:** Nút quay lại, tiêu đề “Phản ánh môi trường sống”, nút xem “Quy định phản ánh”.
2. **Thẻ khu trọ/phòng trọ:** Tên phòng trọ, địa chỉ khu vực, ghim vị trí bản đồ mốc.
3. **Nhóm vấn đề (chọn 1 hoặc nhiều):**
   - *An ninh - trật tự:* trộm cắp vặt, an toàn ban đêm, thiếu camera/khóa an toàn, tệ nạn.
   - *Ngập úng - triều cường:* ngập ngõ/đường khi mưa lớn, nước tràn vào sân/phòng.
   - *Vệ sinh - môi trường:* bãi rác tự phát, cống rãnh bốc mùi, ô nhiễm xung quanh.
   - *Tiếng ồn - cư dân:* karaoke, nhậu nhẹt khuya, tiếng ồn công trường/quán bar, hàng xóm phức tạp.
   - *Hạ tầng - tiện ích:* điện chập chờn, cúp nước thường xuyên, nước yếu/nhiễm phèn, mạng internet kém.
   - *Minh bạch chi phí - chủ trọ:* tăng giá bất thường, tính phụ phí sai thỏa thuận, chậm/khó hoàn tiền cọc.
4. **Mức độ ảnh hưởng (chọn 1):**
   - *Cảnh báo nhẹ:* ảnh hưởng ít, mang tính nhắc nhở lưu ý.
   - *Đáng lưu ý:* ảnh hưởng thường xuyên đến sinh hoạt học tập.
   - *Nghiêm trọng:* nguy hiểm an ninh, không thể sinh hoạt bình thường.
5. **Thời gian ghi nhận:** Tùy chọn thời điểm xảy ra (VD: mùa mưa, ban đêm sau 23h, liên tục hàng ngày).
6. **Mô tả chi tiết:** Ô nhập nội dung cụ thể (tối thiểu 20 ký tự, tối đa 500 ký tự).
7. **Đính kèm bằng chứng:** Tải ảnh hoặc video thực tế (tối đa 5 tệp: ảnh ngập lụt, rác, hóa đơn, âm thanh tiếng ồn).
8. **Tùy chọn danh tính:**
   - *Công khai tên tài khoản sinh viên.*
   - *Ẩn danh với cộng đồng:* người xem chỉ thấy nhãn “Sinh viên xác thực”, ID tài khoản vẫn lưu ở hệ thống quản trị để chống vu khống.
9. **Nút gửi:** Nút “Gửi phản ánh” cố định phía dưới.

### Các bước thực hiện chi tiết

1. **Bước 1 - Mở màn hình phản ánh:**
   - Từ **Chi tiết phòng trọ:** bấm nút “Báo cáo và Phản ánh môi trường” dưới mục thông tin chủ trọ.
   - Từ **Bản đồ:** bấm vào ghim khu vực/phòng trọ → bấm biểu tượng phản ánh môi trường.
   - Từ **Cá nhân:** chọn “Gửi phản ánh môi trường mới” và chọn phòng/địa chỉ liên quan.
2. **Bước 2 - Chọn nhóm vấn đề:** Người dùng tích chọn ít nhất 1 nhóm vấn đề (An ninh, Ngập nước, Vệ sinh, Tiếng ồn, Hạ tầng, Chủ trọ).
3. **Bước 3 - Đánh giá mức độ:** Chọn mức độ ảnh hưởng (Cảnh báo nhẹ / Đáng lưu ý / Nghiêm trọng).
4. **Bước 4 - Nhập mô tả và thời gian:** Nhập nội dung diễn giải thực tế sự việc và khung thời gian thường xảy ra.
5. **Bước 5 - Tải minh chứng (tùy chọn nhưng khuyến khích):** Tải ảnh chụp hoặc video hiện trường để tăng độ tin cậy khi quản trị viên duyệt.
6. **Bước 6 - Chọn hiển thị danh tính:** Chọn công khai tên hoặc gửi ẩn danh với cộng đồng.
7. **Bước 7 - Kiểm tra và bấm Gửi:**
   - Kiểm tra các trường bắt buộc (nhóm vấn đề, mô tả >= 20 ký tự, đăng nhập tài khoản).
   - Nút gửi vô hiệu hóa kèm vòng xoay lúc xử lý để chống bấm đúp.
8. **Bước 8 - Tiếp nhận và theo dõi kết quả:**
   - Ứng dụng thông báo tiếp nhận thành công, chuyển phản ánh về trạng thái “Chờ kiểm duyệt”.
   - Sinh viên theo dõi tiến độ tại màn hình **Cá nhân > Phản ánh của tôi** với các trạng thái: *Chờ duyệt* → *Đã duyệt & Ghi nhận* / *Yêu cầu thêm bằng chứng* / *Từ chối (kèm lý do)*.
   - Phản ánh đã duyệt sẽ hiển thị công khai ở tab “Môi trường sống” trong Chi tiết phòng và gắn biểu tượng cảnh báo tương ứng trên Bản đồ.

## 21. Trang quản trị

Nên xây dựng giao diện web riêng cho người vận hành.

| Màn hình | Nội dung và thao tác |
| --- | --- |
| Duyệt tin | Xem ảnh, chi phí, vị trí bản đồ và nội dung; Duyệt hoặc Yêu cầu sửa kèm lý do |
| Xử lý báo cáo & phản ánh | Xem phản ánh môi trường và tố cáo vi phạm; Duyệt gắn nhãn cảnh báo lên tin/bản đồ, Yêu cầu xác minh thêm, hoặc Bác bỏ |
| Quản lý tài khoản | Xem vi phạm; Cảnh báo, Khóa hoặc Mở khóa |
| Quản lý danh mục | Thêm, sửa loại phòng, tiện nghi, tiêu chí môi trường sống và trường học cùng tọa độ |
| Thống kê | Xem số tin, người dùng, lượt liên hệ, phản ánh môi trường và lịch hẹn |

## 22. Quy tắc chung

- Danh sách và bản đồ phải dùng cùng điều kiện tìm kiếm; chỉ công khai tin đã duyệt, đang hiển thị và còn chỗ.
- Giữ bộ lọc và vị trí cuộn khi quay lại từ chi tiết.
- Các màn hình có dữ liệu cần trạng thái đang tải, trống, lỗi và thử lại.
- Nút gửi bị vô hiệu hóa trong lúc xử lý để tránh gửi trùng.
- Hành động đóng tin, hủy lịch hoặc bỏ dữ liệu đang nhập cần xác nhận rõ nội dung.
- Quyền vị trí chỉ được hỏi khi dùng tính năng cần vị trí hiện tại; từ chối quyền vẫn dùng được địa chỉ thủ công.
- Không tự động gửi tin nhắn, yêu cầu ở ghép hoặc lịch hẹn chỉ vì người dùng vừa đăng nhập.

## 23. Phạm vi triển khai và ghi nhớ

### Chức năng cốt lõi

Đăng nhập, bản đồ nhúng trang chủ, tìm kiếm và bộ lọc, chi tiết chi phí, lưu tin, đăng tin có ghim tọa độ, nhắn tin, lịch xem phòng, yêu cầu ở ghép, phản ánh môi trường sống và quản trị duyệt tin/báo cáo.

### Có thể bổ sung sau

Quảng bá tin trả phí: chọn gói, xem giá và thời hạn, xác nhận rồi thanh toán. Tin quảng bá vẫn phải được duyệt và có nhãn “Được tài trợ”. Đặt cọc và hợp đồng trực tuyến chưa thuộc phạm vi bản đầu.

### Quy ước thực hiện

Theo `Quy_Tac.md`, tách code giao diện khỏi phần xử lý chức năng và dữ liệu. Các chức năng bản đồ, tìm kiếm, đăng tin, chat, lịch hẹn và phản ánh môi trường được tổ chức riêng để dễ đọc và bảo trì.

Tài liệu này ghi nhận thiết kế đã thống nhất: nền trắng, màu vàng, trải nghiệm tìm phòng lấy cảm hứng từ GrabFood và bắt buộc dùng bản đồ ngay trên trang chủ. Đây là đặc tả chức năng, chưa phải xác nhận các chức năng đã được lập trình.
