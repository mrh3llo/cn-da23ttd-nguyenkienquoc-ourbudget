# Build APK debug OurBudget trên Windows

APK debug dùng địa chỉ backend PHP truyền qua `API_BASE_URL` lúc build. Cho điện thoại và máy tính vào cùng mạng Wi-Fi/LAN tin cậy. Mỗi khi IPv4 máy tính thay đổi, khởi động lại PHP với IP mới và build lại APK. [Các lệnh chạy từng dòng](#6-chạy-từng-dòng)

## 1. Chuẩn bị

- Cài Flutter theo phiên bản dự án, Android SDK có Platform-Tools, và JDK tương thích với Android Gradle Plugin. Máy này dùng Flutter SDK trong `graphify-out/`, Android SDK tại `E:\app\android-studio-sdk` và JDK đi kèm Android Studio tại `E:\app\android-studio\jbr`. Thư mục `graphify-out/` là dữ liệu cục bộ. Nếu một bản checkout thiếu SDK này, dùng Flutter đã cài trên máy và thêm thư mục `bin` vào `PATH`.
- Cài PHP có `pdo_pgsql`, cài dependency backend bằng `composer install` trong `src/backend/` nếu thiếu `vendor/autoload.php`, và cấu hình `.env` theo [hướng dẫn Backend API](backend-api-setup.md). Giữ `.env` hiện tại khi chạy lại quy trình.
- Chạy các khối trong PowerShell. Khi gọi một đường dẫn nằm trong biến như `$Flutter`, dùng toán tử `&`. Các tùy chọn như `--debug` và `--dart-define` thuộc cùng một dòng với lệnh Flutter. Nếu lệnh báo lỗi, kiểm tra lỗi trước khi chạy dòng tiếp theo.

## 2. Chạy Backend API trong cửa sổ A

Vào gốc kho, xem các card mạng có gateway rồi chọn IPv4 của Wi-Fi hoặc Ethernet mà điện thoại có thể truy cập. Nếu máy hiện nhiều card, bỏ qua adapter ảo hoặc VPN. Ví dụ tại lúc kiểm tra là `192.168.1.176`.

```powershell
Set-Location 'D:\.system\documents\School\DACN\git'
Get-NetIPConfiguration | Where-Object IPv4DefaultGateway | Select-Object InterfaceAlias, @{Name='IPv4';Expression={$_.IPv4Address.IPAddress}}
$LanIp = Read-Host 'Nhap IPv4 cua Wi-Fi hoac Ethernet'
```

Chuyển vào `src/backend/` để `public` và `router.php` được tìm tương đối từ đúng thư mục. Giữ cửa sổ này mở trong lúc kiểm thử. Nếu PHP báo cổng 8080 đang bận, kiểm tra server đang chạy và dùng lại nếu đúng backend OurBudget.

```powershell
Set-Location .\src\backend
php -S "${LanIp}:8080" -t public router.php
```

## 3. Kiểm tra API và chuẩn bị Flutter trong cửa sổ B

Mở một PowerShell khác, vào gốc kho và nhập cùng IPv4. Health phải trả `status=ok` và `database=ok`. Nếu trả `503`, xem log ở `src/logs/backend-php.log` và kiểm tra cấu hình PostgreSQL trong hướng dẫn backend.

```powershell
Set-Location 'D:\.system\documents\School\DACN\git'
$LanIp = Read-Host 'Nhap IPv4 cua Wi-Fi hoac Ethernet'
(Invoke-RestMethod "http://${LanIp}:8080/api/v1/health" -TimeoutSec 15).data
```

Tìm lệnh Flutter rồi đặt đường dẫn SDK trong phiên PowerShell hiện tại. Sửa hai đường dẫn `E:\app\...` nếu SDK của bạn nằm chỗ khác.

```powershell
$Flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source; if (-not $Flutter) { $Flutter = (Resolve-Path '.\graphify-out\.ourbudget-sdk\flutter\bin\flutter.bat' -ErrorAction Stop).Path }
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
if (Test-Path '.\graphify-out\.ourbudget-sdk\pub-cache') { $env:PUB_CACHE = (Resolve-Path '.\graphify-out\.ourbudget-sdk\pub-cache').Path }
```

Các tùy chọn dưới đây giảm mức dùng bộ nhớ của Java/Gradle trên máy này và chuyển báo cáo JVM `hs_err_pid*.log` vào `src/logs/`. Chúng áp dụng cho phiên build hiện tại.

```powershell
$JvmLogDir = (New-Item -ItemType Directory -Force -Path '.\src\logs').FullName
$env:JAVA_TOOL_OPTIONS = "-XX:ActiveProcessorCount=2 -Xss512k -XX:+UseSerialGC -XX:TieredStopAtLevel=1 `"-XX:ErrorFile=$JvmLogDir\hs_err_pid%p.log`""
$env:JAVA_OPTS = '-Xms16m -Xmx128m'
$env:GRADLE_OPTS = '"-Dorg.gradle.jvmargs=-Xms64m -Xmx1024m -XX:MaxMetaspaceSize=400m -XX:ReservedCodeCacheSize=64m"'
& $Flutter --version
```

## 4. Build APK debug

Từ cửa sổ B, chuyển vào thư mục chứa `pubspec.yaml`, chạy `pub get` và build. Đối số `--dart-define` được truyền nguyên vẹn trong một cặp dấu ngoặc kép. `${LanIp}` tách tên biến khỏi dấu `:` trong URL.

```powershell
Set-Location .\src\mobile
& $Flutter pub get
& $Flutter build apk --debug "--dart-define=API_BASE_URL=http://${LanIp}:8080"
Get-Item '.\build\app\outputs\flutter-apk\app-debug.apk' | Select-Object FullName, Length, LastWriteTime
```

Chờ dòng `Built ... app-debug.apk` rồi kiểm tra thời điểm cập nhật tệp. Đường dẫn từ gốc kho là `src/mobile/build/app/outputs/flutter-apk/app-debug.apk`. Build này dùng cấu hình Supabase công khai sẵn có trong app. Khi đổi dự án Auth, dùng `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` tương ứng. Thông tin đăng nhập cơ sở dữ liệu và khóa bí mật chỉ đặt ở backend.

## 5. Cài và kiểm thử trên điện thoại

Mở `http://IP-MÁY-TÍNH:8080/api/v1/health` trong trình duyệt điện thoại để kiểm tra đường mạng trước khi đăng nhập. Nếu máy tính truy cập được nhưng điện thoại không truy cập được, kiểm tra hai thiết bị cùng mạng, cấu hình cô lập thiết bị của Wi-Fi và quyền cho PHP qua Windows Firewall trên mạng riêng.

Bạn có thể chép APK vào điện thoại để cài. Để cài qua USB, bật USB debugging, xác nhận hộp thoại trên điện thoại và chạy các lệnh sau từ cửa sổ B đang ở `src/mobile/`. Chạy lệnh cài khi ADB hiện một thiết bị ở trạng thái `device`.

```powershell
$Adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
& $Adb devices
& $Adb install -r '.\build\app\outputs\flutter-apk\app-debug.apk'
```

`adb install -r` cài đè và giữ dữ liệu khi chữ ký khớp. Nếu máy có nhiều thiết bị, chỉ định serial bằng `& $Adb -s SERIAL install -r '.\build\app\outputs\flutter-apk\app-debug.apk'`. Xem thêm cách kết nối [qua USB hoặc emulator](install-ourbudget-android.md).

## 6. Chạy từng dòng

Chạy lần lượt trong hai cửa sổ PowerShell. Phần cài qua USB là tùy chọn.

Cửa sổ A · Vào gốc kho

```powershell
Set-Location 'D:\.system\documents\School\DACN\git'
```

Xem IPv4 của card mạng đang dùng

```powershell
Get-NetIPConfiguration | Where-Object IPv4DefaultGateway | Select-Object InterfaceAlias, @{Name='IPv4';Expression={$_.IPv4Address.IPAddress}}
```

Nhập IPv4 vừa chọn

```powershell
$LanIp = Read-Host 'Nhap IPv4 cua Wi-Fi hoac Ethernet'
```

Vào thư mục backend

```powershell
Set-Location .\src\backend
```

Chạy PHP và giữ cửa sổ A mở

```powershell
php -S "${LanIp}:8080" -t public router.php
```

Cửa sổ B · Vào gốc kho

```powershell
Set-Location 'D:\.system\documents\School\DACN\git'
```

Nhập đúng IPv4 đã dùng ở cửa sổ A

```powershell
$LanIp = Read-Host 'Nhap IPv4 cua Wi-Fi hoac Ethernet'
```

Kiểm tra API và PostgreSQL

```powershell
(Invoke-RestMethod "http://${LanIp}:8080/api/v1/health" -TimeoutSec 15).data
```

Tìm Flutter trong PATH hoặc SDK cục bộ

```powershell
$Flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source; if (-not $Flutter) { $Flutter = (Resolve-Path '.\graphify-out\.ourbudget-sdk\flutter\bin\flutter.bat' -ErrorAction Stop).Path }
```

Đặt đường dẫn JDK

```powershell
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
```

Đặt đường dẫn Android SDK

```powershell
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
```

Đồng bộ biến Android SDK

```powershell
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
```

Dùng Pub cache cục bộ nếu có

```powershell
if (Test-Path '.\graphify-out\.ourbudget-sdk\pub-cache') { $env:PUB_CACHE = (Resolve-Path '.\graphify-out\.ourbudget-sdk\pub-cache').Path }
```

Tạo thư mục log

```powershell
$JvmLogDir = (New-Item -ItemType Directory -Force -Path '.\src\logs').FullName
```

Đặt tùy chọn JVM và đường dẫn báo cáo lỗi

```powershell
$env:JAVA_TOOL_OPTIONS = "-XX:ActiveProcessorCount=2 -Xss512k -XX:+UseSerialGC -XX:TieredStopAtLevel=1 `"-XX:ErrorFile=$JvmLogDir\hs_err_pid%p.log`""
```

Giới hạn bộ nhớ Java launcher

```powershell
$env:JAVA_OPTS = '-Xms16m -Xmx128m'
```

Giới hạn bộ nhớ Gradle daemon

```powershell
$env:GRADLE_OPTS = '"-Dorg.gradle.jvmargs=-Xms64m -Xmx1024m -XX:MaxMetaspaceSize=400m -XX:ReservedCodeCacheSize=64m"'
```

Kiểm tra Flutter

```powershell
& $Flutter --version
```

Vào thư mục ứng dụng

```powershell
Set-Location .\src\mobile
```

Lấy dependency

```powershell
& $Flutter pub get
```

Build APK debug theo IP LAN

```powershell
& $Flutter build apk --debug "--dart-define=API_BASE_URL=http://${LanIp}:8080"
```

Xem đường dẫn và thời điểm tạo APK

```powershell
Get-Item '.\build\app\outputs\flutter-apk\app-debug.apk' | Select-Object FullName, Length, LastWriteTime
```

Lấy đường dẫn ADB nếu cài qua USB

```powershell
$Adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
```

Kiểm tra thiết bị nếu cài qua USB

```powershell
& $Adb devices
```

Cài đè APK nếu thiết bị hiện trạng thái device

```powershell
& $Adb install -r '.\build\app\outputs\flutter-apk\app-debug.apk'
```

## 7. Xử lý lỗi thường gặp

| Lỗi | Cách xử lý |
| --- | --- |
| `flutter` không được nhận diện | Xác nhận `flutter.bat` tồn tại và dùng `& $Flutter --version`. Nếu cần, gán `$Flutter` bằng đường dẫn tuyệt đối của `flutter.bat` đã cài. |
| `No pubspec.yaml file found` | Chạy `Get-Location` và chuyển vào `src/mobile/` trước các lệnh Flutter. |
| PowerShell báo lỗi tại `--dart-define` hoặc hiện `>>` | Nhấn `Ctrl+C` để thoát dòng đang chờ và sao chép lại toàn bộ lệnh build trên một dòng. |
| `No Android SDK found` | Kiểm tra `ANDROID_HOME` và `ANDROID_SDK_ROOT` trỏ đến thư mục SDK. Chạy `& $Flutter doctor -v` để kiểm tra công cụ và `& $Flutter doctor --android-licenses` nếu còn license chưa chấp nhận. |
| `Directory public does not exist` | Chạy PHP từ `src/backend/` với `-t public router.php`. |
| `Gradle build daemon disappeared` | Kiểm tra báo cáo JVM trong `src/logs/`. Nếu máy thiếu bộ nhớ, đóng các ứng dụng nặng và thử lại với tùy chọn ở mục 3. Có thể dừng daemon bằng `.\gradlew.bat --stop` từ `src/mobile/android/` trước khi thử lại. |
| `Picked up JAVA_TOOL_OPTIONS` | Đây là thông báo JVM đọc cấu hình. Xem dòng lỗi của Gradle và mã thoát `$LASTEXITCODE` để xác định kết quả build. |

