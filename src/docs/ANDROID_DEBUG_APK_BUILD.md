# Hướng dẫn build APK debug OurBudget trên Windows

Tài liệu mô tả từ đầu đến cuối cách cài công cụ, cấu hình địa chỉ Backend API, build `app-debug.apk`, cài lên điện thoại Android thật và kiểm tra kết nối tới hệ thống OurBudget. Mọi lệnh và đường dẫn dưới đây được đối chiếu với mã nguồn hiện tại trong repository.

> Tài liệu không chứa mật khẩu, khóa bí mật hay chuỗi kết nối thật. APK chỉ chứa URL backend và khóa **publishable** công khai của Supabase; mật khẩu PostgreSQL, `SUPABASE_SECRET_KEY`, SMTP và nội dung `src/backend/.env` chỉ tồn tại trên máy chủ.

## 1. Kiến trúc kết nối cần hiểu trước khi build

```
Ứng dụng Flutter (APK)
   │
   ├── supabase_flutter ──HTTPS──▶ Supabase Auth (đăng nhập, Google OAuth, phiên)
   │
   └── ApiClient ──HTTP/JSON──▶ PHP API (src/backend/public/index.php)
                                     │
                                     ├── Supabase Auth: xác minh bearer token (/auth/v1/user)
                                     └── PDO pgsql ──▶ Supabase PostgreSQL (dữ liệu ví, danh mục, giao dịch)
```

- Ứng dụng **không** kết nối trực tiếp tới PostgreSQL. Mọi dữ liệu tài chính đi qua PHP API.
- Đăng nhập do Supabase Auth xử lý ở client; PHP API chỉ xác minh token trước khi đọc/ghi dữ liệu.
- APK debug gọi backend bằng HTTP thường trong LAN, nên **phải build cùng địa chỉ IP LAN của máy tính** tại thời điểm build.

## 2. Công cụ cần cài

| Thành phần | Yêu cầu / phiên bản đã kiểm chứng | Ghi chú |
|---|---|---|
| Windows | 10/11 64-bit | Bật virtualization nếu dùng emulator |
| Flutter SDK | Bản có Dart 3.14 trở lên | Project yêu cầu `sdk: ^3.14.0` trong `src/mobile/pubspec.yaml` |
| JDK | 17 trở lên (đã build thành công với JBR 25 của Android Studio) | Gradle dùng `JAVA_HOME` |
| Android SDK | Platform + Build-Tools + Platform-Tools (`adb`) | Cài qua Android Studio SDK Manager hoặc command-line tools |
| Android Studio | Khuyến nghị | Kèm JBR và SDK Manager |
| PHP | 8.2+ với extension `pdo`, `pdo_pgsql`, `openssl`, `curl` | Cho backend API |
| Composer | 2.x | Cài thư viện backend |
| Thiết bị | Điện thoại Android thật, cáp dữ liệu | Debug APK arm64 cho điện thoại phổ biến |
| Mạng | Máy tính và điện thoại **cùng một mạng Wi-Fi/LAN** | Cần cho địa chỉ IP LAN |

Đường dẫn công cụ đã dùng khi kiểm chứng trong repo này (có thể khác trên máy bạn):

- Flutter: `graphify-out\.ourbudget-sdk\flutter\bin\flutter.bat` (tính từ thư mục gốc repo; thư mục `graphify-out/` không được commit)
- JDK: `E:\app\android-studio\jbr`
- Android SDK: `E:\app\android-studio-sdk`
- `adb`: `E:\app\android-studio-sdk\platform-tools\adb.exe`

Kiểm tra nhanh trong PowerShell:

```powershell
flutter --version
flutter doctor -v
java -version
adb version
php -v
php -m | Select-String pdo_pgsql
composer --version
```

Nếu `php -m` không có `pdo_pgsql`, bật extension trong `php.ini` hoặc nạp tạm bằng `-d extension=pdo_pgsql` ở lệnh chạy server (mục 5).

## 3. Thiết lập biến môi trường trên Windows

Mở PowerShell và đặt biến cho phiên hiện tại (thay đường dẫn theo máy bạn):

```powershell
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
$env:ANDROID_SDK_ROOT = 'E:\app\android-studio-sdk'
$env:Path = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:Path"
```

Muốn giữ lâu dài, thêm các biến này trong **System Properties → Environment Variables**, rồi thêm `%JAVA_HOME%\bin`, `%ANDROID_HOME%\platform-tools` và thư mục `bin` của Flutter vào `Path`. Mở lại terminal sau khi đổi.

Chấp nhận license Android SDK (chỉ cần một lần):

```powershell
flutter doctor --android-licenses
```

Nếu `flutter doctor` báo thiếu `cmdline-tools`, cài trong Android Studio: **SDK Manager → SDK Tools → Android SDK Command-line Tools**.

## 4. Vị trí cấu hình địa chỉ Backend API (quan trọng nhất)

### 4.1. Tệp và biến

| Nội dung | Giá trị chính xác |
|---|---|
| Tệp cấu hình | `src/mobile/lib/core/config/api_config.dart` |
| Biến | `API_BASE_URL` (đọc bằng `const String.fromEnvironment('API_BASE_URL')` trong `ApiConfig.baseUrl`) |
| Nơi sử dụng | `src/mobile/lib/app/ourbudget_app.dart` — `ApiClient(const ApiConfig())` |
| Cách truyền | `--dart-define=API_BASE_URL=http://<IP-LAN>:8080` khi `flutter run` hoặc `flutter build apk` |
| Giá trị mặc định | Không có. Nếu thiếu `--dart-define`, `baseUrl` rỗng và ứng dụng báo lỗi cấu hình khi gọi API |
| Quy tắc hợp lệ | Chỉ `http(s)://host:port`, không path/query/user-info. Ứng dụng tự ghép `/api/v1/...` |

`ApiConfig` ném `FormatException('API_BASE_URL phải là địa chỉ gốc HTTP(S).')` nếu URL không hợp lệ, nên đừng thêm `/api/v1` hay dấu `/` thừa vào giá trị.

### 4.2. Cấu hình Supabase (đã có mặc định công khai)

`src/mobile/lib/main.dart` đọc `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` (hoặc `SUPABASE_ANON_KEY` cũ) bằng `String.fromEnvironment`, với giá trị mặc định là project Supabase công khai của OurBudget. Chỉ cần ghi đè khi trỏ sang project khác:

```powershell
flutter build apk --debug `
  --dart-define=API_BASE_URL=http://192.168.10.26:8080 `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
```

Không bao giờ truyền `SUPABASE_SECRET_KEY`, mật khẩu database hay mật khẩu SMTP vào `--dart-define`: mọi `--dart-define` đều nằm trong APK và có thể trích xuất.

### 4.3. Khi nào phải build lại APK

`--dart-define` được biên dịch vào APK. Vì vậy phải build lại khi:

- Đổi IP LAN của máy tính (đổi Wi-Fi, khởi động lại router, cấp phát DHCP mới).
- Đổi cổng backend, đổi từ HTTP sang HTTPS hoặc đổi tên miền.
- Đổi project Supabase.
- Sửa mã Dart, asset, icon, tên ứng dụng.

Không cần build lại khi chỉ sửa backend PHP, dữ liệu Supabase hay khởi động lại server.

## 5. Khởi động Backend API

Từ **thư mục gốc repo** `D:\.system\documents\School\DACN\git`:

```powershell
cd src\backend
composer install
Copy-Item .env.example .env
```

Điền `DB_PASSWORD` và các giá trị `DB_*`/`SUPABASE_*` trong `src/backend/.env` theo [hướng dẫn Backend API](BACKEND_API_SETUP.md). Sau đó chạy server, giữ cửa sổ này mở:

```powershell
php -d extension=pdo_pgsql -S 0.0.0.0:8080 -t src/backend/public src/backend/router.php
```

- `0.0.0.0` để điện thoại trong LAN gọi được; nếu chỉ test trên máy, dùng `127.0.0.1:8080`.
- Kiểm tra trên máy tính: `Invoke-RestMethod http://127.0.0.1:8080/api/v1/health`
- Kết quả đúng có dạng `{"data":{"status":"ok","database":"ok","schema":"..."},"meta":{"request_id":"..."}}`.
- Nếu `database` không phải `ok`, sửa `.env`/migration trước khi build APK.

Nếu health trả `503` và log có `PDOException`, kiểm tra `DB_HOST` trong `.env`. Host trực tiếp `db.<project-ref>.supabase.co` thường chỉ có bản ghi IPv6; máy không có IPv6 sẽ không kết nối được. Dùng Session pooler (`aws-1-ap-southeast-1.pooler.supabase.com`, `DB_USERNAME=postgres.<project-ref>`, cổng `5432`) theo [Thiết lập Backend API](BACKEND_API_SETUP.md#4-cấu-hình-env-cho-supabasepostgresql).

## 6. Tìm IPv4 LAN của máy tính

Cách 1 — PowerShell (chính xác nhất):

```powershell
Get-NetIPAddress -AddressFamily IPv4 |
  Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } |
  Select-Object IPAddress, InterfaceAlias
```

Cách 2 — Command Prompt:

```powershell
ipconfig
```

Chọn địa chỉ IPv4 của adapter đang kết nối Wi-Fi/LAN (ví dụ `192.168.10.26` hoặc `172.240.8.148`; **đây chỉ là ví dụ**, máy bạn sẽ khác). Bỏ qua `127.0.0.1`, `169.254.x.x` và adapter ảo (VMware, VirtualBox, WSL, VPN) nếu không dùng chúng.

Kiểm tra điện thoại gọi được backend trước khi build: mở trình duyệt điện thoại, vào

```
http://<IP-LAN>:8080/api/v1/health
```

Thấy `"database":"ok"` là đường mạng đã thông. Nếu không mở được, xử lý firewall ở mục 8 trước.

## 7. Build APK debug

Luôn build **một mình**, không chạy song song `flutter test`, `flutter analyze` hay build khác, vì Gradle + Dart cùng lúc dễ hết bộ nhớ trên máy 16 GB.

### 7.1. Cài dependency và kiểm tra

```powershell
cd .\src\mobile
flutter pub get
flutter analyze
```

### 7.2. Build cho điện thoại thật trong LAN

```powershell
flutter build apk --debug --target-platform android-arm64 `
  --dart-define=API_BASE_URL=http://192.168.10.26:8080
```

Thay `192.168.10.26` bằng IPv4 tìm ở mục 6.

Ghi chú:

- `--target-platform android-arm64` tạo APK chỉ cho điện thoại 64-bit, dung lượng nhỏ hơn. Bỏ cờ này nếu cần APK dùng chung cho nhiều kiến trúc.
- APK debug cho phép HTTP thường nhờ `src/mobile/android/app/src/debug/res/xml/network_security_config.xml`. Bản release **bắt buộc HTTPS**: task `checkReleaseEndpoints` trong `src/mobile/android/app/build.gradle.kts` sẽ chặn build release nếu `API_BASE_URL` không phải HTTPS công khai.
- Nếu Gradle báo hết bộ nhớ/paging file, xem mục 11.

### 7.3. Kết quả build

APK nằm tại:

```
src/mobile/build/app/outputs/flutter-apk/app-debug.apk
```

Đường dẫn tuyệt đối trong repo này:

```
D:\.system\documents\School\DACN\git\src\mobile\build\app\outputs\flutter-apk\app-debug.apk
```

Kiểm tra tệp tồn tại và thời gian tạo:

```powershell
Get-Item .\src\mobile\build\app\outputs\flutter-apk\app-debug.apk |
  Select-Object FullName, @{n='MB'; e={[math]::Round($_.Length/1MB,1)}}, LastWriteTime
```

## 8. Cài APK lên điện thoại

### 8.1. Cài qua cáp USB + adb (khuyến nghị khi test)

1. Trên điện thoại: **Cài đặt → Giới thiệu điện thoại**, chạm **Số bản dựng** 7 lần để bật **Tùy chọn nhà phát triển**; bật **Gỡ lỗi USB**.
2. Cắm cáp dữ liệu, mở khóa máy, xác nhận hộp thoại **Cho phép gỡ lỗi USB**.
3. Kiểm tra thiết bị và cài:

```powershell
$adb = 'E:\app\android-studio-sdk\platform-tools\adb.exe'
& $adb devices -l
& $adb -s <ID_THIET_BI> install -r .\src\mobile\build\app\outputs\flutter-apk\app-debug.apk
```

Khi ADB báo `Success`, mở **OurBudget** trên điện thoại.

Nếu muốn dùng cáp nhưng vẫn gọi backend qua `127.0.0.1`, dùng `adb reverse` và build với `API_BASE_URL=http://127.0.0.1:8080`:

```powershell
& $adb -s <ID_THIET_BI> reverse tcp:8080 tcp:8080
```

### 8.2. Cài bằng cách chép tệp

Chép `app-debug.apk` vào thư mục **Download** của điện thoại (chọn chế độ **Truyền tệp** khi cắm USB), rồi mở bằng ứng dụng **Tệp**, chọn **Cài đặt** và cấp quyền cài từ nguồn này cho ứng dụng quản lý tệp.

### 8.3. Cài đè bản cũ

APK debug ký bằng debug keystore của máy build. Nếu điện thoại đã có bản OurBudget ký bằng khóa khác, ADB báo `INSTALL_FAILED_UPDATE_INCOMPATIBLE`: gỡ bản cũ trước (mất dữ liệu cục bộ) hoặc build/cài bằng cùng khóa.

## 9. Yêu cầu mạng và firewall

1. Điện thoại và máy tính cùng một mạng Wi-Fi/LAN; nhiều router bật **AP isolation** sẽ chặn thiết bị gọi nhau — tắt tính năng này khi test.
2. Backend phải lắng nghe `0.0.0.0:8080` (không phải `127.0.0.1:8080`).
3. Mở inbound TCP 8080 trên Windows (PowerShell **quyền Administrator**):

```powershell
New-NetFirewallRule -DisplayName "OurBudget PHP API 8080" -Direction Inbound `
  -Protocol TCP -LocalPort 8080 -Action Allow -Profile Private -RemoteAddress LocalSubnet
```

Nếu mạng đang ở profile **Public**, chuyển sang **Private** hoặc thêm `-Profile Private,Public` khi test (không dùng cho mạng công cộng).

4. Chỉ dùng HTTP trong LAN để test. Không mở cổng 8080 ra Internet; khi triển khai thật phải dùng HTTPS.
5. Nếu backend chạy trong Docker/WSL, cần map cổng ra host và dùng IP host, không dùng IP nội bộ container.

## 10. Luồng kiểm tra sau khi cài

1. Điện thoại mở `http://<IP-LAN>:8080/api/v1/health` → `status: ok`, `database: ok`.
2. Mở OurBudget → màn hình đăng nhập.
3. **Đăng ký** hoặc **Đăng nhập** bằng email/mật khẩu, hoặc **Đăng nhập Google**.
   - Tài khoản mới cần xác minh email (Supabase Auth gửi thư xác minh) trước khi API dữ liệu cho phép truy cập.
4. Sau khi đăng nhập, mở **Trang chủ**, **Lịch sử**, **Quản lý ví**, **Danh mục thu/chi** để kiểm tra dữ liệu tải từ API.
5. Tạo thử một giao dịch chi; nếu lưu thành công và số dư thay đổi, chuỗi Flutter → PHP API → Supabase PostgreSQL đã hoạt động.

## 11. Lỗi thường gặp và cách xử lý

| Hiện tượng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| `flutter` không được nhận | Chưa thêm SDK vào `Path` | Dùng đường dẫn đầy đủ tới `flutter.bat` hoặc thêm `<flutter-sdk>\bin` vào `Path` |
| `Unable to locate Android SDK` | Thiếu `ANDROID_HOME`/`ANDROID_SDK_ROOT` | Đặt biến môi trường trỏ tới thư mục SDK, mở terminal mới |
| `Unsupported class file major version` / lỗi Gradle | `JAVA_HOME` trỏ JDK quá cũ | Dùng JDK 17+ (JBR của Android Studio), đặt lại `JAVA_HOME` |
| `SDK location not found` / thiếu license | Chưa cài platform hoặc chưa accept license | `flutter doctor --android-licenses`, cài Platform/Build-Tools |
| Build dừng với `os::commit_memory failed` / `paging file is too small` / `OutOfMemoryError` | Hết RAM/commit charge do chạy song song hoặc daemon cũ | Đóng ứng dụng nặng, `cd src\mobile; .\android\gradlew.bat --stop`, build lại một mình; tăng paging file Windows nếu còn lặp |
| `checkReleaseEndpoints` báo cần HTTPS | Build `--release` với IP/HTTP | Dùng HTTPS công khai cho release; debug dùng HTTP trong LAN |
| App mở nhưng mọi request lỗi cấu hình | Thiếu `--dart-define=API_BASE_URL` | Build lại kèm `--dart-define` đúng |
| App báo không tải được dữ liệu, `/health` trên máy tính vẫn OK | Điện thoại không tới được IP/cổng | Kiểm tra cùng mạng, IP trong APK, firewall, AP isolation |
| Điện thoại mở `http://<IP>:8080` bị timeout | Backend chỉ nghe `127.0.0.1` | Chạy lại với `-S 0.0.0.0:8080` |
| `401 unauthenticated` | Thiếu/hết hạn token, hoặc bị thay bởi lần đăng nhập mới | Đăng nhập lại |
| `403 email_unverified` | Tài khoản chưa xác minh email | Xác minh email rồi đăng nhập lại |
| Google Sign-In không quay lại app | Thiếu/sai cấu hình redirect `com.ourbudget.ourbudget://auth-callback` | Kiểm tra OAuth redirect và intent-filter trong `AndroidManifest.xml`; thêm SHA-1 (nếu dùng cấu hình native) |
| `503 service_unavailable` / `auth_unavailable` | Backend thiếu `DB_PASSWORD`, sai `SUPABASE_*`, không có mạng tới Supabase | Kiểm tra `.env`, log PHP, kết nối Internet |
| `503` + `PDOException`, log ghi `could not translate host name` hoặc timeout | `DB_HOST=db.<ref>.supabase.co` không có IPv4 trên mạng hiện tại | Chuyển sang Session pooler và thêm project-ref vào `DB_USERNAME` (mục 5) |
| `429 rate_limited` | Gọi quá nhiều lần | Chờ theo header `Retry-After` |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Khác khóa ký | Gỡ bản cũ hoặc cài bằng cùng keystore |
| ADB `unauthorized` | Chưa xác nhận gỡ lỗi USB | Mở khóa máy, xác nhận hộp thoại, cắm lại cáp |
| APK cũ vẫn dùng IP trước | Không build lại sau khi IP đổi | Build lại với `API_BASE_URL` mới (mục 4.3) |

Xem log ứng dụng tại `src/logs/backend-php.log` và đối chiếu theo `meta.request_id`. Log truy cập của máy chủ phát triển vẫn xuất ra cửa sổ chạy `php -S`.

## 12. Bảo mật

- Không commit `src/backend/.env`, `src/backend/config/local.php`, `src/backend/vendor/`, `src/backend/storage/`, `src/mobile/storage/secret/` (OAuth client secret) hay bất kỳ keystore/`key.properties` nào.
- APK chỉ nên chứa: URL backend LAN/HTTPS và Supabase **publishable** key.
- Không dùng chung APK debug chứa IP LAN ra ngoài nhóm phát triển.
- Debug APK bật HTTP cleartext; chỉ dùng để test trong mạng tin cậy.

## 13. Tự động hóa bằng PowerShell (chạy một lần)

Đoạn script dưới đây gộp các bước ở mục 3, 5, 6, 7 và 8: đặt biến môi trường, tìm IPv4, khởi động backend nếu chưa chạy, chờ `/health` báo `database: ok`, build APK với đúng IP rồi cài lên điện thoại nếu ADB thấy thiết bị. Chạy trong PowerShell 5.1 trở lên tại thư mục gốc repo.

```powershell
# 0. Dừng ngay khi một lệnh quan trọng lỗi
$ErrorActionPreference = 'Stop'

# 1. Về thư mục gốc repo
$repoRoot = 'D:\.system\documents\School\DACN\git'
Set-Location $repoRoot

# 2. Trỏ tới công cụ đã cài (sửa theo máy bạn)
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:Path = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:Path"
$flutter = Join-Path $repoRoot 'graphify-out\.ourbudget-sdk\flutter\bin\flutter.bat'

# 3. Lấy IPv4 của Wi-Fi (hoặc Ethernet) — bỏ qua adapter ảo WSL/VPN
$LanIp = (Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias 'Wi-Fi' -ErrorAction SilentlyContinue).IPAddress
if (-not $LanIp) {
    $LanIp = (Get-NetIPAddress -AddressFamily IPv4 |
        Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notmatch 'vEthernet|Loopback' } |
        Select-Object -First 1).IPAddress
}
if (-not $LanIp) { throw 'Không tìm thấy IPv4 LAN. Kiểm tra kết nối Wi-Fi/LAN.' }
Write-Host "IPv4 dùng để build: $LanIp"

# 4. Khởi động backend nếu cổng 8080 chưa có tiến trình nghe
if (-not (Get-NetTCPConnection -LocalPort 8080 -State Listen -ErrorAction SilentlyContinue)) {
    Start-Process php -ArgumentList '-S','0.0.0.0:8080','-t','src/backend/public','src/backend/router.php' `
        -WorkingDirectory (Get-Location) -WindowStyle Hidden `
        -RedirectStandardOutput 'src\logs\backend-stdout.log' `
        -RedirectStandardError  'src\logs\backend-stderr.log'
}

# 5. Chờ backend kết nối được PostgreSQL (tối đa khoảng 40 giây)
$health = $null
foreach ($attempt in 1..20) {
    try {
        $health = Invoke-RestMethod 'http://127.0.0.1:8080/api/v1/health' -TimeoutSec 5
        if ($health.data.database -eq 'ok') { break }
    } catch { }
    Start-Sleep -Seconds 2
}
if ($health.data.database -ne 'ok') {
    throw 'Backend chưa kết nối được PostgreSQL. Xem src\logs\backend-php.log và mục 11.'
}
Write-Host "Backend OK, schema=$($health.data.schema)"

# 6. Build APK trỏ tới IP LAN vừa tìm
Set-Location .\src\mobile
& $flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get thất bại.' }
& $flutter analyze
if ($LASTEXITCODE -ne 0) { throw 'flutter analyze phát hiện lỗi.' }
& $flutter build apk --debug --target-platform android-arm64 --dart-define="API_BASE_URL=http://${LanIp}:8080"
if ($LASTEXITCODE -ne 0) { throw 'flutter build apk thất bại.' }

# 7. Kiểm tra APK
$apk = Join-Path (Get-Location) 'build\app\outputs\flutter-apk\app-debug.apk'
Get-Item $apk | Select-Object FullName, @{n='MB'; e={[math]::Round($_.Length/1MB,1)}}, LastWriteTime

# 8. Cài lên điện thoại nếu ADB thấy thiết bị
$adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
$device = (& $adb devices) | Select-String 'device$' | Select-Object -First 1
if ($device) {
    & $adb install -r $apk
} else {
    Write-Host 'Không có thiết bị ADB nào ở trạng thái device — bỏ qua bước cài.'
}
```

Giải thích từng lệnh:

| Lệnh / khối lệnh | Việc nó làm | Vì sao cần |
|---|---|---|
| `$ErrorActionPreference = 'Stop'` | Biến lỗi PowerShell thành lỗi dừng script | Tránh build tiếp khi bước trước đã hỏng |
| `$repoRoot = '...\git'` + `Set-Location $repoRoot` | Đưa phiên làm việc về gốc repo | Mọi đường dẫn tương đối bên dưới tính từ đây |
| `$env:JAVA_HOME`, `$env:ANDROID_HOME`, `$env:ANDROID_SDK_ROOT` | Trỏ Gradle/Flutter tới JDK và Android SDK | Thiếu biến này Gradle báo `Unable to locate Android SDK` hoặc sai phiên bản Java |
| `$env:Path = "...;$env:Path"` | Thêm `java`, `adb` và công cụ vào PATH của phiên | Gọi được `adb`, `java` mà không cần đường dẫn đầy đủ |
| `$flutter = Join-Path $repoRoot 'graphify-out\...\flutter.bat'` | Chọn đúng SDK Flutter của repo bằng đường dẫn tuyệt đối | Máy có thể có nhiều bản Flutter; đường dẫn tuyệt đối vẫn đúng sau khi `Set-Location` sang `src\mobile` |
| `Get-NetIPAddress ... -InterfaceAlias 'Wi-Fi'` | Lấy IPv4 của adapter đang dùng | IP này được biên dịch vào APK; lấy sai adapter (WSL/VPN) thì điện thoại không gọi được backend |
| `Get-NetTCPConnection -LocalPort 8080` | Kiểm tra đã có server nghe cổng 8080 chưa | Tránh chạy hai tiến trình PHP tranh cổng |
| `Start-Process php -ArgumentList '-S','0.0.0.0:8080',...` | Chạy PHP built-in server ở chế độ nền | `0.0.0.0` cho phép điện thoại trong LAN gọi vào |
| `-RedirectStandardOutput/-RedirectStandardError` | Ghi log server vào `src/logs/` | Không mất log khi cửa sổ nền đóng; đối chiếu `request_id` khi lỗi |
| `Invoke-RestMethod .../api/v1/health` | Gọi health check | Xác nhận API chạy **và** kết nối được PostgreSQL trước khi build |
| `foreach ($attempt in 1..20) { ... Start-Sleep 2 }` | Thử lại tối đa 20 lần, cách 2 giây | Supabase/pooler có thể cần vài giây để nhận kết nối đầu tiên |
| `& $flutter pub get` | Cài dependency theo `pubspec.lock` | Thiếu bước này build sẽ tự chạy và có thể lỗi mạng |
| `& $flutter analyze` | Phân tích tĩnh mã Dart | Chặn build khi còn lỗi biên dịch rõ ràng |
| `& $flutter build apk ... --dart-define="API_BASE_URL=http://${LanIp}:8080"` | Build APK debug arm64 với IP LAN hiện tại | `--dart-define` là cách duy nhất truyền `API_BASE_URL` vào APK |
| `Get-Item $apk` | In đường dẫn, dung lượng, thời gian tạo APK | Xác nhận build thật sự tạo tệp mới |
| `& $adb devices` + `& $adb install -r $apk` | Liệt kê thiết bị và cài đè APK | Kiểm tra nhanh trên máy thật; `-r` giữ dữ liệu ứng dụng |

Lưu ý khi dùng script:

- Nếu adapter tên khác `Wi-Fi` (ví dụ `Ethernet`), sửa `-InterfaceAlias` hoặc bỏ tham số để dùng nhánh dự phòng.
- Script **không** mở firewall. Chạy lệnh `New-NetFirewallRule` ở mục 9 một lần bằng PowerShell quyền Administrator.
- Script không chứa mật khẩu; backend đọc `src/backend/.env`. Không dán nội dung `.env` vào script hay commit.
- Nếu health trả `503` kèm `PDOException` trong `src/logs/backend-php.log`, nguyên nhân thường là host `db.<project-ref>.supabase.co` không phân giải được IPv4. Đổi `DB_HOST`/`DB_USERNAME` sang Session pooler như mô tả trong [Thiết lập Backend API](BACKEND_API_SETUP.md#4-cấu-hình-env-cho-supabasepostgresql) rồi chạy lại script.
- Máy 16 GB không nên chạy script này song song với `flutter test` hay Android Studio đang build; xem mục 11 nếu Gradle hết bộ nhớ.

## 14. Checklist ngắn

- [ ] `flutter doctor -v` không còn lỗi chặn build Android.
- [ ] `php -v` ≥ 8.2 và `php -m` có `pdo_pgsql`.
- [ ] Backend chạy `0.0.0.0:8080`, `/api/v1/health` trả `database: ok`.
- [ ] Đã lấy IPv4 LAN đúng adapter Wi-Fi/LAN.
- [ ] Điện thoại mở được `http://<IP-LAN>:8080/api/v1/health`.
- [ ] `flutter pub get` và `flutter analyze` sạch.
- [ ] Build `--debug --dart-define=API_BASE_URL=http://<IP-LAN>:8080` thành công.
- [ ] Có tệp `src/mobile/build/app/outputs/flutter-apk/app-debug.apk`.
- [ ] Cài và đăng nhập được, tải được ví/danh mục/giao dịch.
