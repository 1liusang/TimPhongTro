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
| `dashboard` | [Mở bảng theo dõi](http://localhost:8080) để xem tình trạng API, lịch chạy, số tin đã thêm và tin trùng. Dashboard chỉ đọc dữ liệu tổng hợp. |
| `cron` | Tự nhập tin Chợ Tốt trên toàn quốc mỗi 5 giờ, chỉ xét tin trong 5 giờ vừa qua. Mặc định kiểm tra tối đa 200 bản ghi và duyệt ngay tin mới. |

Lượt đầu tiên chạy ở phút kế tiếp khi chưa có lịch sử. Đặt `CHOTOT_PUBLISH=false` trong `.env` trước khi khởi động nếu muốn duyệt thủ công. Xem kết quả bằng `docker compose logs --tail 50 cron`. Dừng cả ba dịch vụ bằng `docker compose stop` để giữ dữ liệu trong volume `trotot_data`.

Ứng dụng tìm phòng chạy trên di động. Cổng 8080 chỉ dành cho dashboard vận hành.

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
