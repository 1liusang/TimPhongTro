# Trọ Tốt

## Chạy bằng Docker Compose

Chạy trong thư mục chứa `compose.yaml` trên Windows, macOS hoặc Linux với Docker Compose.

```sh
docker compose up -d --build --wait
docker compose ps
```

| Dịch vụ | Cách sử dụng |
| --- | --- |
| `backend` | [API trên cổng 8765](http://127.0.0.1:8765/health) phục vụ ứng dụng di động. |
| `dashboard` | [Mở bảng quản trị Trọ Tốt](http://localhost:8080) để quản lý tin đăng, tài khoản, phản ánh, danh mục và nhập tin. |
| `cron` | Tự nhập tin Chợ Tốt trên toàn quốc mỗi 5 giờ, chỉ xét tin trong 5 giờ vừa qua. Mặc định kiểm tra tối đa 200 bản ghi và duyệt ngay tin mới. |

Lượt đầu tiên chạy ở phút kế tiếp khi chưa có lịch sử. Đặt `CHOTOT_PUBLISH=false` trong `.env` trước khi khởi động nếu muốn duyệt thủ công. Xem kết quả bằng `docker compose logs --tail 50 cron`. Dừng cả ba dịch vụ bằng `docker compose stop` để giữ dữ liệu trong volume `trotot_data`.

Ứng dụng di động dành cho người tìm phòng và người đăng tin. Mọi tài khoản đều dùng cùng giao diện trên điện thoại. Các thao tác quản trị chỉ có trên dashboard tại cổng 8080.

## Ứng dụng di động

- Chạm tên địa điểm để đổi mốc hoặc bán kính. Ô tìm kiếm hỗ trợ tiếng Việt có dấu và không dấu. Bộ lọc cho xem số phòng phù hợp trước khi áp dụng.
- Chọn **Bản đồ khu vực** để xem giá và cụm phòng. Chạm cụm để phóng to hoặc chọn từng tin nếu nhiều phòng trùng vị trí.
- Mở ảnh trong chi tiết phòng để phóng to. Tin nhập có liên kết đến nguồn. Tin thành viên hỗ trợ nhắn tin và đặt lịch xem.
- Dùng **Đã lưu**, **Đăng tin**, **Tin nhắn** và **Cá nhân** để xem lại phòng, quản lý tin của mình, lịch hẹn, yêu cầu ở ghép, hồ sơ, cài đặt và phản ánh.

## Dùng dashboard

Mở [dashboard](http://localhost:8080) và đăng nhập bằng số điện thoại, mật khẩu của tài khoản quản trị trong ứng dụng. Tất cả các mục, kể cả Tổng quan và Nhập dữ liệu, đều yêu cầu quyền quản trị. Nếu mở liên kết trực tiếp, bạn sẽ đến đúng mục đó sau khi đăng nhập. Phiên còn hiệu lực cho phép tải lại trang mà không cần nhập lại mật khẩu. Hãy **Đăng xuất** khi dùng xong trên máy tính chung. Với cơ sở dữ liệu mới, xem [cách tạo quản trị viên cục bộ](backend/README.md#quản-trị-duyệt-tin).

| Mục | Thao tác |
| --- | --- |
| [Tin đăng](http://localhost:8080/#inventory) | Tạo tin cho thuê hoặc ở ghép, lọc theo nguồn và trạng thái, xem ảnh và bản đồ, duyệt từng tin hoặc nhiều tin, yêu cầu sửa, ẩn, hiện lại, đóng và xuất CSV. |
| [Tài khoản](http://localhost:8080/#accounts) | Tìm theo tên hoặc số điện thoại, xem tin của thành viên, cảnh báo, khóa và mở khóa kèm lý do. |
| [Phản ánh](http://localhost:8080/#environment) | Xem ảnh hoặc video minh chứng, duyệt, yêu cầu bổ sung, từ chối và gỡ công khai. |
| [Báo cáo tin nhắn](http://localhost:8080/#chat) | Xem các tin nhắn được gửi làm bằng chứng, kiểm tra tài khoản liên quan và phản hồi người báo cáo. |
| [Danh mục](http://localhost:8080/#catalog) | Thêm, sửa, sắp thứ tự và bật hoặc ngừng dùng loại phòng, tiện nghi, nhóm phản ánh và trường học. |
| [Nhập dữ liệu](http://localhost:8080/#imports) | Xem trước nguồn Chợ Tốt hoặc tệp JSON, chọn tin để nhập, tạm dừng lịch, cấu hình khu vực, số tin và chế độ duyệt. |
| [Thống kê](http://localhost:8080/#stats) và [Nhật ký](http://localhost:8080/#activity) | Xem số liệu 7, 30 hoặc 90 ngày theo giờ Việt Nam, lọc thao tác quản trị và tải CSV. |

## Nhập phòng từ Nhà Tốt

Nhấp đúp **[Nhap-phong-Nha-Tot.cmd](Nhap-phong-Nha-Tot.cmd)** trên Windows. Chọn Đà Lạt hoặc toàn quốc, sau đó chọn xem trước, gửi duyệt hoặc duyệt ngay tin mới. Công cụ chạy với máy chủ Docker của dự án. Kéo xuống trong trang chủ để tải lại. Nếu tìm ngoài Đà Lạt, hãy đổi mốc hoặc bỏ giới hạn khoảng cách trong bộ lọc.

Chạy `docker compose run --rm nhatot --dry-run --hours 5` để xem trước toàn quốc mà không ghi tin. Xem [cấu hình cron, lệnh nhập, API đăng tin và quy tắc chống trùng](backend/NHATOT.md).

## Chạy máy chủ trên Windows

Nhấp đúp **[Chay-may-chu.cmd](Chay-may-chu.cmd)** trong thư mục dự án.
Tệp này mở Docker Desktop nếu cần, chạy API, dashboard, cron và kết nối máy ảo Android đang bật.
Khi khởi động lại máy ảo, hãy chạy lại tệp này để nối lại cổng.

- Kiểm tra máy chủ tại [127.0.0.1:8765/health](http://127.0.0.1:8765/health).
- Nhấp đúp **[Dung-may-chu.cmd](Dung-may-chu.cmd)** để dừng. Dữ liệu vẫn nằm trong volume `trotot_data`.
- Xem [hướng dẫn backend](backend/README.md) để chạy bằng lệnh, sao lưu và quản trị.

## Kiểm thử

```sh
python -B -m unittest discover -s backend
flutter test --no-pub
```
