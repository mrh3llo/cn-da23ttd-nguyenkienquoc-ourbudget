# Hướng dẫn build APK Debug — OurBudget kết nối backend Render

Tài liệu hướng dẫn tạo, cài và kiểm tra APK **debug** của ứng dụng Flutter OurBudget, gọi backend PHP đã triển khai trên Render qua HTTPS. Áp dụng cho Windows, PowerShell và Android Studio. Khi dùng APK này, điện thoại không cần chạy PHP, không cần chung mạng Wi-Fi với máy tính.

> Các phiên bản, đường dẫn và URL dưới đây được đọc trực tiếp từ repository và máy phát triển ngày 02/12/2026. Tài liệu **không thực hiện build**; hãy chạy lại các bước kiểm tra khi đổi SDK, dependency hoặc backend.

## 0. Thông tin cấu hình đã xác minh

| Hạng mục | Giá trị | Nguồn |
| --- | --- | --- |
| Flutter | 3.50.1 stable | `flutter --version` |
| Dart | 3.14.0 | `flutter --version`, `pubspec.yaml` (`sdk: ^3.14.0`) |
| Flutter SDK (máy này) | `D:\.system\documents\School\DACN\git\graphify-out\.ourbudget-sdk\flutter` | `src/mobile/android/local.properties` |
| JDK | JBR 25.0.4.1 của Android Studio | `E:\app\android-studio\jbr\release` |
| Java compile/target | 17 | `android/app/build.gradle.kts` (`compileOptions`) |
| Gradle | 9.5.0 | `android/gradle/wrapper/gradle-wrapper.properties` |
| Android Gradle Plugin | 9.3.1 | `android/settings.gradle.kts` |
| Kotlin | 2.4.20 | `android/settings.gradle.kts` |
| compileSdk / targetSdk / minSdk | 36 / 36 / 24 | Flutter 3.50.1 (`FlutterExtension.kt`) |
| NDK | 28.2.13676358 | Flutter 3.50.1; đã cài trong SDK |
| Android SDK (máy này) | `E:\app\android-studio-sdk` | `local.properties` |
| Build Tools | 36.0.0 | `E:\app\android-studio-sdk\build-tools` |
| applicationId / namespace | `com.ourbudget.ourbudget` | `android/app/build.gradle.kts` |
| Tên hiển thị | `OurBudget` | `android/app/src/main/AndroidManifest.xml` |
| Phiên bản ứng dụng | `1.1.2+4` (versionName `1.1.2`, versionCode `4`) | `pubspec.yaml` |
| Backend Render | `https://ourbudget.onrender.com` | Kiểm tra HTTP ngày 02/12/2026; xem mục 3 |
| APK debug | `src/mobile/build/app/outputs/flutter-apk/app-debug.apk` | Flutter |

APK debug dùng đúng `applicationId` của bản release. Vì vậy không cài được APK debug và APK release cùng lúc nếu hai bản ký bằng khóa khác nhau; xem mục 11 và [hướng dẫn release](GUIDES-007-ANDROID-RELEASE-BUILD.md).

## Cơ chế cấu hình backend

Ứng dụng không đọc `.env` và không có màn hình cấu hình URL. Địa chỉ API được truyền **lúc build/run** bằng `--dart-define` rồi nhúng vào APK:

- `lib/core/config/api_config.dart` đọc `String.fromEnvironment('API_BASE_URL')`, chỉ chấp nhận URL gốc `http(s)://host`, không có path/query/fragment, rồi tự ghép `/api/v1`.
- `lib/main.dart` đọc `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY`, có giá trị mặc định trỏ tới dự án Supabase hiện tại.
- Không có biến môi trường runtime: sửa URL sau khi build **không** làm APK đổi backend; phải build lại.
- Không đưa `DB_PASSWORD`, `SUPABASE_SECRET_KEY`, mật khẩu SMTP hay bất kỳ bí mật backend nào vào lệnh build hoặc mã Flutter.

```text
Điện thoại → APK debug (API_BASE_URL) → Render HTTPS → API PHP → Supabase PostgreSQL
```

---

# Phần I — Build bằng PowerShell

## 1. Kiểm tra môi trường

Mở **Windows PowerShell** (không cần quyền Administrator). Đặt biến cho phiên hiện tại; thay đường dẫn nếu máy bạn cài ở vị trí khác.

```powershell
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:PATH"

$Flutter = 'D:\.system\documents\School\DACN\git\graphify-out\.ourbudget-sdk\flutter\bin\flutter.bat'
if (-not (Test-Path $Flutter)) {
  $Flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source
}
if (-not $Flutter) { throw 'Không tìm thấy flutter.bat. Cài Flutter hoặc sửa biến $Flutter.' }
```

Kiểm tra từng thành phần:

```powershell
& $Flutter --version
& $Flutter doctor -v
& "$env:JAVA_HOME\bin\java.exe" -version
& "$env:JAVA_HOME\bin\keytool.exe" -help
& "$env:ANDROID_HOME\platform-tools\adb.exe" version
```

Kết quả mong đợi:

- `Flutter 3.50.1 • channel stable`, `Dart 3.14.0`.
- `flutter doctor` có dấu `[✓]` cho Flutter, Android toolchain và Android Studio. Nếu báo thiếu license, chạy `& $Flutter doctor --android-licenses` và trả lời `y`.
- `openjdk version "25.0.4.1"` từ JBR. Máy này có thêm JDK 27 trong `PATH` (`C:\Program Files\Common Files\Oracle\Java\javapath`); **luôn đặt `JAVA_HOME` như trên** để Gradle dùng JBR của Android Studio, tránh lệch phiên bản JDK/Gradle.
- `keytool` in danh sách lệnh; `adb version` in `Android Debug Bridge version ...`.
- Nếu `flutter doctor` báo `Android SDK file not found`, kiểm tra lại `ANDROID_HOME` và biến `sdk.dir` trong `src/mobile/android/local.properties`.

`flutter doctor -v` có thể mất vài phút ở lần đầu. Chỉ cần xử lý các mục `[✗]` liên quan Flutter/Android; cảnh báo về Chrome, Visual Studio hay thiết bị không ảnh hưởng APK Android.

## 2. Mở PowerShell đúng thư mục dự án

Mọi lệnh Flutter phải chạy trong thư mục có `pubspec.yaml`:

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile'
Get-Location
Test-Path '.\pubspec.yaml'
```

Kết quả mong đợi: `True`. Nếu chạy ở thư mục gốc repository, Flutter báo `No pubspec.yaml file found`.

## 3. Cấu hình ứng dụng gọi backend Render

URL backend đang dùng: `https://ourbudget.onrender.com`. Đây là origin HTTPS, không có `/api/v1` và không có dấu `/` cuối.

Kiểm tra backend trước khi build:

```powershell
$ApiBaseUrl = 'https://ourbudget.onrender.com'
if ($ApiBaseUrl -notmatch '^https://[^/]+$') {
  throw 'API_BASE_URL phải là origin HTTPS, không thêm path hoặc dấu / cuối.'
}
Invoke-RestMethod "$ApiBaseUrl/api/v1/health" -TimeoutSec 120
```

Kết quả đã quan sát ngày 02/12/2026:

```json
{
  "data": { "status": "ok", "database": "not_checked", "schema": "not_checked" },
  "meta": { "request_id": "..." }
}
```

`status: ok` xác nhận web service phản hồi HTTP 200. Phiên bản backend đang chạy trên Render trả `database: not_checked`; endpoint này **không kiểm tra** kết nối PostgreSQL hay migration. Vì vậy health 200 chưa chứng minh app tải được dữ liệu; phải đăng nhập và tải dữ liệu thật ở mục 12.

Render có thể tạm ngủ với gói miễn phí. Request đầu tiên có thể chậm hơn 25 giây; `Invoke-RestMethod -TimeoutSec 120` chờ được. Từ bản `1.1.2+4`, app chờ tối đa 15 giây kết nối và 30 giây phản hồi (`lib/core/network/api_client.dart`), rồi thử lại một lần cho yêu cầu GET nên lần mở đầu không còn báo lỗi mạng ngay.

## 4. Biến môi trường và tệp cấu hình

| Tham số | Bắt buộc | Ý nghĩa |
| --- | --- | --- |
| `API_BASE_URL` | Có | Origin HTTPS của backend Render, ví dụ `https://ourbudget.onrender.com`. App tự thêm `/api/v1`. |
| `SUPABASE_URL` | Không | URL dự án Supabase. Mặc định trong `lib/main.dart`; chỉ truyền khi backend dùng dự án khác. |
| `SUPABASE_PUBLISHABLE_KEY` | Không | Publishable key cùng dự án Supabase. Đây là khóa client, được phép nằm trong APK; không dùng `service_role`/secret key. |
| `DEMO_MODE` | Không | Chỉ dùng dữ liệu giả, không gọi backend. Không bật khi kiểm tra Render. |

Tệp liên quan:

- `lib/core/config/api_config.dart`: đọc và kiểm tra `API_BASE_URL`.
- `lib/main.dart`: đọc cấu hình Supabase.
- `android/app/src/main/AndroidManifest.xml`: có `INTERNET` và `ACCESS_NETWORK_STATE`.
- `android/app/src/debug/res/xml/network_security_config.xml`: bản debug cho phép HTTP thường để test LAN, nhưng với Render phải dùng HTTPS.
- Không có `.env` cho Flutter; không sửa `local.properties` để chứa URL API.

## 5. Làm sạch build cũ khi cần

Chỉ chạy khi đổi cấu hình Gradle, resource Android, dependency hoặc gặp lỗi build cũ:

```powershell
& $Flutter clean
```

Lệnh này xóa `build/` và `.dart_tool/`, không xóa mã nguồn, `pubspec.yaml` hay khóa ký. Sau đó phải chạy lại `pub get`. Không chạy `flutter clean` khi một build khác đang chạy.

## 6. Cài dependency Flutter

```powershell
& $Flutter pub get
```

Kết quả mong đợi: `Got dependencies!` hoặc `Resolving dependencies...`. Nếu lỗi mạng, kiểm tra proxy/DNS rồi chạy lại; không sửa `pubspec.lock` thủ công.

## 7. Phân tích tĩnh và chạy kiểm thử

```powershell
& $Flutter analyze
& $Flutter test
```

Kết quả mong đợi:

- `No issues found!`
- `All tests passed!` cho toàn bộ test trong `test/`. Số lượng test có thể thay đổi theo mã nguồn; điều kiện đạt là không có test thất bại.

Máy ít RAM có thể chạy `& $Flutter test --concurrency=1` để tránh hết bộ nhớ. Không chạy `integration_test/` trong bước này: các test đó cần thiết bị/máy ảo và backend thử có database `_test`, không nên trỏ vào Render đang chứa dữ liệu thật.

## 8. Build APK debug

```powershell
$ApiBaseUrl = 'https://ourbudget.onrender.com'

& $Flutter build apk --debug `
  "--dart-define=API_BASE_URL=$ApiBaseUrl"
```

- Không có dấu cách quanh dấu `=` trong `--dart-define`.
- Giữ nguyên khối lệnh khi copy; mỗi dấu `` ` `` phải ở cuối dòng, không có ký tự sau nó.
- Nếu backend dùng dự án Supabase khác mặc định, thêm hai tham số:

```powershell
& $Flutter build apk --debug `
  "--dart-define=API_BASE_URL=$ApiBaseUrl" `
  "--dart-define=SUPABASE_URL=https://<project-ref>.supabase.co" `
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>"
```

- Thiết bị thật thường chỉ cần ARM64 và APK nhỏ hơn: thêm `--target-platform android-arm64`. Không dùng cờ này nếu muốn cài lên máy ảo x86_64.
- Lần build đầu tải Gradle/dependency nên có thể mất vài phút. Kết quả cuối có dòng `✓ Built build\app\outputs\flutter-apk\app-debug.apk`.

## 9. Vị trí và tên APK

```powershell
Get-Item '.\build\app\outputs\flutter-apk\app-debug.apk' |
  Format-List FullName, Length, LastWriteTime
```

| Thuộc tính | Giá trị |
| --- | --- |
| Thư mục | `D:\.system\documents\School\DACN\git\src\mobile\build\app\outputs\flutter-apk\` |
| Tên tệp | `app-debug.apk` |
| Kích thước | Lớn hơn bản release vì chứa Dart VM/JIT; không dùng con số cố định |

APK debug ký bằng debug keystore tự sinh của máy (`%USERPROFILE%\.android\debug.keystore`). Không phân phối APK này.

## 10. Kết nối điện thoại Android và bật USB debugging

1. Trên điện thoại: **Settings → About phone**, bấm **Build number** 7 lần để mở **Developer options**.
2. Bật **USB debugging**; với Xiaomi/Redmi bật thêm **Install via USB** và **USB debugging (Security settings)** nếu có.
3. Cắm cáp USB, chọn chế độ **File transfer/MTP** nếu điện thoại hỏi; chấp nhận hộp thoại **Allow USB debugging** trên điện thoại.
4. Kiểm tra trên máy tính:

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" devices -l
```

Kết quả mong đợi có một dòng dạng:

```text
<R40M...>   device product:... model:... device:... transport_id:1
```

- `unauthorized`: mở khóa điện thoại, chấp nhận hộp thoại RSA; nếu không hiện, chạy `adb kill-server`, rút cắm lại cáp.
- `offline`: đổi cáp/cổng USB, cài driver OEM (Samsung/Xiaomi/…), bật lại USB debugging.
- Không có thiết bị: kiểm tra cáp truyền dữ liệu (không phải cáp chỉ sạc) và **Device Manager** trên Windows.

Có thể dùng máy ảo thay điện thoại: tạo trong **Device Manager** của Android Studio, khởi động rồi kiểm tra `adb devices`. URL Render dùng được từ máy ảo vì không phải địa chỉ loopback.

## 11. Cài APK

Cài qua ADB (giữ dữ liệu của bản debug cũ nếu cùng khóa ký):

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" install -r '.\build\app\outputs\flutter-apk\app-debug.apk'
```

Kết quả mong đợi: `Success`.

Cài thủ công: chép `app-debug.apk` sang điện thoại, mở bằng trình quản lý tệp và cho phép **Install unknown apps** cho ứng dụng quản lý tệp.

Nếu gặp `INSTALL_FAILED_UPDATE_INCOMPATIBLE`, máy đang có bản release (hoặc bản debug ký bằng khóa khác). Gỡ bản cũ mới cài được:

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" uninstall com.ourbudget.ourbudget
& "$env:ANDROID_HOME\platform-tools\adb.exe" install '.\build\app\outputs\flutter-apk\app-debug.apk'
```

Gỡ ứng dụng sẽ xóa phiên đăng nhập và dữ liệu lưu trên máy; dữ liệu tài chính vẫn nằm trên Supabase, đăng nhập lại để tải về. Không gỡ nếu chỉ cài đè bản debug cùng khóa (`install -r` đã đủ).

## 12. Kiểm tra kết nối backend Render

1. Mở app, đăng ký/đăng nhập bằng tài khoản thật.
2. Vào Trang chủ, Ví, Giao dịch; dữ liệu phải tải được. Lỗi `Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.` là lỗi mạng/timeout, không phải lỗi đăng nhập.
3. Kiểm tra API độc lập từ PowerShell:

```powershell
Invoke-RestMethod 'https://ourbudget.onrender.com/api/v1/health' -TimeoutSec 120
try { Invoke-RestMethod 'https://ourbudget.onrender.com/api/v1/budgets' -TimeoutSec 60 } catch {
  $_.Exception.Response.StatusCode.value__
}
```

Kết quả mong đợi: health `status: ok`; `/budgets` không có token trả `401` (route tồn tại). Nếu `/budgets` trả `404`, bản deploy trên Render chưa có route tương ứng — kiểm tra commit đang deploy.

4. Xem log thiết bị khi app báo lỗi:

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" logcat -s flutter
```

5. Đối chiếu **Logs** của service trên Render. Mỗi phản hồi lỗi có `meta.request_id`; tìm mã này trong log để biết lỗi đến từ app, Render hay database.

6. Kiểm tra URL đã nhúng đúng: tên service/URL trong lệnh build phải khớp; đổi URL phải build lại. Không kiểm tra bằng cách sửa biến môi trường sau khi cài.

## 13. Build lại sau khi sửa mã nguồn

Sau khi sửa Dart/Android, chạy lại từ `src/mobile/`:

```powershell
& $Flutter analyze
& $Flutter build apk --debug "--dart-define=API_BASE_URL=https://ourbudget.onrender.com"
& "$env:ANDROID_HOME\platform-tools\adb.exe" install -r '.\build\app\outputs\flutter-apk\app-debug.apk'
```

- Sửa UI/logic Dart: build lại là đủ, không cần `flutter clean`.
- Đổi `API_BASE_URL`, dependency, resource, `build.gradle.kts`, manifest: chạy `flutter clean`, `flutter pub get` rồi build lại.
- Đổi tên/phiên bản ứng dụng: xem mục **Application Versioning** trong [hướng dẫn release](GUIDES-007-ANDROID-RELEASE-BUILD.md); APK debug cũng lấy `versionName`/`versionCode` từ `pubspec.yaml`.

---

# Phần II — Build bằng Android Studio

## 1. Mở đúng thư mục dự án

**File → Open**, chọn `D:\.system\documents\School\DACN\git\src\mobile` (thư mục chứa `pubspec.yaml`), không chọn `src/mobile/android`. Android Studio nhận dự án Flutter khi plugin Flutter/Dart đã bật.

## 2. Kiểm tra Flutter SDK và Android SDK

1. **File → Settings** (Ctrl+Alt+S) → **Languages & Frameworks → Flutter**: đặt **Flutter SDK path** = `D:\.system\documents\School\DACN\git\graphify-out\.ourbudget-sdk\flutter`.
2. **Languages & Frameworks → Android SDK**: **Android SDK location** = `E:\app\android-studio-sdk`.
3. **Build, Execution, Deployment → Build Tools → Gradle**: **Gradle JDK** chọn JBR của Android Studio (`E:\app\android-studio\jbr`, JDK 25.0.4.1); không chọn JDK 27 ngoài PATH.
4. Trong **SDK Manager** kiểm tra đã cài **Android 16 (API 36)**, **Build-Tools 36.0.0**, **NDK 28.2.13676358**, **Android SDK Command-line Tools**. Dự án dùng `compileSdk`/`targetSdk` 36 và NDK do Flutter 3.50.1 chỉ định.
5. Kiểm tra `src/mobile/android/local.properties` có `flutter.sdk` và `sdk.dir` đúng. Tệp này do máy sinh, đã bị `.gitignore`, không commit.

## 3. Cấu hình ứng dụng gọi Render

Android Studio không có ô cấu hình URL API riêng cho Flutter; URL được truyền qua **Additional run args** của run configuration:

1. **Run → Edit Configurations…**
2. Chọn cấu hình Flutter của `main.dart` (hoặc **Add New Configuration → Flutter**).
3. **Dart entrypoint**: `lib/main.dart`.
4. **Additional run args**: nhập một dòng

```text
--dart-define=API_BASE_URL=https://ourbudget.onrender.com
```

5. Nếu backend dùng dự án Supabase khác mặc định, thêm `--dart-define=SUPABASE_URL=...` và `--dart-define=SUPABASE_PUBLISHABLE_KEY=...` vào cùng ô, cách nhau bằng dấu cách.
6. **Apply → OK**.

Cấu hình này chỉ áp dụng khi bấm **Run/Debug**. Mục **Build → Flutter → Build APK** không truyền `Additional run args`, nên APK tạo từ menu đó không có `API_BASE_URL` và app không gọi được Render. Muốn tạo tệp APK có URL, dùng **Terminal** tích hợp (mục 7) hoặc lệnh PowerShell ở Phần I.

## 4. Đồng bộ dependency

Mở **View → Tool Windows → Terminal** (terminal đã ở đúng thư mục dự án) và chạy:

```powershell
flutter pub get
```

Hoặc bấm thông báo **Pub get** khi Android Studio phát hiện `pubspec.yaml` thay đổi. Sau đó **File → Sync Project with Gradle Files** nếu IDE chưa tự đồng bộ. Quá trình sync tải Gradle 9.5.0 và AGP 9.3.1 ở lần đầu; cần mạng và vài phút.

## 5. Chọn build variant và tham số môi trường

- Dự án không khai báo product flavor; biến thể native mặc định là `debug` và `release` trong **View → Tool Windows → Build Variants** (module `app`).
- Chế độ build của Flutter do run configuration quyết định: **Run** mặc định là debug; không cần sửa `buildTypes` trong `build.gradle.kts`.
- Tham số môi trường (Render URL, Supabase) nằm trong **Additional run args** như mục 3; không thêm file `.env`, không sửa `AndroidManifest.xml` để chứa URL.

## 6. Kết nối thiết bị

1. Bật **Developer options → USB debugging** trên điện thoại, cắm cáp, chấp nhận **Allow USB debugging**.
2. Mở **Device Manager** (biểu tượng điện thoại trên thanh công cụ) để kiểm tra thiết bị đã hiện; hoặc tạo/chạy máy ảo Android.
3. Chọn thiết bị trong dropdown cạnh nút **Run**.
4. Nếu thiết bị không hiện, mở Terminal và chạy `adb devices -l`; xử lý như mục 10 Phần I.

## 7. Build APK debug bằng Android Studio

1. Chọn cấu hình đã đặt **Additional run args** và thiết bị đích.
2. Bấm **Run** (Shift+F10). Android Studio gọi Flutter build debug kèm `--dart-define`, cài và mở app trên thiết bị.
3. Lần build đầu chạy Gradle sync, tải dependency và biên dịch; theo dõi **Build** window. Kết quả `BUILD SUCCESSFUL` và app tự mở.
4. Flutter tạo APK debug tại `build/app/outputs/flutter-apk/app-debug.apk` trong lúc Run. Đây là tệp đã chứa URL Render.

Nếu cần một tệp APK riêng (gửi máy khác, cài thủ công), dùng **View → Tool Windows → Terminal** trong Android Studio:

```powershell
flutter build apk --debug "--dart-define=API_BASE_URL=https://ourbudget.onrender.com"
```

Lý do: **Build → Flutter → Build APK** không có chỗ nhập `--dart-define`; dùng menu này sẽ tạo APK thiếu URL API.

## 8. Tìm APK đã tạo

Trong Android Studio, mở **Terminal** và chạy:

```powershell
Get-Item '.\build\app\outputs\flutter-apk\app-debug.apk' | Format-List FullName, Length, LastWriteTime
```

Hoặc mở thư mục bằng File Explorer:

```powershell
explorer '.\build\app\outputs\flutter-apk'
```

Thư mục `build/` bị ẩn khỏi chế độ xem **Android** của Project window; chuyển Project window sang **Project** hoặc dùng đường dẫn trên.

## 9. Cài và kiểm tra trên thiết bị

- Bấm **Run** đã cài app; nếu cần cài lại tệp APK:

```powershell
adb install -r '.\build\app\outputs\flutter-apk\app-debug.apk'
```

- Khi gặp xung đột chữ ký, xử lý như mục 11 Phần I.
- Mở app, đăng nhập, tải dữ liệu. Theo dõi **View → Tool Windows → Logcat**, lọc tag `flutter` để xem lỗi mạng/API.

## 10. Xác minh API từ Android Studio

1. Mở **Logcat**, chọn thiết bị và tiến trình `com.ourbudget.ourbudget`.
2. Thao tác đăng nhập và mở danh sách ví/giao dịch; không có exception `network_unavailable`/`ApiException` là kết nối ổn.
3. Mở **Terminal** trong Android Studio, chạy lại health check bằng `Invoke-RestMethod` như mục 3 để tách lỗi app khỏi lỗi backend.
4. Mở dashboard Render → service → **Logs**, đối chiếu thời điểm và `request_id` nếu app báo lỗi.
5. Nếu đổi URL backend, sửa **Additional run args**, build lại; URL là giá trị compile-time.

---

# Khắc phục sự cố

| Hiện tượng | Nguyên nhân thường gặp | Cách kiểm tra | Cách xử lý |
| --- | --- | --- | --- |
| `flutter` không được nhận diện | Flutter không có trong `PATH` | `Get-Command flutter.bat` | Dùng đường dẫn tuyệt đối tới `flutter.bat` như mục 1, hoặc thêm `...\flutter\bin` vào `PATH`. |
| `flutter doctor` báo thiếu Android toolchain/license | Chưa cài SDK/command-line tools hoặc chưa chấp nhận license | `flutter doctor -v` | Cài trong SDK Manager; chạy `flutter doctor --android-licenses`. |
| `java`/`keytool` sai phiên bản | `PATH` trỏ JDK 27 thay vì JBR | `java -version`, `$env:JAVA_HOME` | Đặt `JAVA_HOME` = `E:\app\android-studio\jbr` và thêm `$env:JAVA_HOME\bin` đầu `PATH`. |
| Gradle sync/build lỗi phiên bản JDK | Gradle/AGP không chạy với JDK đang chọn | Log Gradle ghi `Unsupported class file major version` | Giữ Gradle 9.5.0/AGP 9.3.1, chọn Gradle JDK là JBR 25; không tự nâng JDK/Gradle. |
| `No Android SDK found` / `SDK location not found` | Thiếu `ANDROID_HOME` hoặc `sdk.dir` | `flutter doctor -v`, `local.properties` | Đặt biến môi trường và `sdk.dir=E\:\\app\\android-studio-sdk`. |
| `No pubspec.yaml file found` | Chạy sai thư mục | `Get-Location` | `Set-Location` vào `src/mobile`. |
| `pub get` lỗi tải package | Mạng/proxy hoặc phiên bản Dart không khớp | Đọc lỗi, kiểm tra `sdk: ^3.14.0` | Sửa mạng/proxy, dùng Flutter 3.50.1; không sửa `pubspec.lock` bằng tay. |
| Build lỗi biên dịch Dart/Java | Mã nguồn hoặc dependency lỗi | `flutter analyze`, log Gradle | Sửa theo thông báo; chạy `flutter clean` + `pub get` nếu cache lỗi. |
| Build lỗi `resource ... not found` sau khi xóa resource | Cache build cũ | Log `aapt2` | `flutter clean`, `flutter pub get`, build lại. |
| PowerShell tách dòng `--dart-define` | Có khoảng trắng sau dấu `` ` `` | Lỗi tham số không mong đợi | Giữ nguyên khối lệnh, backtick ở cuối dòng; hoặc viết lệnh trên một dòng. |
| APK vẫn gọi backend cũ | `API_BASE_URL` compile-time | Xem lại lệnh build gần nhất | Build lại với URL mới; cài đè APK mới. |
| App báo `Không kết nối được máy chủ` | Mạng, timeout, Render ngủ hoặc URL sai | Health check, Logcat, Render Logs | Thử lại sau cold start; kiểm tra Wi-Fi/4G; đối chiếu URL; app chờ 15 s kết nối/30 s phản hồi và thử lại GET một lần. |
| Health 200 nhưng API 503 | `database: not_checked`; DB/migration lỗi | Render Logs, biến `DB_*` | Sửa cấu hình DB trên Render; health không kiểm tra DB. |
| Render trả 404 cho route đang có trong mã | Service deploy commit cũ | So route với log/commit | Deploy lại đúng commit/branch. |
| API trả 401 | Chưa đăng nhập/phiên hết hạn | Response `error.code` | Đăng nhập lại; token được gửi qua `Authorization: Bearer`. |
| API trả 403 `email_unverified` | Tài khoản chưa xác minh email | Thông báo trong app | Xác minh email rồi đăng nhập lại. |
| `adb` không thấy thiết bị | Cáp sạc, driver, USB debugging, chưa cấp quyền | `adb devices -l` | Đổi cáp/cổng, cài driver OEM, bật lại debugging, chấp nhận hộp thoại RSA. |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Khác khóa ký (debug vs release) | `apksigner verify --print-certs` | Gỡ bản cũ rồi cài; dữ liệu server vẫn còn, đăng nhập lại. |
| `INSTALL_FAILED_VERSION_DOWNGRADE` | versionCode APK thấp hơn bản đã cài | So `pubspec.yaml` với bản đang cài | Tăng `+N` trong `pubspec.yaml`, build lại. |
| Cài APK thủ công bị chặn | Chưa cho phép cài từ nguồn không rõ | Cài đặt điện thoại | Bật **Install unknown apps** cho trình quản lý tệp. |
| App không có quyền mạng | Manifest thiếu `INTERNET` (hiếm khi xảy ra) | `AndroidManifest.xml` | Giữ `android.permission.INTERNET`; không xóa khi sửa manifest. |
| Release chặn HTTP thường | Bản release không bật cleartext | Log `CLEARTEXT communication not permitted` | Dùng HTTPS của Render; không thêm `usesCleartextTraffic` vào bản release. |

# Checklist nhanh

- [ ] `flutter doctor -v` sạch các mục Flutter/Android.
- [ ] `API_BASE_URL=https://ourbudget.onrender.com`, không có path/`/` cuối.
- [ ] Health Render trả HTTP 200 (hiểu rằng DB chưa được kiểm tra).
- [ ] `flutter analyze` sạch, `flutter test` đạt.
- [ ] APK tại `build/app/outputs/flutter-apk/app-debug.apk`.
- [ ] `adb devices` hiện `device`, cài đặt `Success`.
- [ ] Đăng nhập và tải được dữ liệu qua Render.
- [ ] Ghi lại URL/lệnh build đã dùng để build lại đúng cấu hình.

# Ghi chú chưa xác minh

- Tài liệu không chạy build/cài đặt trong lần soạn; các đường dẫn SDK/JDK phản ánh máy phát triển hiện tại, cần sửa nếu dùng máy khác.
- URL Render lấy từ tài liệu dự án và được kiểm tra health ngày 02/12/2026; nếu service được tạo lại với tên khác, cập nhật `API_BASE_URL`.
- Backend trên Render đang chạy một revision trả `database: not_checked`; xác nhận lại commit deploy nếu app gặp route chưa có.

## Triển khai Backend API trên Render

Tạo **Web Service** dùng Dockerfile tại gốc kho. Cấu hình các biến kết nối PostgreSQL, URL Supabase và khóa công khai Supabase theo hướng dẫn Backend API. Giữ thông tin xác thực PostgreSQL trên máy chủ. Đặt đường dẫn kiểm tra trạng thái là `/api/v1/health`. Endpoint công khai này xác nhận dịch vụ HTTP đang phản hồi. Kiểm tra đăng nhập hoặc endpoint có sử dụng dữ liệu để xác minh kết nối PostgreSQL. [Cấu hình Backend API](GUIDES-001-BACKEND-API-SETUP.md)
