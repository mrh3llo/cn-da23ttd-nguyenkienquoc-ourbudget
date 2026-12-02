# Build APK debug kết nối backend trên Render

Hướng dẫn này tạo APK Android debug của OurBudget và cấu hình ứng dụng gọi backend PHP đang chạy trên Render qua HTTPS. Không cần chạy PHP hoặc cùng mạng Wi-Fi với máy tính khi dùng app.

## 1. Chuẩn bị backend trên Render

1. Deploy repository lên Render dưới dạng **Web Service**, chọn runtime **Docker**. Dockerfile nằm ở thư mục gốc repository; để **Root Directory** trống và dùng `Dockerfile Path` mặc định `./Dockerfile`.
2. Thêm các biến môi trường sau trong mục **Environment** của Render. Lấy thông tin kết nối database từ Supabase Dashboard; không đưa mật khẩu vào APK hoặc commit vào repository.

   | Biến | Giá trị |
   | --- | --- |
   | `DB_HOST` | Host PostgreSQL hoặc Supabase Pooler |
   | `DB_PORT` | Cổng của host/pooler đã chọn |
   | `DB_DATABASE` | Tên database, thường là `postgres` |
   | `DB_USERNAME` | Tên người dùng database/pooler |
   | `DB_PASSWORD` | Mật khẩu database |
   | `DB_SSLMODE` | `require` |
   | `SUPABASE_URL` | URL dự án Supabase, ví dụ `https://<project-ref>.supabase.co` |
   | `SUPABASE_PUBLISHABLE_KEY` | Publishable key của cùng dự án Supabase |

   Nếu dùng Pooler, nhập đúng host, port và username do Supabase cấp; không tự thay port/username. Backend bật SSL và PDO emulate prepares để tương thích Transaction Pooler.

3. Chờ service có trạng thái **Live**. URL backend Render là `https://ourbudget.onrender.com`.
4. Trong **Settings → Health Check Path**, đặt `/api/v1/health`. Endpoint này không yêu cầu đăng nhập và trả HTTP 200 để kiểm tra web service đang phản hồi. Nó không kết nối hoặc kiểm tra database; vì vậy phản hồi thành công không chứng minh cấu hình database đã đúng.

## 2. Kiểm tra URL Render

Mở PowerShell tại thư mục gốc repository. Thay URL ví dụ bên dưới bằng URL thực tế của Web Service. Dùng origin HTTPS, không thêm `/api/v1` hay dấu `/` cuối.

```powershell
Set-Location 'D:\.system\documents\School\DACN\git'
$ApiBaseUrl = 'https://ourbudget.onrender.com'
if ($ApiBaseUrl -notmatch '^https://[^/]+$') { throw 'Nhập URL gốc HTTPS của Render, không thêm path hoặc dấu / cuối.' }
Invoke-RestMethod "$ApiBaseUrl/api/v1/health" -TimeoutSec 120
```

Kết quả mong đợi có `data.status` là `ok` và HTTP 200. Trên gói Render có sleep khi không hoạt động, request đầu tiên có thể cần thời gian để service khởi động. Nếu endpoint không trả 200, kiểm tra trạng thái deploy và log của service trong Render trước khi build APK.

## 3. Cấu hình công cụ Android

Đặt đường dẫn SDK cho phiên PowerShell hiện tại. Các đường dẫn dưới đây phù hợp máy đã cài Android Studio tại `E:\app`; sửa lại nếu SDK/JDK của bạn ở vị trí khác. Nếu Flutter đã có trong `PATH`, không cần dùng SDK Flutter cục bộ.

```powershell
$Flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source
if (-not $Flutter) { $Flutter = (Resolve-Path '.\graphify-out\.ourbudget-sdk\flutter\bin\flutter.bat' -ErrorAction Stop).Path }
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
& $Flutter --version
```

Nếu dự án cần tải dependency, chạy `pub get` trong thư mục ứng dụng:

```powershell
Set-Location .\src\mobile
& $Flutter pub get
```

## 4. Build APK debug dùng Render

`API_BASE_URL` phải là origin HTTPS của Render. App tự thêm `/api/v1` vào các endpoint. Cấu hình `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` trong APK phải thuộc cùng dự án Supabase mà backend được cấu hình sử dụng.

```powershell
$SupabaseUrl = 'https://<project-ref>.supabase.co'
$SupabasePublishableKey = Read-Host 'Nhập Supabase publishable key'
& $Flutter build apk --debug `
  "--dart-define=API_BASE_URL=$ApiBaseUrl" `
  "--dart-define=SUPABASE_URL=$SupabaseUrl" `
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=$SupabasePublishableKey"
```

Publishable key là khóa dành cho client; không dùng `service_role`, secret key, hoặc `DB_PASSWORD` trong lệnh build. Nếu không truyền hai biến Supabase, app dùng giá trị mặc định đã khai báo trong mã nguồn; chỉ giữ mặc định nếu chúng đúng với dự án cần dùng.

APK được tạo tại `src/mobile/build/app/outputs/flutter-apk/app-debug.apk`. Xác nhận tệp mới được tạo:

```powershell
Get-Item '.\build\app\outputs\flutter-apk\app-debug.apk' | Select-Object FullName, Length, LastWriteTime
```

## 5. Cài và kiểm tra trên điện thoại

Có thể chép APK sang điện thoại để cài thủ công. Để cài qua USB, bật USB debugging, xác nhận quyền trên điện thoại và chạy từ `src/mobile/`:

```powershell
$Adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
& $Adb devices
& $Adb install -r '.\build\app\outputs\flutter-apk\app-debug.apk'
```

Mở app, đăng nhập và thử tải dữ liệu để kiểm tra toàn bộ luồng app → Render API → Supabase. Health check chỉ xác nhận HTTP service; lỗi database hoặc migration cần xem log Render. Nếu endpoint hoạt động trên máy nhưng app không kết nối được, kiểm tra lại URL được truyền qua `API_BASE_URL` và build lại APK.

## 6. Xử lý lỗi thường gặp

| Lỗi | Cách xử lý |
| --- | --- |
| Health check không trả HTTP 200 | Kiểm tra service **Live**, URL HTTPS và log deploy/runtime trên Render. |
| Health trả 200 nhưng API báo `503` | Health không kiểm tra database. Kiểm tra các biến `DB_*`, thông tin Pooler, `DB_SSLMODE=require`, migration và log Render. |
| Đăng nhập Supabase thất bại | Đảm bảo `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` trong APK khớp với dự án Supabase đã cấu hình ở Render; build lại sau khi đổi. |
| API trả `401 unauthenticated` | Đăng nhập lại trong app để lấy access token mới. |
| APK gọi nhầm backend cũ | Kiểm tra `API_BASE_URL` của lệnh build. Đây là giá trị compile-time; sửa biến sau khi build không thay đổi APK đã tạo. |
| `flutter` không được nhận diện | Kiểm tra `flutter.bat` trong `PATH` hoặc chỉ rõ đường dẫn `flutter.bat` trong `$Flutter`. |
| `No pubspec.yaml file found` | Chuyển vào `src/mobile/` trước khi chạy lệnh Flutter. |
| `No Android SDK found` | Kiểm tra `ANDROID_HOME` và `ANDROID_SDK_ROOT`, sau đó chạy `& $Flutter doctor -v`. |
| PowerShell báo lỗi ở `--dart-define` | Chạy nguyên khối lệnh build để dấu nối dòng backtick không bị tách hoặc có ký tự sau backtick. |
