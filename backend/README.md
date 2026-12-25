# Backend phát triển Trọ Tốt

Backend Python 3.11+ dùng thư viện chuẩn và SQLite. Máy chủ dành cho thử nghiệm cục bộ,
chỉ mở cổng `127.0.0.1:8765` trên máy tính. SMS được mô phỏng.

Xem [API đăng tin và công cụ nhập phòng Nhà Tốt](NHATOT.md) để dùng `POST /listings`, nhập qua quyền quản trị hoặc chạy trực tiếp với SQLite của Docker.

## Chạy với Docker Desktop

Trên Windows, mở một máy ảo Android rồi nhấp đúp **Chay-may-chu.cmd** ở thư mục gốc của dự án.
Tệp này mở Docker Desktop nếu cần, khởi động API, dashboard và cron rồi kết nối máy ảo qua ADB.
Để chạy máy chủ riêng, bạn có thể mở cùng tệp khi chưa bật máy ảo. Chạy lại tệp khi máy ảo đã bật.
Nhấp đúp **Dung-may-chu.cmd** để dừng máy chủ và giữ dữ liệu.

Nếu dùng terminal, chạy các lệnh sau ở thư mục gốc của dự án với Docker Desktop đang mở.

```powershell
docker compose up -d --build --wait
docker compose ps
Invoke-RestMethod http://127.0.0.1:8765/health
```

Trạng thái `healthy` và `ok = True` cho biết API đã sẵn sàng.
Mở [dashboard](http://localhost:8080), đăng nhập bằng tài khoản quản trị để xem tình trạng API, cron, lịch sử nhập và [quản lý toàn bộ hệ thống](../README.md#dùng-dashboard). Ứng dụng Flutter chạy trên điện thoại hoặc máy ảo.
Cron lấy tin Chợ Tốt mỗi 5 giờ. Mỗi lượt chỉ xét tin đăng trong 5 giờ gần nhất. Lệnh `docker compose run --rm nhatot` xem trước tin Đà Lạt theo cùng khoảng thời gian, độc lập với lịch cron. Xem [cấu hình và cách nhập](NHATOT.md).
Dùng `docker compose logs --tail 50 backend` để xem nhật ký và `docker compose stop` để dừng.
Nếu cổng 8765 đang được máy chủ Python chạy trực tiếp sử dụng, hãy dừng máy chủ đó bằng Ctrl+C trước.

### Dữ liệu Docker

Docker lưu SQLite tại `/data/trotot.sqlite3` trong volume `trotot_data`.
Khởi động lại hoặc dựng lại image vẫn giữ dữ liệu. **Không chạy `docker compose down -v` nếu còn cần dữ liệu.**
Tệp `backend/trotot.sqlite3` trên Windows là cơ sở dữ liệu riêng khi chạy Python trực tiếp.
Sau khi sao chép sang Docker, hai bản không tự đồng bộ. Trên máy mới với volume trống,
máy chủ tạo cơ sở dữ liệu mới khi khởi động.

Để sao lưu từ Docker khi máy chủ đang chạy, dùng SQLite tạo bản sao nhất quán rồi chép ra máy tính.

```powershell
$backup = "backend/trotot.docker-$(Get-Date -Format yyyyMMdd-HHmmss).sqlite3"
docker compose exec -T backend python -c "import sqlite3; sqlite3.connect('/data/trotot.sqlite3').backup(sqlite3.connect('/tmp/backup.sqlite3'))"
if ($LASTEXITCODE -eq 0) { docker compose cp backend:/tmp/backup.sqlite3 $backup }
```

## Chạy trực tiếp với Python

Nếu muốn chạy ngoài Docker, dừng container trước rồi mở terminal ở thư mục gốc.

```powershell
rtk proxy python backend/server.py
```

## Kết nối Android Emulator

Nếu khởi động máy chủ bằng terminal, chạy lệnh `adb reverse` sau khi máy ảo khởi động.
`Chay-may-chu.cmd` đã làm bước này khi có một máy ảo đang bật.

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -e reverse tcp:8765 tcp:8765
rtk proxy flutter run -d emulator-5554
```

Khi có nhiều máy ảo, thay `-e` bằng `-s emulator-5554` hoặc mã máy cần kết nối.
Chạy lại `adb reverse` sau khi khởi động lại máy ảo.
`GET /health` trả về chế độ `local-development`.

## Luồng thử

1. Khách xem trang chủ và chi tiết; lưu tin, nhắn tin, hẹn xem hoặc đăng tin sẽ mở đăng nhập.
2. Chọn Đăng ký, nhập họ tên, số điện thoại và mật khẩu từ 8 đến 128 ký tự.
3. Bấm Gửi mã xác minh. Mã thử nghiệm xuất hiện ngay trong ứng dụng và hết hạn sau 5 phút; chưa gửi SMS.
4. Nhập mã rồi tạo tài khoản. Ứng dụng quay về thao tác đã chọn, không tự gửi tin hoặc đặt hẹn.
5. Tạo và lưu một bản nháp. Đăng xuất rồi đăng nhập lại sẽ tải lại bản nháp từ SQLite.
6. Tài khoản khác không thấy các bản nháp đó. Tin gửi duyệt vẫn riêng tư cho tới khi quản trị duyệt.
7. Quên mật khẩu dùng mã thử nghiệm mới; đổi mật khẩu thu hồi tất cả phiên cũ.

## Quản trị duyệt tin

Đăng nhập [Tin đăng trên dashboard](http://localhost:8080/#inventory) để duyệt tin. Ứng dụng di động chỉ có các chức năng của người tìm phòng và người đăng tin, kể cả khi đăng nhập bằng tài khoản có quyền quản trị.

Khi dùng Docker, chạy công cụ quản trị trong container để thao tác đúng cơ sở dữ liệu.
Chọn một trong hai lệnh dưới đây để tạo tài khoản demo hoặc cấp quyền cho tài khoản đã đăng ký.

```powershell
docker compose exec backend python manage.py demo-admin
docker compose exec backend python manage.py grant-admin --phone 0912345678
```

Nếu vừa tạo tài khoản demo mới trong Docker, tệp đăng nhập nằm tại `/data/demo-admin.txt`.
Nếu tài khoản đã có từ trước khi sao chép dữ liệu, tiếp tục dùng thông tin đăng nhập cũ.

Khi chạy trực tiếp bằng Python, tạo tài khoản quản trị demo cục bộ bằng lệnh sau.

```powershell
rtk proxy python backend/manage.py demo-admin
```

Thông tin đăng nhập ngẫu nhiên được ghi vào `backend/demo-admin.txt` (loại khỏi Git).
Lệnh không thay đổi mật khẩu nếu tài khoản demo đã tồn tại.
Hoặc đăng ký một tài khoản thông thường trong ứng dụng, sau đó cấp quyền bằng CLI cục bộ:

```powershell
rtk proxy python backend/manage.py grant-admin --phone 0912345678
```

Thay số điện thoại bằng tài khoản muốn cấp quyền và đăng nhập lại trên dashboard.
Không có API cho người đăng tự cấp quyền quản trị.

### API của dashboard

Trang gốc chỉ cung cấp biểu mẫu đăng nhập. Dashboard xác minh phiên và quyền quản trị với backend trước khi trả giao diện qua `/api/console` hoặc đọc dữ liệu từ volume chỉ đọc cho `/api/summary`. API quản trị trên backend cũng kiểm tra quyền cho từng yêu cầu. Khi chưa đăng nhập, `/health` vẫn trả trạng thái để Docker kiểm tra dịch vụ.

Phiên sử dụng cookie `HttpOnly`, `SameSite=Strict` và hết hạn sau 24 giờ. Đăng xuất thu hồi phiên trên backend và đưa các tab quản trị cùng địa chỉ về trang đăng nhập. Các cổng Docker chỉ mở trên máy cục bộ vì môi trường phát triển có SMS mô phỏng.

- `GET /admin/inventory` hỗ trợ `q`, `status`, `source`, `ownerId`, `sort`, `offset`, `limit` và `lean=1` để bỏ ảnh khi xuất CSV. Bản nháp và ghi chú riêng của người đăng được giữ kín. `GET /admin/inventory/detail?ownerId=...&listingId=...` trả chi tiết và lịch sử duyệt.
- `POST /admin/inventory` dùng định dạng của `POST /listings`, tạo tin chờ duyệt thuộc tài khoản đang đăng nhập. `POST /admin/inventory/state` nhận `ownerId`, `listingId`, `revision`, `action` và `reason`. Chọn `approve`, `requestChanges`, `hide`, `show` hoặc `close`. Chủ tin bị quản trị viên ẩn phải gửi duyệt lại để công khai.
- `POST /admin/inventory/batch` nhận `items` gồm các bộ mã người đăng, mã tin và phiên bản, kèm `action` là `approve` hoặc `requestChanges`. Mỗi lượt xử lý tối đa 50 tin trong cùng giao dịch. Nếu một tin đã thay đổi, tải lại danh sách và chọn lại.
- `GET /admin/activity` trả tối đa 300 sự kiện mới nhất, không có nội dung trò chuyện hay tệp bằng chứng.
- `GET /admin/imports`, `PUT /admin/imports/config`, `POST /admin/imports/run` và `POST /admin/imports/cancel` dùng cho [các lượt nhập thủ công và lịch tự động](NHATOT.md).

Luồng duyệt:

1. Người đăng tạo tin và gửi duyệt.
2. Quản trị tải danh sách chờ, xem ảnh, chi phí và ghim bản đồ.
3. Chọn Duyệt tin và xác nhận để công khai, hoặc Yêu cầu sửa với lý do bắt buộc.
4. Chủ tin nhìn thấy trạng thái và lý do; sửa, xem trước và gửi duyệt lại.
5. Khách kéo xuống tải lại trang chủ để thấy tin được duyệt trên cả danh sách và bản đồ.
6. Menu quản lý tin cho phép tạm ẩn, hiển thị lại tin đã duyệt, đánh dấu hết phòng/đủ người.
7. Sửa rồi lưu tin đang hiển thị sẽ gỡ tin khỏi danh sách công khai cho tới khi được duyệt lại.

Backend lưu phiên bản của tin và lịch sử quyết định duyệt. Nếu tin thay đổi trong lúc đang xem,
thao tác lưu/duyệt cũ bị từ chối thay vì ghi đè nội dung mới. Tải lại danh sách trước khi thao tác lại.
Ẩn hoặc đóng tin không tự xóa các lịch hẹn đã có trong bộ nhớ ứng dụng.

## Dữ liệu và phạm vi

Khu vực mặc định hiện là **Đà Lạt, Lâm Đồng**, mốc `11.9440, 108.4350`, bán kính ban đầu 3 km.
Bản đồ chọn vị trí dùng cùng mốc. Các mô tả lịch sử bên dưới về mặc định Bình Thạnh không còn áp dụng.
Tin của người dùng giữ địa chỉ/tọa độ thật; đổi khu vực tìm phòng không di chuyển tin đăng.

Danh mục dùng chung: `GET /catalog` là dữ liệu công khai gồm `roomTypes`, `amenities`, `environment`, `schools`.
Quản trị dùng `GET/POST /admin/catalog` và `PUT /admin/catalog/{id}`; gửi `kind`, `label`, `description`,
`active`, `position`, `revision`, `clientId`; trường học bổ sung `address`, `latitude`, `longitude`.
Giá trị lưu trữ `value` được máy chủ tạo và giữ cố định; đổi `label` không đổi dữ liệu đã đăng.
Ngừng dùng giữ dữ liệu cũ và ghi lại các nội dung đã sử dụng trước đó, không cho nháp mới lách kiểm tra mục ngừng dùng.
Cơ sở dữ liệu ban đầu chỉ có các loại phòng/tiện nghi/tiêu chí đã dùng trong ứng dụng; danh mục trường học để trống cho quản trị nhập địa điểm thật.

Thống kê: `GET /admin/statistics?days=7|30|90`, chỉ quản trị viên được đọc.
Kết quả gồm tổng số hiện tại, phân bố trạng thái, hoạt động theo thời điểm tạo và chuỗi ngày UTC có điền số 0 cho ngày trống. Dashboard thêm `tz=vn` để nhóm theo ngày ở Việt Nam.
Không gán ngày tham gia cho tài khoản chưa có dữ liệu, không trả nội dung chat hoặc liên hệ cá nhân.
Tin đang công khai chỉ gồm tin đã duyệt của tài khoản hoạt động; số cuộc trò chuyện tính theo từng tin và cặp tài khoản.
Flutter đọc danh mục đang dùng qua `GET /catalog`. Quản lý danh mục và xem thống kê ở dashboard.

Dashboard sử dụng các API quản trị tài khoản sau.
`GET /admin/accounts?q=...&status=all|active|locked&offset=0` tìm tài khoản, mỗi trang tối đa 30 mục;
`GET /admin/accounts/{userId}` trả chi tiết và lịch sử xử lý.
`POST /admin/accounts/{userId}` nhận `action=warn|lock|unlock`, `reason`, `revision`, `clientId`.
Backend kiểm tra vai trò, bảo vệ tài khoản của chính quản trị viên và mọi tài khoản quản trị,
kiểm tra phiên bản, chống gửi trùng và lưu lịch sử. Không có API đổi vai trò hoặc xóa tài khoản.
Khóa làm hết hạn tất cả phiên và ngừng công khai các tin đủ điều kiện mà không đổi trạng thái bản thân tin;
mở khóa yêu cầu đăng nhập mới và chỉ cho tin đã duyệt đang hiển thị trở lại công khai.
`GET /account-status` chỉ trả tình trạng và lịch sử của chính người đăng nhập.
Thông báo quản trị tài khoản luôn được lưu; lịch sử chat/lịch hẹn cũ không bị xóa khi khóa.
CLI `grant-admin` từ chối tài khoản đang khóa; cần mở khóa trước khi cấp quyền.
Trong ứng dụng, **Cá nhân → Tình trạng tài khoản** hiển thị lịch sử xử lý của chính người dùng.

Hồ sơ và quyền riêng tư đã bổ sung:
`GET/PUT /profile` cho chủ tài khoản chỉnh tên, trường, giới thiệu, ảnh đại diện; PUT yêu cầu `revision` từ lần đọc.
Ảnh JPEG/PNG dùng base64, tối đa 250 KB và 1024 × 1024, cho phép chuỗi rỗng để xóa.
`GET/PUT /profile-privacy` quản lý `showAvatar`, `showSchool`, `showIntroduction`, `allowListingPhone`,
cùng `revision` riêng. Giá trị phải là boolean. Mặc định giữ hành vi công khai đã có trước khi bổ sung cài đặt.
`GET /public-profiles/{userId}` không cần đăng nhập, chỉ trả các trường công khai và tin đang hiển thị;
404 khi người đăng không còn tin công khai. API không trả số đăng nhập, token, mật khẩu, vai trò hoặc cài đặt riêng.
Điện thoại liên hệ của tin chỉ công khai khi cả cài đặt tài khoản và lựa chọn từng tin đều cho phép.
Các ghi chú cũ bên dưới về hồ sơ chưa có ảnh đại diện không còn áp dụng. Xác minh danh tính/sinh viên thực tế vẫn chưa triển khai.

Khung giờ xem phòng thực tế đã triển khai trong `viewing_slots`:
chủ tin dùng `GET/POST /listing-slots/{listingId}` để xem/thêm giờ, và
`POST /listing-slots/{listingId}/{slotId}` với `action=withdraw` cùng `revision` để ngừng công bố.
Khách đã đăng nhập dùng `GET /viewing-slots/{roomId}` xem giờ trống của tin đang hiển thị.
Đặt hẹn từ giờ công bố gửi thêm `slotId` và `slotRevision` cùng `startsAt`; backend kiểm tra lại trước khi nhận.
Lịch vẫn chờ chủ tin xác nhận; cạnh tranh xác nhận được xử lý trong giao dịch, chỉ một lịch thành công.
Thời gian lưu theo UTC, ứng dụng hiển thị giờ trên thiết bị. Lịch cũ được giữ khi ngừng công bố giờ.
Các ghi chú cũ bên dưới về chưa có khung giờ chủ trọ công bố không còn áp dụng.

Chặn liên hệ và báo cáo hội thoại đã triển khai. `POST /conversations/{id}/block` nhận `blocked` dạng boolean,
chỉ hai bên tham gia có quyền thao tác; chặn theo cặp tài khoản, giữ nguyên lịch sử và lịch hẹn hiện có.
`/chat-reports` cho người gửi tạo/theo dõi báo cáo; `/admin/chat-reports` cho quản trị xem bằng chứng đã chọn
và ghi kết quả xử lý. Quản trị không được mở toàn bộ hội thoại; bằng chứng được chụp tại lúc gửi và chỉ gồm
1–5 tin nhắn được chọn. Quyết định quản trị yêu cầu `revision` và lý do, lưu lịch sử; không tự khóa tài khoản.
Các ghi chú cũ bên dưới về chưa chặn/báo cáo hội thoại không còn áp dụng.

Cập nhật mới: nhu cầu tìm phòng và lựa chọn thông báo đã được lưu riêng theo tài khoản trong `user_preferences`.
`GET/PUT /search-preferences` và `GET/PUT /notification-preferences` yêu cầu phiên đăng nhập;
PUT gửi `revision` từ lần đọc cùng `preferences`, trả 409 nếu phiên bản đã thay đổi.
Lựa chọn thông báo chặn việc tạo thông báo mới theo từng nhóm, giữ nguyên lịch sử cũ.
Lưu phòng theo tài khoản và thay đổi mốc trường/khu vực cũng đã triển khai; các ghi chú cũ bên dưới về lưu phòng trong bộ nhớ và mốc cố định không còn áp dụng.

- SQLite lưu tại `backend/trotot.sqlite3` khi chạy bằng Python hoặc trong volume `trotot_data` khi chạy bằng Docker.
- Mật khẩu lưu bằng PBKDF2-HMAC-SHA256 với salt riêng; token phiên ngẫu nhiên được lưu dưới dạng hash ở máy chủ, hết hạn sau 24 giờ.
- Token chỉ nằm trong bộ nhớ ứng dụng. Mở lại ứng dụng cần đăng nhập; không lưu mật khẩu/token trong SharedPreferences.
- Giới hạn lấy mã 60 giây; mã bị khóa sau 5 lần sai; đăng nhập bị tạm khóa sau 5 lần sai.
- Máy chủ kiểm tra dữ liệu bắt buộc khi gửi duyệt và không cho người dùng tự duyệt tin.
- Mỗi lần lưu chỉ gửi một tin, tránh ghi đè các tin khác và tránh tải lại toàn bộ ảnh lên máy chủ.
- Dữ liệu bản nháp cũ trong SharedPreferences được giữ nguyên, chưa tự gán cho tài khoản mới.
- Danh sách và bản đồ trong ứng dụng lấy tin đã duyệt từ `/rooms`, không tự chèn dữ liệu mẫu. Khi chưa duyệt tin nào, danh sách trống là trạng thái bình thường.
- Ảnh, giá, tiện nghi, chi phí và tọa độ được lấy từ tin của người đăng. Số điện thoại chỉ có trong dữ liệu công khai nếu người đăng cho phép; ghi chú riêng không được công khai.
- Khoảng cách hiện là đường thẳng tới mốc cố định Bình Thạnh, có nhãn rõ ràng; chưa có danh mục trường để đổi mốc.
- Chat và lịch hẹn đã lưu theo tài khoản trên backend; đổi tài khoản chỉ xóa bộ nhớ đệm, dữ liệu đã gửi vẫn ở SQLite. Lưu phòng vẫn đang ở bộ nhớ ứng dụng.
- Dashboard quản lý các quyết định duyệt. Flutter nhận kết quả và phản hồi của từng tin. SMS vẫn được mô phỏng.
- Cấu hình HTTP loopback chỉ áp dụng bản Android debug. Chưa cấu hình máy chủ HTTPS để phát hành.

Đây là máy chủ phát triển có mã xác minh mô phỏng. Cần thay cơ chế gửi SMS và triển khai máy chủ HTTPS phù hợp trước khi dùng với người dùng thật.

## Chat và lịch hẹn giữa các tài khoản

1. Dùng tài khoản chủ tin tạo một phòng và gửi duyệt; quản trị duyệt tin đó.
2. Đăng nhập tài khoản khác, mở phòng → Nhắn tin. Cuộc trò chuyện không có lời chào/đáp lại giả.
3. Câu hỏi nhanh chỉ điền sẵn nội dung. Bấm Gửi để gửi; ảnh được xem trước và chỉ gửi khi bấm nút Gửi.
4. Chủ tin mở tab Tin nhắn để thấy người hỏi, tin gần nhất và số chưa đọc. Mở cuộc trò chuyện để đọc/trả lời.
5. Bên thuê mở Hẹn xem, chọn ngày và giờ cụ thể, kiểm tra điện thoại/ghi chú rồi gửi yêu cầu. Đây là đề xuất giờ, không phải khung giờ trống đã được chủ tin công bố.
6. Cá nhân → Lịch hẹn của tôi có Tôi đã gửi / Tôi nhận được và bộ lọc trạng thái. Chủ tin có thể đồng ý hoặc từ chối; cả hai bên có thể hủy lịch đang chờ/đã xác nhận.
7. Đề xuất giờ khác giữ nguyên lịch hiện tại. Chỉ bên còn lại có thể đồng ý hoặc từ chối giờ mới; đồng ý sẽ xác nhận lịch tại giờ mới.
8. Chủ tin đánh dấu hoàn thành sau khi tới giờ hẹn. Lịch đã xác nhận được giữ nếu tin bị đóng/tạm ẩn; tin đó không nhận yêu cầu mới.
9. Từ một lịch hẹn có thể mở cuộc trò chuyện của đúng hai người, kể cả khi tin không còn công khai.

Quy tắc backend:

- Mỗi tin có cuộc trò chuyện riêng giữa chủ tin và từng người hỏi. Chỉ hai bên được đọc/gửi; quyền quản trị không cho phép đọc hội thoại/lịch hẹn của người khác.
- Tin nhắn tối đa 2000 ký tự; ảnh JPEG/PNG dưới khoảng 1,5 MB. Gửi lại cùng mã không tạo tin/ảnh trùng.
- Mỗi yêu cầu xem phòng có mã gửi để thử lại an toàn. Ngày giờ phải trong tương lai, có múi giờ và trong vòng một năm.
- Các lịch đã xác nhận của một chủ tin cách nhau ít nhất một giờ. Kiểm tra xung đột diễn ra lúc tạo, xác nhận và chấp nhận giờ mới.
- Mỗi thao tác lịch hẹn kiểm tra phiên bản hiện tại; thao tác từ màn hình cũ bị từ chối thay vì ghi đè trạng thái mới.
- Số liên hệ và ghi chú hẹn chỉ gửi cho hai bên. Bản chụp thông tin phòng trong hội thoại không kèm số điện thoại riêng của chủ tin.

Ứng dụng tải lại dữ liệu mỗi 5 giây khi đang mở, có nút tải lại thủ công và dừng việc tải định kỳ khi chạy nền.
Chưa có WebSocket/thông báo push, gửi ngoại tuyến khi đóng ứng dụng, chặn/báo cáo hội thoại hoặc lịch khung giờ do chủ tin quản lý.
Nội dung chưa gửi chỉ được giữ trong màn đang mở; tin đã gửi và lịch hẹn được khôi phục khi đăng nhập lại.

## Yêu cầu ở ghép

1. Chủ tin tạo tin ở ghép có số chỗ trống và gửi duyệt; quản trị duyệt để công khai.
2. Người dùng khác mở chi tiết → Gửi yêu cầu ở ghép, nhập giới thiệu 20–500 ký tự và ngày dự kiến chuyển vào.
3. Xem lại thông tin trong hộp xác nhận rồi gửi. Ngày chuyển vào không ở quá khứ và phải từ ngày còn trống của phòng.
4. Cá nhân → Yêu cầu ở ghép có Tôi đã gửi / Tôi nhận được và bộ lọc trạng thái. Từ chi tiết tin của chính mình, chủ tin cũng có thể mở danh sách nhận được của riêng tin đó.
5. Chủ tin có thể Xem hồ sơ, Đồng ý trao đổi hoặc Từ chối. Đồng ý mở cuộc chat hiện có hoặc tạo cuộc chat riêng, không tự gửi tin nhắn.
6. Người gửi có thể Rút yêu cầu đang chờ hoặc đã đồng ý trao đổi. Chat đã có không bị xóa; có thể gửi yêu cầu mới sau khi rút/bị từ chối.
7. Đồng ý trao đổi chưa xác nhận thuê hoặc giữ chỗ, không tự giảm số chỗ trống. Khi đã đủ người, chủ tin dùng Đánh dấu đã đủ người để đóng nhận yêu cầu mới.

Backend kiểm tra trạng thái tin và ngày chuyển vào lần nữa khi chủ tin đồng ý. Tin đã đóng/ẩn/cần duyệt lại không nhận yêu cầu mới;
các yêu cầu cũ được giữ để theo dõi. Mã gửi lại chống tạo trùng; phiên bản yêu cầu chống hai quyết định ghi đè nhau.
Chỉ người gửi và chủ tin được xem/thao tác; quyền quản trị không mở quyền đọc các yêu cầu riêng này.

## Hồ sơ công khai

Cá nhân → Sửa hồ sơ công khai cho phép cập nhật tên, trường và giới thiệu. Người nhận yêu cầu mở Xem hồ sơ để đọc các trường đó,
cùng lời giới thiệu và ngày chuyển vào đã ghi trong yêu cầu. Số điện thoại và thông tin xác thực không được trả qua API hồ sơ.
Các thông tin tên/trường/giới thiệu là người dùng tự cung cấp, chưa có xác minh sinh viên hoặc ảnh đại diện trong lần triển khai này.

## Phản ánh môi trường sống

1. Mở chi tiết phòng → Môi trường sống → Phản ánh môi trường sống; hoặc Cá nhân → Phản ánh của tôi → Gửi phản ánh mới.
2. Chọn một hoặc nhiều nhóm: an ninh, ngập úng, vệ sinh, tiếng ồn, hạ tầng, minh bạch chi phí; chọn mức Cảnh báo nhẹ / Đáng lưu ý / Nghiêm trọng.
3. Ghi thời gian nếu có và mô tả thực tế 20–500 ký tự. Đính kèm tối đa 5 tệp JPEG/PNG hoặc MP4, tổng dữ liệu không quá 3 MB.
4. Chọn ẩn danh hoặc công khai tên, xem lại rồi xác nhận gửi. Phản ánh chuyển sang Chờ duyệt.
5. Quản trị viên mở [Phản ánh trên dashboard](http://localhost:8080/#environment) để xem ảnh hoặc video, duyệt, yêu cầu bổ sung hoặc từ chối. Cần nêu lý do khi yêu cầu bổ sung, từ chối hoặc gỡ công khai.
6. Người gửi theo dõi tại Phản ánh của tôi, đọc lý do, bổ sung nội dung/minh chứng và gửi lại. Minh chứng cũ có thể được giữ nguyên hoặc bỏ bớt.
7. Sau duyệt, cộng đồng xem nội dung ở chi tiết phòng; bản đồ có dấu cảnh báo ở ghim/cụm phòng. Kéo tải lại trang chủ để cập nhật dữ liệu sau quyết định của quản trị.
8. Quản trị có thể gỡ nội dung đã duyệt hoặc yêu cầu thêm minh chứng. Nội dung sẽ rời dữ liệu công khai và cảnh báo được tính lại, không cần xóa lịch sử phản ánh.

Quyền riêng tư:

- Ảnh/video chỉ người gửi và quản trị viên được xem. Chủ phòng không tự có quyền đọc minh chứng của người khác.
- API công khai chỉ trả mô tả, nhóm vấn đề, mức độ, thời gian và tên cho phép công khai. Người chọn ẩn danh hiện “Người gửi ẩn danh”, không kèm ID tài khoản.
- Lịch sử quyết định, phản hồi duyệt và danh tính thật của người chọn ẩn danh được giữ riêng; không công khai tệp minh chứng hoặc phản hồi quản trị. Thời gian ghi nhận do người gửi nhập là một phần nội dung công khai sau duyệt.
- Nội dung mô tả là phần công khai sau duyệt; biểu mẫu nhắc không đưa thông tin cá nhân của người khác vào phần này.
- URL minh chứng không chứa token. Mỗi yêu cầu tải tệp phải có Bearer token; luồng video hỗ trợ HTTP byte range để tua. Trình phát dừng khi ứng dụng chạy nền hoặc đổi tài khoản.

Lưu trữ và kiểm tra:

- SQLite lưu phản ánh, minh chứng và lịch sử duyệt trong các bảng riêng. Đăng ký thông thường không có quyền kiểm duyệt.
- Tin gửi mới và bổ sung có mã gửi lại để tránh trùng; thao tác bổ sung/duyệt có kiểm tra phiên bản.
- Chỉ `approved` góp vào cảnh báo. Mức tổng hợp là mức cao nhất trong các phản ánh còn công khai; không suy diễn rằng chất lượng phòng đã được xác minh.
- Trình xem MP4 đã được kiểm tra trên Android Emulator qua HTTP có xác thực, bằng dữ liệu QA riêng ngoài cơ sở dữ liệu chính.
- Chưa có bản nháp phản ánh tồn tại sau khi đóng ứng dụng, thông báo push hoặc báo cáo vi phạm tài khoản riêng.

## Kiểm thử

```powershell
rtk proxy python -m unittest discover -s backend -v
rtk proxy flutter test --no-pub
rtk proxy flutter analyze --no-pub
```
