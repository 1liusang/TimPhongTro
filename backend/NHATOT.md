# Đăng tin và nhập phòng Nhà Tốt

## Chạy trên Windows

Nhấp đúp **[Nhap-phong-Nha-Tot.cmd](../Nhap-phong-Nha-Tot.cmd)**. Tệp khởi động Docker, dùng đúng volume của app và kết nối máy ảo Android qua ADB. Chọn **1** để xem trước tin Đà Lạt, **2** để gửi duyệt hoặc **3** để công khai ngay các tin mới trên server thử nghiệm. Các lựa chọn **4**, **5**, **6** thực hiện tương tự cho toàn quốc.

Kéo xuống để làm mới trang chủ. Mặc định app tìm trong bán kính 3 km quanh Đà Lạt. Muốn xem nhiều nơi hơn, đổi mốc hoặc bỏ giới hạn khoảng cách. Với tin ngoài hệ thống, chọn **Xem tin gốc trên Nhà Tốt** để xem thêm ảnh, liên hệ và kiểm tra tình trạng phòng. Vị trí theo nguồn có thể chỉ gần đúng.

## Chạy từ thư mục dự án

Chọn một lệnh phù hợp. Các lệnh sau dùng SQLite của Docker.

```powershell
.\Nhap-phong-Nha-Tot.cmd --dalat --dry-run
.\Nhap-phong-Nha-Tot.cmd --dalat --limit 20
.\Nhap-phong-Nha-Tot.cmd --dalat --limit 20 --publish
.\Nhap-phong-Nha-Tot.cmd --limit 20 --dry-run
```

### Dùng Docker Compose trên Windows, macOS và Linux

Từ thư mục gốc, dựng image và khởi động API. Công cụ `nhatot` đợi API sẵn sàng trước khi truy cập cùng tệp `/data/trotot.sqlite3` trong volume của dự án. Không cần cài Python trên máy.

```powershell
docker compose up -d --build --wait
docker compose run --rm nhatot
```

Lệnh thứ hai mặc định là `--dalat --dry-run`. Khi bạn truyền tham số, Docker Compose thay **toàn bộ** các tham số mặc định. Chọn lệnh phù hợp bên dưới.

| Việc cần làm | Lệnh |
| --- | --- |
| Xem trước toàn quốc | `docker compose run --rm nhatot --dry-run` |
| Đưa tối đa 20 tin Đà Lạt vào hàng chờ duyệt | `docker compose run --rm nhatot --dalat --limit 20` |
| Đưa tối đa 20 tin toàn quốc vào hàng chờ duyệt | `docker compose run --rm nhatot --limit 20` |
| Nhập và duyệt ngay tin Đà Lạt mới | `docker compose run --rm nhatot --dalat --publish` |
| Nhập và duyệt ngay tin toàn quốc mới | `docker compose run --rm nhatot --publish` |

Để xem trước tệp đã lưu trên máy, đặt tệp `rooms.json` ở thư mục hiện tại rồi gắn riêng tệp ở chế độ chỉ đọc. Ví dụ sau dùng PowerShell.

```powershell
docker compose run --rm -v "${PWD}/rooms.json:/input.json:ro" nhatot --input /input.json --dry-run
```

Service `nhatot` thuộc profile `tools`. `docker compose up` mặc định chỉ chạy backend. Khi gọi đích danh `nhatot`, Compose tự kích hoạt service này. Cờ `--rm` dọn container công cụ sau mỗi lần chạy và giữ nguyên dữ liệu. Dùng `docker compose stop` để dừng máy chủ. Tránh `docker compose down -v` vì lệnh đó xóa cả volume.

Nếu chạy Python trực tiếp trên Windows, dùng `python backend/import_nhatot.py --dalat`. Chế độ này ghi vào `backend/trotot.sqlite3`, khác với volume Docker. Dùng `--db` để chọn tệp hoặc `--api` để gửi qua HTTP.

| Tùy chọn | Tác dụng |
| --- | --- |
| `--dalat` | Chỉ lấy thành phố Đà Lạt. Bỏ tùy chọn này để lấy toàn quốc. |
| `--limit 20` | Số bản ghi nguồn tối đa, kể cả bản trùng. Mặc định 20, cho phép 1–200. |
| `--dry-run` | Kiểm tra dữ liệu và trùng mã hoặc nội dung. Chưa tải ảnh, chưa tạo tin. |
| `--publish` | Duyệt và công khai ngay **tin mới**. Chỉ dùng khi đã kiểm tra quyền sử dụng dữ liệu và hình ảnh. |
| `--input` | Đọc JSON dạng `{"ads":[...]}` hoặc mảng tin, hoặc HTML đã lưu chứa `script type="application/json"` có bản ghi phòng. Vẫn cần mạng để tải ảnh mới. |
| `--api` | Gửi từng tin qua HTTP, lấy Bearer token quản trị từ biến môi trường `TROTOT_ADMIN_TOKEN`. Chỉ cho phép HTTP cục bộ hoặc HTTPS. |

Mặc định tin mới chờ duyệt trong **Cá nhân → Quản trị → Duyệt tin đăng**. Nếu đã gửi duyệt rồi, chạy lại với `--publish` vẫn giữ quyết định cũ. Hãy duyệt những tin đó trong app. Công cụ không tự cập nhật giá, không xóa tin vắng mặt trong một lần tải và không tạo lịch chạy nền.

Công cụ dùng danh mục [Nhà Tốt cho thuê phòng trọ](https://www.nhatot.com/thue-phong-tro) qua dữ liệu công khai `gateway.chotot.com/v1/public/ad-listing`, lọc `cg=1050` và `st=u`. Chế độ Đà Lạt dùng `region_v2=9057` và `area_v2=905701`. Dữ liệu có thể thay đổi giữa các lần gọi. Nếu nguồn trả lỗi 403, 429 hoặc 5xx, công cụ báo lỗi và giữ những tin đã ghi thành công. Chờ nguồn phục hồi rồi chạy lại hoặc dùng tệp đã lưu. Các số đếm `read`, `created`, `preview`, `duplicate`, `skipped` và `failed` lần lượt cho biết số dòng đọc, tin mới, tin dự kiến nhập, tin trùng, dòng không đủ dữ liệu và số lỗi.

## API đăng tin thường

Gửi `POST /listings` với `Authorization: Bearer <token>` của người đăng và `Content-Type: application/json`. Thân yêu cầu là `{"listing": {...}}` theo định dạng `PUT /listings/{id}`. Ví dụ PowerShell dưới đây dùng một ảnh thật và token đăng nhập của chính người đăng.

```powershell
$listing = @{
  fields = @{
    title = 'Phòng trọ có cửa sổ gần trường'
    address = 'Đường Bùi Thị Xuân, Đà Lạt'
    price = '2500000'
    area = '20'
    description = 'Phòng có cửa sổ và khu vực nấu ăn riêng.'
    contactName = 'Người đăng'
    phone = $env:TROTOT_CONTACT_PHONE
    availableDate = (Get-Date -Format 'yyyy-MM-dd')
  }
  latitude = 11.953351
  longitude = 108.44026
  photos = @([Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path 'phong.jpg').Path)))
}
$body = @{listing = $listing} | ConvertTo-Json -Depth 5
Invoke-RestMethod -Method Post -Uri 'http://127.0.0.1:8765/listings' -Headers @{Authorization = "Bearer $env:TROTOT_USER_TOKEN"} -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body))
```

Server tự tạo `id` nếu bỏ trống trường này trong JSON, dùng `pending`, `shared=false`, `publicPhone=false` và danh sách tiện nghi rỗng nếu không truyền. Giá theo đồng mỗi tháng, diện tích theo m². Truyền lại đúng mã và nội dung trả về `created=false`. Cùng mã nhưng đổi nội dung trả lỗi 409. Dùng PUT với `revision` để sửa tin. Người đăng thường không thể tự duyệt.

## API nhập tin Nhà Tốt

`POST /admin/imports/nhatot` yêu cầu Bearer token quản trị. Dùng trường `ad` cho một đối tượng nguồn, `photo` cho ảnh bìa JPEG/PNG dạng base64 (tối đa 250 KB và 1024 × 1024), `dryRun` và `publish` là boolean. Khi xem trước, có thể bỏ ảnh. Công cụ chỉ tải ảnh từ HTTPS trên `cdn.chotot.com`, không theo chuyển hướng. Máy chủ tự dựng URL Nhà Tốt bằng địa danh và mã tin. Số liên hệ, mô tả tự do và hồ sơ chủ tin từ nguồn ngoài không được sao chép vào dữ liệu công khai. Người xem vẫn có thể lưu phòng và xem bản đồ.

Ví dụ dùng công cụ làm máy khách HTTP khi đã đăng nhập và đặt `TROTOT_ADMIN_TOKEN` cho phiên hiện tại.

```powershell
python backend/import_nhatot.py --api http://127.0.0.1:8765 --dalat --dry-run
python backend/import_nhatot.py --api http://127.0.0.1:8765 --dalat
```

## Cách nhận diện tin trùng

- Mã `list_id` của Nhà Tốt được lưu cùng nguồn. Tin đăng lại trùng thông tin được ghi nhận thêm mã mới để lần sau vẫn nhận ra.
- Máy chủ so sánh tiêu đề và địa chỉ đã chuẩn hóa, giá, diện tích và loại thuê. Với địa chỉ bắt đầu bằng số nhà, máy chủ cũng so sánh địa chỉ, giá và diện tích khi tên tin thay đổi.
- Ảnh bìa giống hệt và cùng diện tích là một dấu hiệu khác. Với tin có mã người đăng và đường phố, máy chủ đối chiếu thêm mã người đăng, địa chỉ, tọa độ làm tròn và diện tích để phát hiện đổi giá. Bản ghi công khai không chứa mã người đăng gốc.
- SQLite khóa giao dịch ghi từ lúc kiểm tra đến khi lưu. Chỉ mục duy nhất ngăn hai bản nhập trùng. Tin của người dùng đã gửi duyệt trước khi cập nhật server cũng được đưa vào chỉ mục. Bản nháp không giữ chỗ trong chỉ mục.
- Hai căn khác nhau cùng chủ, địa chỉ, diện tích và ghim có thể bị nhận là một. Nếu người đăng thay đồng thời mã, ảnh và các thông tin nhận diện thì vẫn có thể lọt trùng. Không suy ra hai phòng giống nhau chỉ từ tọa độ.

## Kiểm thử

```powershell
python -B -m unittest discover -s backend -p test_nhatot.py -v
flutter test --no-pub test/nhatot_test.dart
```

Bản Android thử song song dùng `com.example.doan.preview`. Cách dựng cho máy ảo x86_64 khi bản cũ có chữ ký khác, từ thư mục dự án với Java và Android SDK đã cấu hình.

```powershell
Push-Location android
try { .\gradlew.bat :app:assembleDebug -PtrototPreview=true -Ptarget-platform=android-x64 }
finally { Pop-Location }
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -e install -r -t build/app/outputs/apk/debug/app-debug.apk
```
