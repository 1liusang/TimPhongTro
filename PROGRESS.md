# Tiến độ triển khai Trọ Tốt

## Ứng dụng di động cho người thuê và người đăng tin

Từ 25/12/2026, toàn bộ thao tác quản trị chuyển sang [dashboard](http://localhost:8080). Các mục lịch sử bên dưới về quản trị trong Flutter mô tả phiên bản cũ. Mã di động không có màn hình hoặc API quản trị, kể cả khi người dùng có quyền quản trị trên web.

Trang chủ dùng một danh sách ảnh phòng thật, tìm tiếng Việt có hoặc không có dấu, xem trước số kết quả của bộ lọc và mở bản đồ theo vùng. Hệ thống điều khiển riêng sử dụng Flutter Widgets và Cupertino. Xem [hướng dẫn ứng dụng](README.md#ứng-dụng-di-động).

## Dashboard quản trị trong Docker

[Bảng quản trị](http://localhost:8080) dùng chung API và dữ liệu với ứng dụng di động. Quản trị viên có thể tạo tin, duyệt hàng loạt, xử lý tài khoản và phản ánh, cập nhật danh mục, quản lý lịch nhập Chợ Tốt, tra nhật ký và xuất CSV. Xem [hướng dẫn từng mục](README.md#dùng-dashboard). Phần này cập nhật các ghi chú lịch sử bên dưới về phạm vi quản trị trên Flutter.

## Khu vực mặc định Đà Lạt

- Đồng bộ mốc tìm phòng, bản đồ nhúng/toàn màn hình và bản đồ chọn vị trí mặc định tại Đà Lạt, Lâm Đồng (`11.9440, 108.4350`). Trang chủ của bản chạy thật mặc định tìm trong bán kính 3 km.
- Nút bỏ qua thiết lập nhu cầu ghi Đà Lạt; gợi ý trường mặc định là Đại học Đà Lạt. Các dữ liệu mẫu trong mã dùng vị trí minh họa ở Đà Lạt.
- Dùng chung hằng tọa độ cho mốc tìm phòng và bản đồ, tránh lệch nhãn/ghim. Lọc khoảng cách dùng giá trị chưa làm tròn trước khi so bán kính.
- Đã sao lưu SQLite và kiểm tra nhu cầu có mốc mặc định Bình Thạnh cũ để chuyển sang Đà Lạt; dữ liệu hiện không có nhu cầu loại này cần chuyển. Không thay đổi tọa độ/địa chỉ tin người dùng đã đăng. GPS máy ảo cũng đặt tại mốc Đà Lạt để thử định vị.
- Mục này thay thế các ghi chú lịch sử bên dưới về Bình Thạnh là mốc mặc định.

## Danh mục dùng chung và thống kê quản trị (cập nhật mới nhất)

- Cá nhân → Quản trị • Danh mục: thêm/sửa/ngừng dùng loại phòng, tiện nghi, tiêu chí môi trường và trường học; chỉnh tên, mô tả, thứ tự hiển thị. Trường học bắt buộc có địa chỉ và tọa độ, nhập trực tiếp hoặc ghim trên bản đồ. Chưa thêm trường giả hoặc tọa độ suy đoán vào dữ liệu chính.
- Mỗi mục có giá trị lưu trữ ổn định, nên đổi tên hiển thị không làm hỏng bộ lọc hoặc sửa dữ liệu tin cũ. Ngừng dùng là ẩn khỏi lựa chọn mới, không xóa dữ liệu. Tin/phản ánh đã sử dụng mục trước thời điểm ngừng dùng được giữ và có thể tiếp tục chỉnh sửa; tạo nháp mới sau khi ngừng dùng không bỏ qua được kiểm tra khi gửi duyệt.
- Danh mục được lấy từ backend và dùng trong bộ chọn loại phòng, tiện nghi đăng tin/bộ lọc, danh mục trang chủ, chọn trường và nhóm vấn đề phản ánh. Các nhãn trong chi tiết/xem trước được tra theo danh mục hiện tại. Giữ các giá trị cơ bản khi chưa tải được và có nút tải lại ở các biểu mẫu liên quan.
- Backend kiểm tra quyền quản trị, tên trùng, tọa độ, phiên bản sửa và mã gửi lại. Không cho ngừng dùng mục cuối cùng của nhóm loại phòng hoặc nhóm tiêu chí môi trường. Ghi lịch sử thay đổi; không có thao tác xóa cứng danh mục.
- Cá nhân → Quản trị • Thống kê: số tài khoản/đang hoạt động/bị khóa/quản trị viên, tổng tin và tin đang công khai, cuộc trò chuyện/tin nhắn, lịch hẹn, yêu cầu ở ghép, phản ánh, báo cáo chat và lượt lưu hiện tại. Có phân bố trạng thái tin/lịch hẹn/phản ánh.
- Hoạt động theo 7/30/90 ngày và biểu đồ chọn Đăng ký/Tin nhắn/Lịch hẹn/Phản ánh, có cả ngày không phát sinh. Ngày tính theo UTC và theo thời điểm tạo; tài khoản thiếu ngày tham gia vẫn nằm trong tổng nhưng không được gán ngày giả vào biểu đồ.
- Số cuộc trò chuyện được định nghĩa theo từng tin/cặp tài khoản, không bao gồm cuộc gọi điện thoại. Lượt lưu là số tin hiện được lưu, không phải tổng lịch sử bấm lưu. Tin đã duyệt của tài khoản bị khóa không bị tính là đang công khai.
- Thống kê chỉ trả số liệu tổng hợp, không trả số điện thoại, nội dung chat hoặc minh chứng riêng. Phản hồi quản trị từ phiên cũ không khôi phục dữ liệu sau khi đổi tài khoản.
- Kiểm tra: 84 kiểm thử Flutter đã qua (kiểm thử mở ghim vị trí được chạy lại với cuộn danh sách và dữ liệu danh mục hợp lệ); 74 kiểm thử backend đạt toàn bộ; build Android debug thành công.
- Chưa đo lượt gọi điện thoại, lịch sử bấm lưu hoặc lượt xem tin.

## Quản trị tài khoản và lịch sử xử lý (cập nhật mới nhất)

- Cá nhân → Quản trị • Tài khoản: tìm theo tên/số điện thoại, lọc Đang hoạt động/Đang bị khóa, tải thêm danh sách, xem ngày tham gia có dữ liệu thật, số tin và lịch sử xử lý. Chỉ quản trị viên được gọi API; không trả mật khẩu, hash, token, ảnh riêng hoặc cài đặt riêng.
- Quản trị gửi cảnh báo, khóa hoặc mở khóa tài khoản thường; lý do bắt buộc, xem lại và xác nhận trước khi gửi. Có kiểm tra phiên bản, mã gửi lại chống tạo trùng và lưu người xử lý/thời điểm/quyết định. Không tự xử lý tài khoản của mình hoặc tài khoản quản trị viên, không cấp quyền qua API.
- Khóa thu hồi các phiên đăng nhập hiện có, chặn đăng nhập mới và tạm ngừng công khai tin/hồ sơ/giờ xem phòng; danh sách đã lưu hiển thị tin không còn khả dụng. Không xóa hoặc đổi trạng thái tin nháp/đã duyệt/ẩn/đóng. Mở khóa chỉ phục hồi tin đủ điều kiện công khai trước đó và yêu cầu đăng nhập lại; token cũ không sống lại.
- Chat và lịch hẹn cũ được giữ. Tài khoản còn hoạt động vẫn đọc lịch sử, hủy/từ chối lịch khi cần; không gửi liên hệ hoặc xác nhận yêu cầu mới với tài khoản đang bị khóa. Đổi mật khẩu không bỏ qua lệnh khóa.
- Cá nhân → Tình trạng tài khoản: xem cảnh báo và các quyết định liên quan tới chính mình. Thông báo quản trị tài khoản được lưu riêng, không bị tắt bởi các lựa chọn thông báo nghiệp vụ; bấm thông báo mở lịch sử của chính tài khoản. Khi phiên bị khóa, ứng dụng xóa phiên và giữ lý do do máy chủ trả về.
- Chi tiết báo cáo hội thoại trong chế độ quản trị có nút mở đúng tài khoản được báo cáo để xử lý. Mã tài khoản này chỉ được bổ sung vào dữ liệu quản trị; màn báo cáo thường không nhận trường đó.
- CLI cấp quyền quản trị yêu cầu mở khóa tài khoản trước, tránh tạo quản trị viên bị khóa mà màn quản trị không thể xử lý.
- Kiểm tra: 79 kiểm thử Flutter đạt, 67 kiểm thử backend toàn bộ đạt; bổ sung và chạy lại 8 kiểm thử quản trị tài khoản gồm CLI, tổng hiện tại 68 kiểm thử backend đã qua. Phân tích mã không có vấn đề, build Android debug thành công. Kiểm thử dùng SQLite riêng, không khóa/cảnh báo tài khoản trong dữ liệu chính.
- Giới hạn: quản trị vẫn nằm trong Flutter; chưa có web quản trị riêng, thời hạn khóa tự động hoặc quy trình khiếu nại/hỗ trợ trực tuyến.

## Ảnh đại diện, hồ sơ người đăng và quyền riêng tư (cập nhật mới nhất)

- Cá nhân → Sửa hồ sơ công khai: chọn ảnh JPEG/PNG, xem trước, thay hoặc xóa ảnh rồi lưu cùng tên/trường/giới thiệu. Ảnh được thu nhỏ trên thiết bị, backend giới hạn 250 KB và 1024 × 1024. Ảnh đại diện riêng hiển thị trong Cá nhân sau khi lưu.
- Chi tiết phòng → Xem hồ sơ người đăng: khách cũng xem được ảnh và thông tin được công khai, ngày tham gia nếu có dữ liệu thật, cùng các tin đã duyệt đang hiển thị. Nhắn tin cho người đăng có lựa chọn tin phòng liên quan khi có nhiều tin. Hồ sơ không có tin công khai trả trạng thái không còn khả dụng.
- Cá nhân → Quyền riêng tư: bật/tắt công khai ảnh, trường, giới thiệu và cho phép hiển thị điện thoại trên tin. Tên luôn công khai. Điện thoại chỉ được trả về nếu chủ tài khoản cho phép ở cả mức tài khoản và từng tin; điện thoại đăng nhập không có trong hồ sơ công khai.
- Quyền riêng tư được áp dụng tại backend cho hồ sơ người đăng, hồ sơ xem qua yêu cầu ở ghép, danh sách công khai và danh sách đã lưu; dữ liệu riêng trong phần sửa hồ sơ được giữ nguyên. Số liên hệ được người dùng chủ động gửi qua lịch hẹn vẫn riêng cho hai bên, không bị xóa bởi cài đặt điện thoại công khai.
- SQLite lưu ảnh, cài đặt và phiên bản chỉnh sửa riêng theo tài khoản. Kiểm tra phiên bản ngăn ghi đè từ màn cũ; lỗi giữ nội dung và cho tải lại có xác nhận. Phản hồi riêng từ phiên cũ không được đưa vào tài khoản mới.
- Ngày tham gia được ghi cho đăng ký mới; tài khoản cũ chưa có ngày hiển thị chưa được ghi nhận, không tự suy đoán. Không thêm nhãn xác minh danh tính/sinh viên khi chưa có cơ chế xác minh thực tế.
- Kiểm tra: 73 kiểm thử Flutter và 60 kiểm thử backend đã đạt (kiểm thử mở lịch hẹn được chạy lại sau khi cập nhật cuộn danh sách Cá nhân); phân tích mã không có vấn đề; build Android debug thành công.

## Khung giờ xem phòng do chủ trọ công bố (cập nhật mới nhất)

- Tin đã đăng → menu Quản lý tin → Khung giờ xem phòng: chủ tin thêm giờ trống cụ thể, xem lại và xác nhận công bố; mỗi lượt kéo dài 1 giờ. Có tải lại, trạng thái trống/lỗi/thử lại và xác nhận khi bỏ giờ chưa công bố.
- Giờ được lưu riêng trong SQLite theo chủ tin và tin đăng, không chỉ là ghi chú tự do trong biểu mẫu. Có thể chuẩn bị giờ cho tin chưa hiển thị; khách chỉ xem/chọn giờ của tin đã duyệt và đang công khai. Chủ tin khác hoặc quản trị không được sửa giờ của người đăng.
- Các giờ bắt đầu của một chủ tin cách nhau ít nhất một giờ, kể cả ở tin khác; backend chặn giờ quá khứ, thiếu múi giờ, quá một năm, trùng giờ công bố hoặc xung đột với lịch xác nhận. Mỗi tin có tối đa 100 khung giờ sắp tới đang hoạt động.
- Hẹn xem phòng hiển thị các giờ trống thực tế, cho chọn giờ hoặc tự đề xuất thời gian khác. Chọn giờ chưa giữ chỗ; gửi yêu cầu vẫn tạo Chờ xác nhận. Backend kiểm tra lại mã giờ, phiên bản, thời điểm và tình trạng phòng trước khi tạo lịch; báo lỗi và giữ liên hệ/ghi chú nếu giờ không còn khả dụng.
- Nhiều khách có thể gửi yêu cầu cùng giờ; chỉ lịch được chủ tin xác nhận trước mới thành công. Kiểm tra được thực hiện trong giao dịch SQLite, bao phủ cả thao tác xác nhận đồng thời. Các giờ đã có lịch xác nhận không xuất hiện trong danh sách giờ trống; hủy lịch có thể mở lại giờ nếu chủ tin vẫn công bố.
- Ngừng công bố giờ chỉ ngừng nhận yêu cầu mới qua khung giờ đó; không tự hủy yêu cầu/lịch đã có. Tạo giờ và đặt hẹn hỗ trợ gửi lại cùng mã sau lỗi mạng, không tạo trùng. Đổi tài khoản không đưa dữ liệu giờ từ phiên cũ vào phiên mới.
- Kiểm tra: 69 kiểm thử Flutter và 55 kiểm thử backend đạt; `flutter analyze --no-pub` không có vấn đề; build Android debug thành công.
- Giới hạn: khung giờ hiện là từng ngày giờ cụ thể, mỗi lượt 1 giờ; chưa có lịch lặp hàng tuần hoặc tùy chỉnh thời lượng.

## Chặn liên hệ và báo cáo hội thoại (cập nhật mới nhất)

- Menu hội thoại thật có Chặn/Bỏ chặn người dùng và Báo cáo hội thoại. Chặn được lưu theo cặp tài khoản, áp dụng cho mọi tin phòng: hai bên không thể gửi tin nhắn, tạo lịch hẹn hoặc yêu cầu ở ghép mới. Mỗi bên chỉ bỏ được lệnh chặn của chính mình. Lịch sử trò chuyện và lịch hẹn/yêu cầu cũ vẫn được giữ để xử lý.
- Biểu mẫu báo cáo chọn lý do (tin rác, quấy rối, nghi ngờ lừa đảo, khác), mô tả 20–1000 ký tự và 1–5 tin nhắn của người bị báo cáo. Xem lại và xác nhận trước khi gửi; chỉ gửi các mã tin đã chọn để backend chụp bằng chứng gốc. Ảnh bằng chứng có tổng dung lượng mã hóa tối đa 3 MB. Gửi báo cáo không tự chặn người dùng.
- Cá nhân → Báo cáo hội thoại của tôi: lọc trạng thái, xem bằng chứng đã gửi và phản hồi xử lý. Báo cáo tồn tại qua đăng nhập lại; một người chỉ có một báo cáo đang chờ trong cùng hội thoại. Gửi lại khi lỗi mạng dùng cùng mã để tránh tạo trùng.
- Cá nhân → Quản trị • Báo cáo hội thoại: xem bằng chứng được chủ động cung cấp, ghi nhận đã xử lý hoặc bác bỏ với lý do bắt buộc và xác nhận. Có kiểm tra phiên bản và lịch sử quyết định. Không tự xử lý báo cáo liên quan tới tài khoản của chính mình.
- Quản trị chỉ đọc ảnh chụp các tin được báo cáo, không mở toàn bộ chat của người khác. Tài khoản bị báo cáo không đọc được báo cáo đó, kể cả qua màn quản trị. Màn hình chặn dữ liệu cũ khi đổi phiên đăng nhập.
- Kiểm tra: 65 kiểm thử Flutter và 49 kiểm thử backend đã đạt (kiểm thử lịch hẹn được chạy lại sau khi chỉnh thao tác chờ snackbar); phân tích mã không có vấn đề, build Android debug thành công.
- Giới hạn: kết quả xử lý báo cáo hiện được theo dõi trong ứng dụng; chưa có thông báo push về báo cáo, quản lý khóa tài khoản toàn hệ thống hoặc web quản trị riêng.

## Nhu cầu tìm phòng và cài đặt thông báo (cập nhật mới nhất)

- Cá nhân → Nhu cầu tìm phòng: chọn trường/khu vực bằng màn tìm địa điểm hoặc ghim bản đồ, bán kính, ngân sách tối đa theo phòng/người mỗi tháng, thuê phòng/ở ghép và ngày dự kiến chuyển vào. Lưu thành công đưa về trang chủ với cùng điều kiện cho bản đồ và danh sách.
- Khi tài khoản chưa thiết lập nhu cầu, tab Trang chủ hiển thị bước thiết lập đầu tiên. Có thể bỏ qua để tìm quanh mốc Bình Thạnh và chỉnh lại từ Cá nhân. Không chặn luồng đăng tin/chat/lịch hẹn đang tiếp tục sau đăng nhập.
- SQLite lưu nhu cầu riêng theo tài khoản; đăng nhập lại tự áp dụng. Đổi tài khoản xóa điều kiện và lịch sử khu vực của phiên trước. Ngày chuyển vào đã qua vẫn giữ trong nhu cầu nhưng không tự áp dụng thành bộ lọc ngày cũ.
- Cá nhân → Cài đặt thông báo: bật/tắt riêng kết quả duyệt tin, thay đổi lịch hẹn, nhắc lịch, yêu cầu ở ghép và kết quả phản ánh môi trường. Cài đặt áp dụng tại backend với sự kiện mới; không xóa lịch sử thông báo đã nhận. Nhắc lịch và thay đổi lịch hẹn điều khiển độc lập.
- Biểu mẫu có trạng thái tải/lỗi/thử lại, giữ dữ liệu khi lưu thất bại, ngăn gửi trùng, xác nhận khi bỏ thay đổi. Backend kiểm tra kiểu dữ liệu, tọa độ, ngân sách, ngày và phiên bản cài đặt để tránh ghi đè từ màn cũ; chỉ tài khoản đang đăng nhập đọc/ghi được cài đặt của chính mình.
- Kiểm tra: 61 kiểm thử Flutter, 43 kiểm thử backend đạt; `flutter analyze --no-pub` không có vấn đề; build Android debug thành công. Đã sao lưu SQLite trước khi cập nhật backend và cài bản Android mới lên Pixel_4.
- Giới hạn: lựa chọn thông báo hiện chỉ dành cho các nhóm sự kiện đã có trong ứng dụng; chưa bổ sung push hoặc cảnh báo thay đổi giá của tin đã lưu.

Đối chiếu chức năng với `screen.md`. Đây là ghi nhận triển khai, không thay thế đặc tả.

## Luồng đăng tin đã bổ sung

- Tab Đăng tin hiển thị tin của người dùng, có trạng thái Bản nháp / Chờ duyệt / Đang hiển thị / Cần chỉnh sửa / Tạm ẩn / Đã đóng.
- Tạo tin cho thuê hoặc ở ghép qua 4 bước: thông tin cơ bản; giá và điều kiện; ảnh và mô tả; liên hệ và xem trước.
- Chọn tọa độ bằng bản đồ; kiểm tra tiêu đề, địa chỉ, diện tích, giá, ngày chuyển vào, ảnh, mô tả và liên hệ trước khi gửi.
- Nhập chi phí với đơn vị rõ ràng; phân biệt chưa cung cấp và miễn phí. Tiền cọc trình bày riêng.
- Thêm tối đa 5 ảnh, chọn ảnh bìa, xóa ảnh. Ảnh và nội dung được lưu cùng bản nháp.
- Tin ở ghép có số chỗ trống, giới thiệu người đang ở, mong muốn và cách chia chi phí.
- Lưu nháp chưa cần đủ dữ liệu, mở lại để sửa; xác nhận lưu hoặc bỏ thay đổi khi thoát.
- Xem trước và xác nhận gửi duyệt. Chống gửi trùng và giữ biểu mẫu nếu lưu lỗi.
- Cá nhân > Tin đã đăng mở cùng danh sách tin.
- Kiểm tra lưu và khôi phục, lỗi đọc/ghi, dữ liệu bắt buộc, gửi trùng và luồng 4 bước bằng kiểm thử tự động.

## Giới hạn hiện tại

- Ứng dụng hiện dùng backend Python/SQLite cục bộ; tin mới được lưu riêng theo tài khoản trên máy chủ. Kho SharedPreferences cũ được giữ lại, chưa tự chuyển sang tài khoản mới.
- Chờ duyệt đã lưu trên backend và có màn quản trị duyệt/yêu cầu sửa trong ứng dụng. Chưa có trang quản trị web riêng hoặc thông báo duyệt dạng push.
- Đã có đăng nhập, đăng ký và quên mật khẩu; mã xác minh là mô phỏng cho bản phát triển, chưa gửi SMS thực tế. Chưa triển khai máy chủ công khai hoặc thông báo.
- Chọn địa chỉ bằng nhập văn bản và ghim bản đồ; chưa có gợi ý địa chỉ tự động.
- Thời gian xem phòng là ghi chú, chưa quản lý các khung giờ đặt hẹn thực tế của chủ tin.

## Các nhóm chức năng đã có từ trước

Trang chủ, bản đồ nhúng/toàn màn hình, định vị, tìm kiếm/lọc/sắp xếp trên dữ liệu phòng mẫu; chi tiết phòng, xem ảnh và chỉ đường; lưu tin, chat và lịch hẹn trong bộ nhớ.

## Xác thực và cơ sở dữ liệu đã bổ sung

- Backend chỉ lắng nghe loopback, SQLite lưu tài khoản, phiên đăng nhập, mã xác minh và tin đăng.
- Đăng ký bằng tên, số điện thoại, mật khẩu và mã thử nghiệm; đăng nhập bằng số điện thoại/mật khẩu; đổi mật khẩu bằng mã, thu hồi phiên cũ; đăng xuất thu hồi phiên hiện tại.
- Mật khẩu lưu dạng PBKDF2 với salt riêng. Token chỉ nằm trong bộ nhớ ứng dụng, máy chủ lưu hash và thời hạn; chưa có duy trì đăng nhập sau khi đóng ứng dụng.
- Khách vẫn xem trang chủ và chi tiết. Lưu tin, nhắn tin, hẹn xem và các tab riêng tư yêu cầu đăng nhập, sau đó trở về thao tác đang làm, không tự gửi tin/đặt lịch.
- Cá nhân hiển thị tên và số điện thoại từ tài khoản; loại bỏ hồ sơ xác minh giả định.
- Lưu bản nháp/gửi duyệt lên backend, tải lại khi đăng nhập. Mỗi lần ghi một tin; backend kiểm tra dữ liệu và quyền truy cập, không cho tự gán trạng thái đã duyệt.
- Xóa dữ liệu riêng trong bộ nhớ khi đăng xuất/đổi tài khoản, bỏ qua phản hồi tải tin từ phiên cũ; xử lý phiên hết hạn.
- Các kiểm thử bao phủ đăng nhập/quay lại đăng tin/đăng xuất, tách tài khoản, dữ liệu tồn tại sau khi mở lại kho, mã sai/hết hạn, giới hạn thử, đổi mật khẩu và thu hồi token.
- Hướng dẫn chạy và giới hạn: `backend/README.md`.

## Hướng tiếp theo

Hoàn thiện lưu phòng theo tài khoản và thông báo trong ứng dụng. Khi triển khai thực tế, thay mã mô phỏng bằng SMS và cấu hình backend HTTPS.

## Quản trị và công khai tin đã bổ sung

- Vai trò `user`/`admin` trong SQLite. Đăng ký luôn tạo tài khoản thường; chỉ CLI cục bộ được cấp quyền quản trị.
- Cá nhân → Quản trị • Duyệt tin đăng: danh sách chờ, xem ảnh, chi phí, nội dung, ghim bản đồ; duyệt có xác nhận hoặc yêu cầu sửa với lý do bắt buộc.
- Backend kiểm tra quyền và phiên bản tin tại thời điểm quyết định; lưu lịch sử duyệt. Tin bị sửa hoặc đã được xử lý sẽ không bị duyệt nhầm bằng bản cũ.
- Chủ tin đọc lý do cần sửa, chỉnh sửa và gửi lại. Menu quản lý có tạm ẩn, hiển thị lại và đánh dấu hết phòng/đủ người; thao tác đổi trạng thái có xác nhận.
- Sửa rồi lưu tin đã duyệt đưa tin về bản nháp và gỡ khỏi danh sách công khai tới khi được duyệt lại.
- Trang chủ và bản đồ dùng chung dữ liệu từ `/rooms`, chỉ lấy tin `approved`. Bản nháp, chờ duyệt, cần sửa, tạm ẩn và đã đóng không xuất hiện.
- Ảnh người đăng hiển thị trên thẻ, chi tiết và bộ ảnh; giá giữ đơn vị phòng/tháng hoặc người/tháng. Chi phí chưa cung cấp không bị xem là miễn phí.
- Dữ liệu công khai chỉ chứa các trường cho phép. Số điện thoại bị loại khỏi phản hồi nếu không được công khai; ghi chú riêng và lý do kiểm duyệt không xuất hiện trong `/rooms`.
- Có tải lại trang chủ, trạng thái tải/lỗi/thử lại; lỗi tải không xóa danh sách đã tải trước đó. Khoảng cách ghi rõ là đường thẳng tới mốc Bình Thạnh.
- Chuyển đổi cấu trúc SQLite tự động, giữ tài khoản và tin cũ. Đã sao lưu cơ sở dữ liệu cục bộ trước khi cập nhật bản đang chạy.
- Có tài khoản quản trị demo cục bộ; thông tin trong `backend/demo-admin.txt` (không đưa lên Git). Hướng dẫn cấp quyền khác trong `backend/README.md`.
- Kiểm thử bao phủ phân quyền, chống tự duyệt, lý do cần sửa, gửi lại, duyệt bản cũ, tạm ẩn/đóng, quyền riêng tư, chuyển đổi cơ sở dữ liệu và luồng giao diện duyệt → xuất hiện trên trang chủ.

Màn quản trị hiện là một phần của ứng dụng Flutter. Trang quản trị web riêng và các chức năng xử lý phản ánh/tài khoản/danh mục/thống kê chưa thuộc lần triển khai này.

## Chat và lịch hẹn trên backend đã bổ sung

- SQLite lưu cuộc trò chuyện, tin nhắn văn bản/ảnh, mốc đã đọc và lịch hẹn theo hai tài khoản tham gia.
- Tab Tin nhắn dùng danh sách thật từ backend; không tự chèn hội thoại, tên chủ trọ hoặc lời đáp giả trong ứng dụng đang chạy.
- Mở chat từ phòng đã duyệt, gửi văn bản hoặc xem trước rồi gửi ảnh. Câu hỏi nhanh chỉ điền sẵn; người dùng bấm gửi. Lỗi giữ nội dung và cho gửi lại mà không tạo tin trùng.
- Hiển thị tên đối phương, tin gần nhất, số chưa đọc và dấu số trên tab Tin nhắn. Dữ liệu tải lại định kỳ 5 giây khi mở ứng dụng, dừng khi chạy nền; có tải lại thủ công.
- Hẹn xem dùng ngày và giờ cụ thể, số liên hệ và ghi chú; gửi xong là Chờ xác nhận. Chủ tin đồng ý/từ chối, hai bên hủy lịch, chủ tin đánh dấu hoàn thành sau giờ hẹn.
- Lịch hẹn chia Tôi đã gửi / Tôi nhận được; có bộ lọc trạng thái. Đề xuất giờ mới hiển thị riêng, giữ lịch hiện tại tới khi bên còn lại đồng ý.
- Backend chặn lịch quá khứ, đặt phòng của chính mình, thời gian trùng lịch xác nhận của chủ tin và thao tác với phiên bản cũ. Các lịch xác nhận cách nhau ít nhất một giờ.
- Từ lịch hẹn mở đúng cuộc trò chuyện liên quan. Tin đóng/ẩn không nhận lịch mới, nhưng không xóa cuộc trò chuyện hay lịch đã xác nhận.
- Quyền truy cập kiểm tra tại backend: chỉ người tham gia được đọc/gửi/cập nhật; tài khoản quản trị không được đọc nội dung riêng của người khác.
- Đăng xuất/đổi tài khoản xóa bộ nhớ đệm và bỏ qua phản hồi của phiên cũ. Tin đã gửi/lịch hẹn vẫn được giữ ở SQLite và tải lại khi đăng nhập.
- Kiểm thử bổ sung cho quyền riêng tư, đọc/chưa đọc, văn bản/ảnh, thử gửi lại, đổi giờ, xung đột, hủy/hoàn thành, biểu mẫu đặt hẹn và đổi phiên khi đang tải.

Giới hạn: chưa có push/WebSocket, gửi khi ngoại tuyến, chặn/báo cáo hội thoại hoặc khung giờ do chủ tin công bố. Lưu phòng vẫn trong bộ nhớ.

## Yêu cầu ở ghép và hồ sơ công khai đã bổ sung

- Tin ở ghép có nút Gửi yêu cầu ở ghép; khách cần đăng nhập trước khi mở biểu mẫu. Chủ tin mở quản lý yêu cầu nhận được cho đúng tin đó.
- Người gửi nhập giới thiệu 20–500 ký tự, chọn ngày chuyển vào, xem lại và xác nhận gửi. Lỗi giữ nội dung; thử lại dùng cùng mã để tránh tạo trùng.
- Cá nhân → Yêu cầu ở ghép chia Tôi đã gửi / Tôi nhận được, lọc Đang chờ / Đồng ý trao đổi / Bị từ chối / Đã rút; có số yêu cầu chờ cho người nhận.
- Chủ tin xem hồ sơ công khai và lời giới thiệu trong yêu cầu, đồng ý trao đổi hoặc từ chối. Người gửi rút yêu cầu đang chờ hoặc đã đồng ý trao đổi. Các quyết định có xác nhận.
- Đồng ý tạo/mở cuộc chat giữa đúng hai người, không tự gửi lời nhắn, không xác nhận thuê và không tự trừ số chỗ. Chỗ trống chỉ thay đổi khi chủ tin cập nhật/đóng tin.
- Chỉ tin ở ghép đã duyệt và còn chỗ nhận yêu cầu mới. Không được gửi cho chính mình, gửi trùng khi đang chờ/đang trao đổi, dùng ngày quá khứ hay trước ngày phòng còn trống.
- Khi đồng ý, backend kiểm tra lại tình trạng tin và ngày chuyển vào. Tin đã đủ người/đóng/ẩn không nhận yêu cầu mới; lịch sử và chat đã mở vẫn được giữ.
- Chỉ hai bên tham gia xem/cập nhật yêu cầu, kể cả quản trị viên cũng không được đọc yêu cầu riêng của người khác. Mỗi quyết định kiểm tra phiên bản để tránh ghi đè khi thao tác đồng thời.
- Cá nhân → Sửa hồ sơ công khai: cập nhật tên, trường và giới thiệu; người nhận yêu cầu xem được các trường này. API hồ sơ không trả số điện thoại, mật khẩu, token hay quyền tài khoản.
- Bộ nhớ đệm yêu cầu được xóa khi đổi tài khoản; yêu cầu và hồ sơ vẫn tồn tại trong SQLite. Phản hồi từ phiên cũ bị bỏ qua.
- Kiểm thử bổ sung: gửi/thử lại, quyền hai bên, chặn yêu cầu không hợp lệ, ngày chuyển vào đã thay đổi, từ chối/rút/gửi lại, đồng ý mở chat, giữ lịch sử sau khi đóng tin, hồ sơ công khai và luồng giao diện.

Giới hạn: hồ sơ công khai mới gồm tên, trường và giới thiệu; chưa có ảnh đại diện/xác minh sinh viên thực tế. Đồng ý ở ghép mới là đồng ý trao đổi, chưa có đặt cọc/hợp đồng trực tuyến.

## Phản ánh môi trường sống và kiểm duyệt đã bổ sung

- Chi tiết phòng → Môi trường sống có nút gửi phản ánh; khách cần đăng nhập khi gửi. Cá nhân → Phản ánh của tôi cho theo dõi và gửi mới bằng cách chọn phòng đã duyệt.
- Biểu mẫu gồm sáu nhóm vấn đề, mức độ ảnh hưởng, thời gian ghi nhận, mô tả 20–500 ký tự, tối đa 5 ảnh/video tổng 3 MB và lựa chọn ẩn danh.
- Xem lại nội dung, lựa chọn danh tính và xác nhận trước khi gửi. Lỗi giữ biểu mẫu; mã gửi lại chống tạo trùng. Thoát khi có thay đổi chưa lưu cần xác nhận.
- Minh chứng riêng: chỉ người gửi và quản trị viên được tải/xem, kể cả chủ phòng cũng không tự có quyền đọc minh chứng của người khác. Cộng đồng chỉ xem mô tả, nhóm vấn đề, mức độ, thời gian và tên được phép công khai.
- Ẩn danh công khai dùng nhãn “Người gửi ẩn danh”, không gắn nhãn xác thực sinh viên khi chưa có cơ chế xác minh thực tế. Backend công khai không trả ID người gửi, phản hồi duyệt hoặc tệp minh chứng.
- Cá nhân → Quản trị • Phản ánh môi trường cho xem nội dung và minh chứng, duyệt, yêu cầu bổ sung hoặc từ chối với lý do bắt buộc; có bộ lọc trạng thái và lưu lịch sử quyết định.
- Người gửi xem phản hồi, giữ/thêm/bỏ minh chứng và gửi lại khi cần bổ sung hoặc bị từ chối. Backend kiểm tra phiên bản và hỗ trợ thử lại khi bổ sung mà không nhân bản dữ liệu.
- Chỉ phản ánh `approved` được đưa vào chi tiết phòng và tổng hợp cảnh báo của `/rooms`. Bản đồ nhúng/toàn màn hình và cụm ghim có dấu cảnh báo khi chứa phòng có phản ánh đã duyệt.
- Quản trị có thể gỡ phản ánh đã công khai hoặc yêu cầu xác minh thêm; phản ánh lập tức rời API công khai, tổng hợp mức độ và số lượng được tính lại. Ứng dụng tải lại dữ liệu bản đồ sau quyết định; người dùng khác kéo tải lại để nhận cảnh báo mới.
- Trình xem ảnh và video MP4 có xác thực; video hỗ trợ phát/tạm dừng/tua, dừng khi chạy nền/đổi phiên. Video đã được kiểm tra phát trên Android Emulator với cơ sở dữ liệu QA riêng; dữ liệu QA được dọn sau kiểm tra.
- Đã sao lưu và cập nhật cơ sở dữ liệu chính; không thêm phòng hoặc phản ánh giả vào dữ liệu chính để kiểm thử.
- Kiểm thử bổ sung cho ẩn danh, quyền tải minh chứng, nội dung chờ duyệt, bổ sung/thử lại, quyết định cũ, gỡ cảnh báo, byte-range video và luồng giao diện. Tổng hiện tại: 52 kiểm thử Flutter và 37 kiểm thử backend đạt, phân tích mã không có vấn đề.

Giới hạn: màn quản trị vẫn ở Flutter, chưa có web quản trị riêng; phản ánh vi phạm tài khoản/tin đăng tách biệt, thông báo push và lưu bản nháp phản ánh khi đóng ứng dụng chưa triển khai. Minh chứng giới hạn dung lượng cho bản phát triển; trình phát video được kiểm tra trên Android.

## Đã lưu theo tài khoản và cải tiến tìm phòng

- Backend lưu và bỏ lưu tin theo tài khoản. Danh sách Đã lưu tách Phòng cho thuê và Ở ghép, có tải lại và thử lại khi lỗi. Tin hết phòng, đủ người hoặc không còn công khai vẫn xuất hiện với trạng thái tương ứng và có thể bỏ lưu.
- Bản đồ trang chủ và bản đồ toàn màn hình có thẻ xem nhanh theo ghim và nút gửi phản ánh môi trường. Kéo bản đồ giữ kết quả hiện tại cho tới khi bấm Tìm ở khu vực này. Vị trí hiện tại chỉ được yêu cầu khi bấm nút định vị.
- Bảng lọc có thêm Ký túc xá tư nhân, diện tích tối thiểu, hạn chuyển vào, số chỗ trống cho tin ở ghép và quy định về thú cưng. Bộ lọc dùng chung cho bản đồ và danh sách. Các nhãn tiện nghi cũ như WC riêng vẫn được nhận diện.

## Thông báo trong ứng dụng

- Chuông ở trang chủ mở danh sách thông báo và hiển thị số chưa đọc. Có tải lại, trạng thái trống/lỗi/thử lại, đánh dấu từng thông báo khi mở và đánh dấu tất cả đã đọc.
- SQLite lưu thông báo riêng theo tài khoản. Các thao tác duyệt tin, tạo/cập nhật lịch hẹn, gửi/phản hồi/rút yêu cầu ở ghép và duyệt/yêu cầu bổ sung/từ chối phản ánh tạo thông báo cùng giao dịch dữ liệu. Gửi lại yêu cầu không tạo thông báo trùng.
- Bấm thông báo mở đúng tin đăng, lịch hẹn, yêu cầu ở ghép hoặc phản ánh để tiếp tục xử lý. Nội dung không còn khả dụng có thông báo rõ ràng. Backend kiểm tra quyền đọc và đánh dấu đã đọc theo tài khoản.
- Làm mới mỗi 10 giây khi ứng dụng hoạt động, dừng khi chạy nền và xóa bộ nhớ đệm khi đổi tài khoản. Lịch đã xác nhận trong 24 giờ tới được nhắc khi tải thông báo, mỗi giờ hẹn chỉ nhắc một lần cho mỗi người.
- Áp dụng cho sự kiện phát sinh sau cập nhật. Thông báo hệ thống khi đóng ứng dụng cần triển khai push riêng.

## Chọn trường hoặc khu vực tìm phòng

- Chạm tên khu vực trên trang chủ để tìm trường/địa chỉ bằng Photon/OpenStreetMap, chọn vị trí hiện tại hoặc ghim thủ công trên bản đồ. Có kết quả gợi ý, tìm trường, khu vực gần đây và trạng thái tải/trống/lỗi/thử lại.
- Chọn bán kính 1/3/5 km hoặc nhập số dương tùy chỉnh. Chỉ áp dụng sau khi xác nhận; quay lại giữ khu vực trước đó. Đổi khu vực giữ từ khóa và các bộ lọc khác, xóa vùng bản đồ cũ để tìm quanh mốc mới.
- Khoảng cách trên thẻ phòng và chi tiết, lọc khoảng cách và sắp xếp gần nhất cùng tính từ tọa độ mốc đã chọn. Nhãn ghi rõ khoảng cách đường thẳng và tên mốc.
- Bản đồ nhúng và toàn màn hình hiển thị ghim mốc cùng vòng bán kính. Quay lại từ chi tiết giữ mốc, bán kính và vùng bản đồ trong phiên hiện tại.
- Mặc định là mốc Bình Thạnh, được ghi trên trang chủ. Tra cứu địa điểm cần mạng; người dùng có thể chọn mốc thủ công. Lựa chọn và lịch sử khu vực hiện được giữ trong phiên ứng dụng.

## Thiết kế lại giao diện mobile — 2026-12-09

- Áp dụng Taste và Impeccable theo ba ảnh tham chiếu đã được người dùng xác nhận: nền kem, cam san hô, chữ Be Vietnam Pro, thẻ ảnh với bảng thông tin bên trong và thanh điều hướng riêng.
- Thay toàn bộ thành phần Material trong mã ứng dụng bằng `lib/ui/kit.dart`: trang/header, nút, ô nhập và xác thực form, danh sách, hộp thoại, bảng chọn, chip, bộ chọn ngày/giờ, menu, công tắc, thông báo và trạng thái tải. Dùng điều hướng Cupertino và một họ icon Cupertino; gỡ TDesign, MaterialApp/Material You và font Material Icons.
- Thiết kế lại trang chủ, thẻ phòng nổi bật, Đã lưu, đăng nhập và bố cục thông tin chi tiết; các luồng đăng tin, chat, lịch hẹn, báo cáo, tài khoản và quản trị dùng cùng bộ control mới, giữ store/API hiện có.
- Thanh điều hướng dưới 360dp dùng năm vùng chạm bằng nhau, tối thiểu 48dp, giữ đầy đủ nhãn trợ năng. Vuốt ngang không kích hoạt kéo tải lại. Màu icon thanh trạng thái được đặt theo từng trang, kể cả khi mở bàn phím.
- Tài liệu hệ thống đã triển khai: `DESIGN.md`, `.impeccable/design.json`; bối cảnh sản phẩm: `PRODUCT.md`.
- Kiểm chứng: `dart analyze lib test` không có vấn đề; 89 kiểm thử Flutter đạt; build APK debug thành công và đã cài lên Android emulator. APK không chứa font Material Icons. Ảnh chụp native ở `.impeccable/review/` gồm máy tiêu chuẩn, máy hẹp 320dp, chữ 1.3x, bộ lọc, chi tiết và đăng nhập có/không bàn phím.
- Review độc lập đã chấm cả ba mục sửa cuối là resolved; disposition `ship` cho phạm vi các mục đã chấm. Báo cáo ở `.impeccable/review/finish-review.md` và `finish-verdict.md`. Các luồng phụ được kiểm tra qua mã nguồn và hồi quy; không tuyên bố đã chạy trên iOS hay thiết bị vật lý.
- Bản cài: `build/app/outputs/flutter-apk/app-debug.apk`. Bản sao mã nguồn trước chuyển đổi ở `tmp/before_mobile_redesign.zip`. Không sửa dữ liệu nghiệp vụ/backend để tạo ảnh review.
