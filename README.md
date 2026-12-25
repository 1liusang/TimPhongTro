# Trọ Tốt

## Chạy bằng Docker Compose

Chạy từ thư mục chứa `compose.yaml`. Lệnh đầu khởi động API trên [127.0.0.1:8765](http://127.0.0.1:8765/health). Lệnh thứ hai xem trước phòng Đà Lạt, không tạo tin.

```sh
docker compose up -d --build --wait
docker compose run --rm nhatot
```

Để nhập tin Đà Lạt vào hàng chờ duyệt, chạy `docker compose run --rm nhatot --dalat --limit 20`. Thêm `--publish` để duyệt ngay các tin mới. Dừng API bằng `docker compose stop`. Dữ liệu vẫn nằm trong volume `trotot_data`.

## Nhập phòng từ Nhà Tốt

Nhấp đúp **[Nhap-phong-Nha-Tot.cmd](Nhap-phong-Nha-Tot.cmd)** trên Windows. Chọn Đà Lạt hoặc toàn quốc, sau đó chọn xem trước, gửi duyệt hoặc duyệt ngay tin mới. Công cụ chạy với máy chủ Docker của dự án. Kéo xuống trong trang chủ để tải lại. Nếu tìm ngoài Đà Lạt, hãy đổi mốc hoặc bỏ giới hạn khoảng cách trong bộ lọc.

Xem [cách chạy bằng lệnh, API đăng tin và điều kiện chống trùng](backend/NHATOT.md).

## Chạy máy chủ trên Windows

Nhấp đúp **[Chay-may-chu.cmd](Chay-may-chu.cmd)** trong thư mục dự án.
Tệp này mở Docker Desktop nếu cần, chạy API và kết nối máy ảo Android đang bật.
Khi khởi động lại máy ảo, hãy chạy lại tệp này để nối lại cổng.

- Kiểm tra máy chủ tại [127.0.0.1:8765/health](http://127.0.0.1:8765/health).
- Nhấp đúp **[Dung-may-chu.cmd](Dung-may-chu.cmd)** để dừng. Dữ liệu vẫn nằm trong volume `trotot_data`.
- Xem [hướng dẫn backend](backend/README.md) để chạy bằng lệnh, sao lưu và quản trị.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
