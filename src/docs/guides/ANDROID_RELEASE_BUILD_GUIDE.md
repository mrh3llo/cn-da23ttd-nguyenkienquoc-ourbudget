# Hướng dẫn build và ký APK Release — OurBudget kết nối backend Render

Tài liệu hướng dẫn tạo khóa ký Android từ đầu, cấu hình Gradle, build APK **release** đã ký và cài lên điện thoại thật. APK release gọi backend PHP trên Render qua HTTPS. Dành cho Windows, PowerShell và Android Studio.

> Trên máy phát triển hiện tại, `src/mobile/android/key.properties` và keystore `ourbudget-release.jks` đã tồn tại cục bộ; cả hai đều bị Git bỏ qua và **không** được commit. Tài liệu không ghi mật khẩu hay khóa riêng tư. Các giá trị phiên bản/đường dẫn được đọc từ repository và máy phát triển ngày 02/12/2026; quy trình build release `1.1.2+4` dưới đây đã được chạy và xác minh.

## 0. Thông tin cấu hình đã xác minh

| Hạng mục | Giá trị | Nguồn |
| --- | --- | --- |
| Flutter / Dart | 3.50.1 stable / 3.14.0 | `flutter --version`, `pubspec.yaml` |
| Flutter SDK (máy này) | `D:\.system\documents\School\DACN\git\graphify-out\.ourbudget-sdk\flutter` | `android/local.properties` |
| JDK / `JAVA_HOME` | JBR 25.0.4.1 của Android Studio | `E:\app\android-studio\jbr` |
| Java compile/target | 17 | `android/app/build.gradle.kts` |
| Gradle / AGP / Kotlin | 9.5.0 / 9.3.1 / 2.4.20 | `gradle-wrapper.properties`, `settings.gradle.kts` |
| Gradle daemon JVM | Java 25, khai báo bằng `toolchainVersion=25` | `android/gradle/gradle-daemon-jvm.properties` |
| Gradle JVM args | `-Xmx1280m -XX:MaxMetaspaceSize=1024m -XX:ReservedCodeCacheSize=256m` | `android/gradle.properties` |
| Pub cache (`PUB_CACHE`) | `D:\.pub-cache` — cùng ổ `D:` với dự án | Biến môi trường người dùng |
| compileSdk / targetSdk / minSdk | 36 / 36 / 24 | Flutter 3.50.1 (`FlutterExtension.kt`) |
| NDK | 28.2.13676358 | Flutter 3.50.1; đã cài |
| Android SDK / Build Tools | `E:\app\android-studio-sdk` / 36.0.0 | `local.properties`, SDK |
| applicationId / namespace | `com.ourbudget.ourbudget` | `android/app/build.gradle.kts` |
| Phiên bản | `1.1.2+4` → versionName `1.1.2`, versionCode `4` | `pubspec.yaml`, build 02/12/2026 |
| Backend Render | `https://ourbudget.onrender.com` | Health check 02/12/2026 |
| APK release | `src/mobile/build/app/outputs/flutter-apk/app-release.apk` (~57 MB) | Flutter |
| Cấu hình ký | `android/key.properties` + keystore, đọc bởi `build.gradle.kts` | Đã có trong mã nguồn, xác minh 02/12/2026 |

## 1. Cơ chế ký và kiểm tra đang có trong dự án

Không cần viết lại Gradle; cấu hình đã được nối sẵn trong `src/mobile/android/app/build.gradle.kts`:

- Đọc `android/key.properties` gồm `storeFile`, `storePassword`, `keyAlias`, `keyPassword`.
- Tạo `signingConfigs.release` và gán cho `buildTypes.release`.
- Task `checkReleaseSigning` dừng build nếu thiếu `key.properties`, thiếu thuộc tính hoặc không tìm thấy keystore.
- Task `checkReleaseEndpoints` dừng build nếu `API_BASE_URL` không phải HTTPS, là localhost/`10.0.2.2`/`10.0.3.2`, trỏ tới Supabase, có path/query/fragment hoặc chứa thông tin đăng nhập. Task cũng kiểm tra `SUPABASE_URL` là HTTPS và key không phải `sb_secret_*`.
- `versionName`/`versionCode` lấy từ `pubspec.yaml` qua Flutter Gradle Plugin.

Vì vậy quy trình đúng là: tạo keystore → tạo `key.properties` → build bằng `flutter build apk --release` với `--dart-define`. Không sửa `signingConfig` sang debug và không đưa mật khẩu vào `build.gradle.kts`.

## 1.1. Cấu hình production và build tự động (một lệnh)

Cấu hình Render/Supabase được đọc từ một tệp JSON, không nhập lại ở mỗi lần build:

| Tệp | Vai trò | Git |
| --- | --- | --- |
| `src/mobile/config/production.example.json` | Tệp mẫu, giá trị giả | Commit |
| `src/mobile/config/production.json` | Giá trị thật của production | Bỏ qua bởi `/config/production.json` trong `src/mobile/.gitignore` |

Tệp chỉ có đúng ba khóa chuỗi, không thêm khóa khác:

```json
{
  "API_BASE_URL": "https://ourbudget.onrender.com",
  "SUPABASE_URL": "https://ohztwpsabwfhovrcvxnq.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_..."
}
```

- `API_BASE_URL` là origin HTTPS của backend Render, không có `/api/v1`, dấu `/` cuối, query hay thông tin đăng nhập.
- `SUPABASE_URL` là HTTPS, cùng dự án Supabase với backend.
- `SUPABASE_PUBLISHABLE_KEY` là publishable key (hoặc legacy anon key). **Không** dùng `sb_secret_*`, `service_role`, mật khẩu database hay biến môi trường Render.
- `production.json` đã tồn tại cục bộ trên máy phát triển. Máy mới sao chép từ tệp mẫu rồi điền giá trị thật:

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile'
Copy-Item config\production.example.json config\production.json
notepad config\production.json
```

### Chạy build

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile'
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\build-release.ps1
```

Script `tool/build-release.ps1`:

1. Đọc `flutter.sdk` và `sdk.dir` từ `android/local.properties` (giải mã dấu `\\` của Java properties), dùng `JAVA_HOME` hiện có hoặc JBR mặc định của Android Studio, và đặt `PUB_CACHE` cùng ổ dự án nếu chưa có.
2. Đọc `version` từ `pubspec.yaml`, tách `versionName`/`versionCode`; không hardcode phiên bản.
3. Kiểm tra `config/production.json`: đúng ba khóa, không rỗng, không còn giá trị mẫu (`your-`, `example.com`, `<...>`, ...), `API_BASE_URL` là origin HTTPS không trỏ localhost/Supabase, key không phải secret/`service_role`.
4. Chạy `flutter pub get`, rồi `flutter build apk --release --dart-define-from-file=config/production.json`.
5. Dùng `apksigner` của build-tools mới nhất để xác nhận APK đã ký và không phải `CN=Android Debug`; dùng `aapt2` đối chiếu `versionName`/`versionCode`; in kích thước, SHA-256 APK và SHA-256 chứng chỉ.

Khi Render đổi tên miền hoặc Supabase đổi key, chỉ sửa `config/production.json` rồi chạy lại script. Tăng `version` trong `pubspec.yaml` trước khi phát hành bản mới.

### Android Studio External Tool

Tạo một nút build trong IDE (không sửa các tệp `.idea` bị Git bỏ qua):

1. **File → Settings → Tools → External Tools → +**.
2. Điền:
   - **Name**: `Build OurBudget Release APK`
   - **Program**: `powershell.exe`
   - **Arguments**: `-NoProfile -ExecutionPolicy Bypass -File "$ProjectFileDir$\tool\build-release.ps1"`
   - **Working directory**: `$ProjectFileDir$`
3. **OK**. Chạy bằng **Tools → External Tools → Build OurBudget Release APK**; kết quả ở cửa sổ Run.

`$ProjectFileDir$` là thư mục chứa `pubspec.yaml` (`src/mobile`). Nếu Android Studio khởi động trước khi đặt `JAVA_HOME`/`PUB_CACHE`, khởi động lại IDE.

### Lỗi thường gặp của script

| Thông báo | Cách xử lý |
| --- | --- |
| `missing config/production.json` | Sao chép từ `production.example.json` và điền giá trị thật. |
| `still contains a placeholder value` | Thay giá trị mẫu bằng cấu hình production thật. |
| `API_BASE_URL must be an HTTPS origin` | Bỏ `/api/v1`, dấu `/` cuối, query hoặc `http://`. |
| `must be a publishable ... key` | Dùng publishable/anon key; không dùng `sb_secret_*` hay `service_role`. |
| `JAVA_HOME is not set` | Đặt `JAVA_HOME` = JBR của Android Studio (mục A). |
| `flutter.bat not found` | Đặt `flutter.sdk` trong `android/local.properties` hoặc thêm Flutter vào `PATH`. |
| `APK is signed with the debug key` | Kiểm tra `android/key.properties` và keystore rồi build lại. |

---

# Phần I — Build bằng PowerShell

## A. Kiểm tra môi trường

Mở **Windows PowerShell**, đặt biến cho phiên hiện tại (sửa đường dẫn theo máy):

```powershell
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:PUB_CACHE = 'D:\.pub-cache'
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:PATH"

$Flutter = 'D:\.system\documents\School\DACN\git\graphify-out\.ourbudget-sdk\flutter\bin\flutter.bat'
if (-not (Test-Path $Flutter)) {
  $Flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source
}
if (-not $Flutter) { throw 'Không tìm thấy flutter.bat. Cài Flutter hoặc sửa biến $Flutter.' }
$Keytool = Join-Path $env:JAVA_HOME 'bin\keytool.exe'
$Apksigner = Join-Path $env:ANDROID_HOME 'build-tools\36.0.0\apksigner.bat'
```

### Vì sao `PUB_CACHE` phải cùng ổ với dự án

Flutter đưa từng plugin (`flutter_secure_storage`, `shared_preferences_android`, `url_launcher_android`, ...) vào Gradle như project con, với thư mục nguồn nằm ngay trong Pub cache. Nếu cache ở `C:` còn dự án ở `D:`, AGP không tính được đường dẫn tương đối khi tạo task unit test và Gradle báo:

```text
Multiple build operations failed.
    Could not create task ':flutter_secure_storage:generateDebugUnitTestConfig'.
this and base files have different roots: D:\...\build\flutter_secure_storage and C:\...\Pub\Cache\...
```

Đặt `PUB_CACHE` trên cùng ổ với dự án là cách sửa gốc. Cache cũ trên `C:` có thể giữ nguyên; không cần xóa và không ảnh hưởng dự án khác.

### Đặt biến môi trường cố định (một lần)

Chạy một lần trong PowerShell, sau đó mở PowerShell/Android Studio mới:

```powershell
[Environment]::SetEnvironmentVariable('JAVA_HOME', 'E:\app\android-studio\jbr', 'User')
[Environment]::SetEnvironmentVariable('ANDROID_HOME', 'E:\app\android-studio-sdk', 'User')
[Environment]::SetEnvironmentVariable('ANDROID_SDK_ROOT', 'E:\app\android-studio-sdk', 'User')
[Environment]::SetEnvironmentVariable('PUB_CACHE', 'D:\.pub-cache', 'User')
New-Item -ItemType Directory -Force -Path 'D:\.pub-cache' | Out-Null
```

Thêm `%JAVA_HOME%\bin`, `%ANDROID_HOME%\platform-tools`, Flutter `bin` vào **PATH** người dùng nếu muốn gọi `flutter`/`adb` không cần đường dẫn tuyệt đối. Không sửa PATH hệ thống và không gỡ JDK 27; `JAVA_HOME` mới là biến quyết định Gradle/Flutter dùng JBR 25.

### Gradle daemon JVM criteria

`android/gradle/gradle-daemon-jvm.properties` khai báo `toolchainVersion=25` kèm các dòng `toolchainUrl.*` do Gradle sinh. Gradle 9.5 đọc tệp này để chọn JVM chạy daemon; khi `JAVA_HOME` trỏ JBR 25, Gradle dùng JDK có sẵn và **không tải JDK**:

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile\android'
.\gradlew.bat --version
```

Kết quả mong đợi:

```text
Launcher JVM:  25.0.4.1 (JetBrains s.r.o. ...)
Daemon JVM:    Compatible with Java 25, any vendor ... (from gradle/gradle-daemon-jvm.properties)
```

- `settings.gradle.kts` áp dụng `org.gradle.toolchains.foojay-resolver-convention` 1.0.0 để `updateDaemonJvm` tính được các dòng `toolchainUrl.*`. Thiếu plugin này, Gradle báo `Toolchain download repositories have not been configured.` / `Undefined Toolchain Download Repositories`.
- Chạy khi cần đổi JVM yêu cầu: `.\gradlew.bat updateDaemonJvm --jvm-version=25` (đã xác minh thành công, không tải JDK vì JBR 25 đã khớp).
- Không tự tạo tay tệp criteria và không xóa các dòng `toolchainUrl.*`. Nếu Gradle vẫn báo `Undefined Toolchain Download Repositories`, kiểm tra plugin foojay trong `settings.gradle.kts` và đặt `JAVA_HOME` = JBR 25.
- Các cảnh báo `android.builtInKotlin=false` / `android.newDsl=false` là deprecation của AGP 9.3, không phải lỗi sync; không nâng AGP/Gradle chỉ để dập cảnh báo.

### Bộ nhớ Gradle cho lint

`android/gradle.properties` đặt `-Xmx1280m -XX:MaxMetaspaceSize=1024m -XX:ReservedCodeCacheSize=256m`. Mức metaspace 512m trước đây làm `:jni:lintVitalAnalyzeRelease` chết với `OutOfMemoryError: Metaspace` khi build release. Nếu vẫn gặp, tăng `MaxMetaspaceSize` (giữ heap vừa phải trên máy ít RAM), `gradlew --stop` rồi build lại.

Kiểm tra:

```powershell
& $Flutter --version
& $Flutter doctor -v
& "$env:JAVA_HOME\bin\java.exe" -version
& $Keytool -help
& $Apksigner --version
& "$env:ANDROID_HOME\platform-tools\adb.exe" version
```

Kết quả mong đợi:

- Flutter 3.50.1, Dart 3.14.0.
- JDK `25.0.4.1` từ JBR; dự án biên dịch Java 17.
- `keytool` và `apksigner` chạy được. `apksigner` nằm trong `build-tools\36.0.0`; nếu bản build-tools khác, sửa đường dẫn theo thư mục đang có.
- `flutter doctor -v` sạch các mục Flutter/Android; nếu thiếu license, chạy `flutter doctor --android-licenses`.

**Xử lý khi thiếu lệnh/đường dẫn:**

| Vấn đề | Cách xử lý |
| --- | --- |
| `keytool` không có trong `PATH` | Luôn gọi `"$env:JAVA_HOME\bin\keytool.exe"`; không dùng keytool của JDK khác. Máy này có JDK 27 trong `PATH`; JBR 25 mới là JDK đã dùng để build. |
| `JAVA_HOME` trống hoặc sai | Đặt lại `$env:JAVA_HOME='E:\app\android-studio\jbr'`; mở PowerShell mới và đặt lại. |
| `apksigner` không tìm thấy | Kiểm tra `Get-ChildItem "$env:ANDROID_HOME\build-tools"`; cài Build-Tools 36.0.0 trong SDK Manager. |
| Gradle báo `Unsupported class file major version` | Gradle JDK đang là JDK quá mới/không khớp; chọn JBR 25 trong Android Studio và đặt `JAVA_HOME` như trên. Không nâng Gradle/AGP tùy ý. |
| `flutter doctor` báo thiếu Android SDK | Đặt `ANDROID_HOME`, `ANDROID_SDK_ROOT`, kiểm tra `sdk.dir` trong `android/local.properties`. |
| `Multiple build operations failed` / `this and base files have different roots` | `PUB_CACHE` khác ổ với dự án. Đặt `PUB_CACHE=D:\.pub-cache`, `gradlew --stop`, `flutter clean`, `flutter pub get`, sync lại; kiểm tra bằng `$env:PUB_CACHE` và `package_config.json`. |
| `Could not create task ':...:generateDebugUnitTestConfig'` | Cùng nguyên nhân cross-drive; sửa `PUB_CACHE` như trên rồi chạy lại task. |
| `Undefined Toolchain Download Repositories` | Criteria yêu cầu JDK 25 nhưng không thấy JDK cục bộ và thiếu URL tải. Đặt `JAVA_HOME` = JBR 25; giữ `gradle-daemon-jvm.properties` và các dòng `toolchainUrl.*`. |

### Kiểm tra Pub cache sau `flutter pub get`

Sau khi chạy `flutter pub get` (mục F.3), xác nhận mọi package trỏ về ổ `D:`:

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile'
(Select-String .dart_tool\package_config.json -Pattern 'Pub/Cache').Count      # mong đợi: 0
(Select-String .dart_tool\package_config.json -Pattern 'D:/.pub-cache').Count # mong đợi: > 0
```

Chi tiết về biến môi trường và Gradle daemon: [ANDROID_GRADLE_ENVIRONMENT_SETUP.md](ANDROID_GRADLE_ENVIRONMENT_SETUP.md).

## B. Tạo khóa ký release từ đầu

### Chọn nơi lưu

- Tạo keystore tại `src/mobile/android/ourbudget-release.jks`. Thư mục này đã được `src/mobile/android/.gitignore` bỏ qua với `**/*.jks` và `key.properties`.
- Sao lưu keystore ra **hai nơi ngoài repository** (ổ ngoài, cloud riêng tư) cùng mật khẩu trong trình quản lý mật khẩu.
- Không chép keystore/mật khẩu vào `src/mobile/assets`, APK, tài liệu hay chat.

### Lệnh tạo khóa

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile\android'
$StoreFile = '.\ourbudget-release.jks'

& $Keytool -genkeypair -v `
  -keystore $StoreFile `
  -storetype PKCS12 `
  -alias ourbudget `
  -keyalg RSA `
  -keysize 2048 `
  -validity 10000 `
  -dname "CN=OurBudget, OU=Mobile, O=OurBudget, L=Ho Chi Minh City, ST=Ho Chi Minh, C=VN"
```

Khi được hỏi, nhập mật khẩu keystore và xác nhận. Với `PKCS12`, dùng **cùng một mật khẩu** cho keystore và khóa; nếu keytool hỏi mật khẩu khóa riêng, nhập lại đúng mật khẩu đó. Không truyền `-storepass`/`-keypass` trên dòng lệnh vì mật khẩu sẽ nằm trong lịch sử PowerShell và log.

Ý nghĩa tham số:

| Tham số | Ý nghĩa |
| --- | --- |
| `-genkeypair` | Sinh cặp khóa công khai/riêng tư và chứng chỉ tự ký. |
| `-keystore` | Tệp keystore; đặt trong `android/` để `.gitignore` bảo vệ. |
| `-storetype PKCS12` | Định dạng keystore hiện đại, thay cho JKS cũ; Android/Gradle đọc được. |
| `-alias ourbudget` | Tên khóa dùng lại trong `key.properties`; phải khớp chính xác. |
| `-keyalg RSA -keysize 2048` | Thuật toán/kích thước khóa phổ biến, tương thích Android. |
| `-validity 10000` | Hiệu lực khoảng 27 năm; tránh chứng chỉ hết hạn khiến không cập nhật được app. |
| `-dname` | Thông tin chứng chỉ: CN tên, OU đơn vị, O tổ chức, L thành phố, ST tỉnh/bang, C mã quốc gia. |

### Kiểm tra khóa và lấy dấu vân tay

```powershell
& $Keytool -list -v -keystore '.\ourbudget-release.jks' -alias ourbudget
```

Kết quả mong đợi có `Keystore type: PKCS12`, `Alias name: ourbudget`, `Owner: CN=OurBudget, ...`, và:

```text
Certificate fingerprints:
     SHA1: ...
     SHA256: ...
```

Ghi lại SHA-1/SHA-256 ở nơi an toàn (dùng khi cần đối chiếu chữ ký hoặc cấu hình dịch vụ khác). Không đăng công khai kèm mật khẩu.

### Bảo vệ và sao lưu

- Mất keystore hoặc mật khẩu = **không thể phát hành bản cập nhật** cho ứng dụng đã cài; người dùng phải gỡ app (mất dữ liệu cục bộ) rồi cài lại.
- Giữ ít nhất hai bản sao keystore ngoài máy, một bản offline; lưu mật khẩu trong password manager.
- Không đổi alias/mật khẩu sau khi đã phát hành nếu không có kế hoạch di trú; Android xác định danh tính app bằng chữ ký, không chỉ applicationId.
- Không dùng chung keystore với dự án khác.

## C. Cấu hình ký release

### Tạo `key.properties`

Tạo tệp `src/mobile/android/key.properties` (cùng thư mục với `build.gradle.kts` của module gốc Android). Nội dung, thay giá trị trong dấu `<...>`:

```properties
storePassword=<MAT_KHAU_KEYSTORE>
keyPassword=<MAT_KHAU_KHOA>
keyAlias=ourbudget
storeFile=ourbudget-release.jks
```

Quy tắc:

- Không đặt giá trị trong dấu nháy; Java `Properties` sẽ coi dấu nháy là một phần giá trị.
- `storeFile` được tính tương đối từ `src/mobile/android/` (`rootProject.file(...)`) nên `ourbudget-release.jks` trỏ đúng tệp đã tạo.
- Nếu lưu keystore ở nơi khác, dùng đường dẫn tuyệt đối với dấu `/`, ví dụ `storeFile=D:/keys/ourbudget-release.jks`; tránh dấu `\` vì là ký tự escape trong `.properties`.
- Với PKCS12, `keyPassword` thường bằng `storePassword`. Nếu dùng JKS và đặt khác nhau, nhập đúng từng mật khẩu.
- Không thêm `key.properties` vào Git; tệp đã có trong `android/.gitignore`.

### Xác nhận Gradle dùng cấu hình release

Không cần sửa `build.gradle.kts`. Kiểm tra tệp bị Git bỏ qua:

```powershell
Set-Location 'D:\.system\documents\School\DACN\git'
git check-ignore -v src/mobile/android/key.properties src/mobile/android/ourbudget-release.jks
```

Kết quả mong đợi: hai dòng khớp mẫu `key.properties` và `**/*.jks` trong `src/mobile/android/.gitignore`.

Build release sẽ tự chạy `checkReleaseSigning`. Nếu cấu hình sai, Gradle dừng với một trong các thông báo:

- `Release signing requires src/mobile/android/key.properties.`
- `Release signing configuration is missing: ...`
- `The release keystore specified by storeFile was not found.`

Sau khi build, xác minh APK được ký bằng khóa release (mục F) chứ không phải `CN=Android Debug`. Không đặt `signingConfig = signingConfigs.debug` cho `release`.

## D. Cấu hình backend Render cho bản release

- Dùng đúng origin HTTPS: `https://ourbudget.onrender.com`; không thêm `/api/v1`, không có `/` cuối, không dùng `http://`.
- Không dùng `localhost`, `127.0.0.1`, `10.0.2.2`, IP LAN hay địa chỉ Supabase trong `API_BASE_URL`. `checkReleaseEndpoints` sẽ chặn các giá trị này.
- App tự ghép `/api/v1` (`lib/core/config/api_config.dart`); URL chỉ là origin.
- Truyền lúc build, không phải runtime:

```powershell
$ApiBaseUrl = 'https://ourbudget.onrender.com'
if ($ApiBaseUrl -notmatch '^https://[^/]+$') {
  throw 'API_BASE_URL phải là origin HTTPS, không thêm path hoặc dấu / cuối.'
}
```

- `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` (nếu truyền) phải thuộc cùng dự án Supabase mà backend Render đang dùng. Publishable key là khóa client, được phép có trong APK.
- Không đưa `DB_HOST`, `DB_PASSWORD`, `SUPABASE_SECRET_KEY`, `service_role`, mật khẩu SMTP hay biến môi trường Render vào lệnh build/Flutter. APK có thể bị giải nén và đọc.
- Quyền mạng: `android/app/src/main/AndroidManifest.xml` đã có `INTERNET` và `ACCESS_NETWORK_STATE`. Bản release **không** bật `networkSecurityConfig` cho cleartext, nên Android chặn HTTP thường; đây là hành vi đúng với Render HTTPS. Không thêm `android:usesCleartextTraffic="true"` vào manifest chính.
- Kiểm tra nhanh mã Flutter không chứa bí mật backend:

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile'
Get-ChildItem -Recurse -Filter *.dart lib |
  Select-String -Pattern 'DB_PASSWORD|SUPABASE_SECRET|service_role|smtp_password'
```

Kết quả mong đợi: không có kết quả.
- Backend phải được deploy commit `add46fe` trở lên. `/api/v1/wallets`, `/api/v1/categories` và `/api/v1/wallet-categories` phải trả `{count, version}` khi có `sync=summary`, và thêm `items` khi có `sync=snapshot`. Backend cũ trả danh sách phân trang, làm APK báo `Phản hồi từ máy chủ không hợp lệ.` ở Quản lý ví và Danh mục thu/chi (BUG-005).
- Khi Render đổi tên miền, sửa `$ApiBaseUrl`, tăng `versionCode`, build lại và phát hành APK mới. APK cũ vẫn gọi URL cũ cho tới khi người dùng cập nhật.

## E. Phiên bản ứng dụng

`pubspec.yaml` hiện có:

```yaml
version: 1.1.2+4
```

- Phần trước `+` là `versionName` (`1.1.2`), phần sau là `versionCode` (`4`). Đây là bản final đã build và xác minh ngày 02/12/2026.
- `build.gradle.kts` lấy `versionCode = flutter.versionCode`, `versionName = flutter.versionName`; không sửa trực tiếp trong Gradle.
- Mỗi APK phát hành phải tăng `versionCode` (số nguyên, không giảm), ví dụ `0.1.2+3`, `1.1.2+4`.
- Có thể ghi đè một lần build mà không sửa `pubspec.yaml`:

```powershell
& $Flutter build apk --release --build-name=1.1.2 --build-number=4 `
  "--dart-define=API_BASE_URL=https://ourbudget.onrender.com"
```

Sau đó cập nhật `pubspec.yaml` cho khớp để lần build sau không bị lùi phiên bản.
- Giữ nguyên `applicationId` `com.ourbudget.ourbudget` và `namespace`; đổi applicationId tạo ứng dụng mới, không cập nhật được bản đã cài và có thể trùng lặp dữ liệu người dùng.
- Android Studio hiển thị các giá trị này trong `android/local.properties` (`flutter.versionName`, `flutter.versionCode`) do Flutter sinh; không sửa tay.

## F. Build và xác minh APK release

### 1. Vào đúng thư mục

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile'
Test-Path '.\pubspec.yaml'
```

### 2. Làm sạch khi cần

```powershell
& $Flutter clean
```

Chỉ cần khi đổi cấu hình Gradle/resource hoặc gặp lỗi cache. Lệnh xóa `build/`; phải chạy lại `pub get`.

### 3. Cài dependency

```powershell
& $Flutter pub get
```

### 4. Phân tích tĩnh

```powershell
& $Flutter analyze
```

Mong đợi `No issues found!`.

### 5. Chạy kiểm thử

```powershell
& $Flutter test
```

Mong đợi `All tests passed!`. Máy ít RAM dùng thêm `--concurrency=1`. Không chạy `integration_test/` vào backend Render thật.

### 6. Build APK release đã ký

Cách khuyến nghị: chạy `tool/build-release.ps1` ở mục 1.1 để dùng `config/production.json` và tự xác minh chữ ký. Các lệnh dưới đây là quy trình thủ công tương đương.

```powershell
$ApiBaseUrl = 'https://ourbudget.onrender.com'

& $Flutter build apk --release `
  "--dart-define=API_BASE_URL=$ApiBaseUrl"
```

Nếu backend dùng dự án Supabase khác mặc định:

```powershell
& $Flutter build apk --release `
  "--dart-define=API_BASE_URL=$ApiBaseUrl" `
  "--dart-define=SUPABASE_URL=https://<project-ref>.supabase.co" `
  "--dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>"
```

Không thêm `--target-platform` nếu muốn APK cài được cho cả ARM64 và thiết bị/giả lập khác; thêm `--target-platform android-arm64` nếu chỉ phát hành cho điện thoại phổ biến và muốn giảm dung lượng.

Kết quả mong đợi: `✓ Built build\app\outputs\flutter-apk\app-release.apk`. Nếu build dừng ở `checkReleaseSigning` hoặc `checkReleaseEndpoints`, đọc thông báo tương ứng ở mục C/D.

### 7. Xác định tệp APK

```powershell
Get-Item '.\build\app\outputs\flutter-apk\app-release.apk' |
  Format-List FullName, Length, LastWriteTime
```

| Thuộc tính | Giá trị |
| --- | --- |
| Thư mục | `src/mobile/build/app/outputs/flutter-apk/` |
| Tên tệp | `app-release.apk` |
| Kích thước bản `1.1.2+4` | 59.784.191 bytes (~57 MB) |
| Phiên bản | `versionCode=4`, `versionName=1.1.2` |

Kiểm tra nhanh package/phiên bản/SDK:

```powershell
& "$env:ANDROID_HOME\build-tools\36.0.0\aapt2.exe" dump badging `
  '.\build\app\outputs\flutter-apk\app-release.apk' |
  Select-String 'package:|sdkVersion|targetSdkVersion'
```

Mong đợi thấy `package: name='com.ourbudget.ourbudget'`, `versionCode='4'`, `versionName='1.1.2'`, `sdkVersion:'24'`, `targetSdkVersion:'36'` (thay đổi nếu bạn tăng phiên bản). Bản đã build ngày 02/12/2026 trả đúng các giá trị này.

### 8. Kiểm tra chữ ký APK

```powershell
& $Apksigner verify --verbose --print-certs `
  '.\build\app\outputs\flutter-apk\app-release.apk'
```

Kết quả mong đợi:

- `Verifies`
- `Verified using v2 scheme (APK Signature Scheme v2): true`. Với `minSdk 24`, v2 là đủ; `v1: false` và `v3: false` là bình thường vì APK không cần chữ ký JAR cho Android cũ.
- `Signer #1 certificate DN: CN=OurBudget, OU=Mobile, O=OurBudget, ...`
- `Signer #1 certificate SHA-256 digest:` khớp SHA-256 của keystore ở mục B.

Bản `1.1.2+4` đã xác minh có SHA-256 chứng chỉ `497cec1668fd4eff51965b68a780e36da93088d13bdba8772db58f8ac2f1ea70`, khớp keystore `ourbudget` (RSA 2048); SHA-256 của APK là `F87F30D73F413220C140CD658C85CB9124FC7163DFF13A8B427300C145AF2C5E`. Nếu DN là `CN=Android Debug` hoặc digest khác keystore, APK đang được ký bằng debug key — kiểm tra `key.properties`/`storeFile` và build lại. Không phân phối APK chưa xác minh.

### 9. Cài trên điện thoại thật

Bật **Developer options → USB debugging**, cắm cáp, chấp nhận quyền:

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" devices -l
```

Nếu máy đang có bản debug cùng applicationId, gỡ bản debug trước (khác khóa ký):

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" uninstall com.ourbudget.ourbudget
& "$env:ANDROID_HOME\platform-tools\adb.exe" install `
  '.\build\app\outputs\flutter-apk\app-release.apk'
```

Mong đợi `Success`. Với các bản release sau, nếu vẫn ký bằng cùng keystore và `versionCode` không giảm, dùng `adb install -r` để **giữ dữ liệu cục bộ**.

### 10. Kiểm tra chức năng và kết nối Render

1. Mở app, đăng nhập bằng tài khoản thật, vào Trang chủ/Ví/Giao dịch; dữ liệu phải tải từ Render.
2. Theo dõi log:

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" logcat -s flutter
```

3. Kiểm tra backend độc lập:

```powershell
Invoke-RestMethod 'https://ourbudget.onrender.com/api/v1/health' -TimeoutSec 120
```

Health 200 chỉ xác nhận web service; backend hiện trả `database: not_checked`, nên phải đăng nhập và tải dữ liệu thật để kiểm tra DB. Render miễn phí có thể ngủ; lần mở đầu có thể chậm hơn 25 giây. Từ bản `1.1.2+4`, app chờ tối đa 15 giây kết nối và 30 giây phản hồi, rồi thử lại một lần cho yêu cầu GET, nên lần mở đầu không còn rơi ngay vào `Không thể kết nối máy chủ`.
4. Mở **Logs** trên Render, đối chiếu `meta.request_id` nếu có lỗi.
5. Kiểm tra app không gọi nhầm backend: URL đã nhúng là giá trị lúc build; sửa URL phải build APK mới.

### 11. Phát hành bản cập nhật

1. Sửa mã nguồn, tăng `version` trong `pubspec.yaml` (tăng `versionCode`).
2. Giữ nguyên `key.properties` và keystore.
3. Chạy lại `flutter analyze`, `flutter test`, `flutter build apk --release` với cùng `API_BASE_URL`.
4. Kiểm tra chữ ký bằng `apksigner`, cài đè bằng `adb install -r`.
5. Lưu bản APK + mapping (nếu bật obfuscation) và ghi chú phiên bản; không cần tạo khóa mới.

### Xử lý xung đột cài đặt Debug/Release

- `adb install -r` chỉ giữ dữ liệu khi APK mới **cùng chứng chỉ ký** và `versionCode` không thấp hơn.
- Debug và release mặc định khác chứng chỉ → `INSTALL_FAILED_UPDATE_INCOMPATIBLE`. Cách duy nhất là gỡ bản đang cài; dữ liệu tài chính trên Supabase vẫn còn, nhưng phiên đăng nhập và dữ liệu cục bộ mất, phải đăng nhập lại.
- Không gỡ ứng dụng nếu chỉ cập nhật release→release cùng khóa; `install -r` là đủ.
- Nếu cần cài song song debug và release, phải thêm `applicationIdSuffix` cho debug (thay đổi mã nguồn, tạo ứng dụng riêng). Không khuyến nghị cho đồ án; chỉ làm khi thực sự cần.
- `INSTALL_FAILED_VERSION_DOWNGRADE`: tăng `versionCode` rồi build lại; tránh `adb install -d` vì có thể làm hỏng dữ liệu ứng dụng.

---

# Phần II — Build bằng Android Studio

## 1. Mở dự án và cấu hình SDK

1. **File → Open**, chọn `D:\.system\documents\School\DACN\git\src\mobile` (thư mục chứa `pubspec.yaml`).
2. **File → Settings → Languages & Frameworks → Flutter**: Flutter SDK = `D:\.system\documents\School\DACN\git\graphify-out\.ourbudget-sdk\flutter`.
3. **Languages & Frameworks → Android SDK**: SDK location = `E:\app\android-studio-sdk`; cài **Android 16 (API 36)**, **Build-Tools 36.0.0**, **NDK 28.2.13676358**, **Command-line Tools**.
4. **Build, Execution, Deployment → Build Tools → Gradle**: **Gradle JDK** = JBR (`E:\app\android-studio\jbr`, JDK 25.0.4.1), không chọn JDK 27 ngoài PATH. `android/gradle/gradle-daemon-jvm.properties` yêu cầu Java 25; JBR thỏa mãn nên Gradle không tải JDK.
5. **File → Sync Project with Gradle Files**; chấp nhận license trong Terminal nếu được nhắc (`flutter doctor --android-licenses`).

## 2. Chuẩn bị cấu hình API production

- Với chế độ chạy/debug trong IDE: **Run → Edit Configurations… → Flutter**, thêm vào **Additional run args**:

```text
--dart-define=API_BASE_URL=https://ourbudget.onrender.com
```

- APK release phải build bằng `flutter build apk --release` để có `--dart-define` và chạy các task kiểm tra. Menu **Build → Flutter → Build APK** không có ô nhập `--dart-define`; nếu dùng menu này, `checkReleaseEndpoints` sẽ dừng build vì thiếu `API_BASE_URL`.
- Không sửa URL trong `AndroidManifest.xml`, `local.properties` hay một tệp `.env` của Flutter.

## 3. Tạo keystore release

Android Studio không có công cụ tạo keystore độc lập; keystore chỉ xuất hiện trong luồng **Build → Generate Signed Bundle / APK…**. Luồng đó build APK bằng Gradle trực tiếp, không truyền `--dart-define` của Flutter, nên **không dùng để tạo APK cho dự án này**.

Cách đúng: mở **View → Tool Windows → Terminal** trong Android Studio và chạy lệnh `keytool` ở mục B Phần I. Terminal đã ở thư mục dự án; `cd android` rồi chạy lệnh. Keystore tạo ra giống hệt tệp mà wizard tạo, nhưng không phụ thuộc luồng build của wizard.

Nếu vẫn muốn xem giao diện tạo khóa: **Build → Generate Signed Bundle / APK… → APK → Next → Create new…**, điền **Key store path**, **Password**, **Alias**, **Validity**, **Certificate**. Chưa kiểm chứng việc hủy wizard có giữ tệp keystore trên phiên bản Android Studio này; cách chắc chắn là dùng `keytool` như trên. Không dùng APK do wizard tạo vì thiếu tham số môi trường.

## 4. Cấu hình keystore trong dự án

1. Trong Project window, mở `src/mobile/android`.
2. Chuột phải → **New → File**, đặt tên `key.properties`.
3. Dán nội dung ở mục C (thay mật khẩu thật), lưu bằng Ctrl+S.
4. Đặt tệp `ourbudget-release.jks` đúng vị trí `storeFile` (mặc định `src/mobile/android/ourbudget-release.jks`).
5. **File → Sync Project with Gradle Files** để Gradle đọc lại `key.properties`. Không cần sửa `build.gradle.kts`; cấu hình đọc tệp đã có sẵn.

Kiểm tra trong **Build** window: sync thành công, không có lỗi `Unresolved reference`/`SDK location`. Nếu IDE không thấy tệp vừa tạo, **File → Reload All from Disk**.

## 5. Chọn build variant và cấu hình release

1. Mở **View → Tool Windows → Build Variants**.
2. Module `app` có `debug` và `release`; chọn `release` khi muốn IDE nạp cấu hình release. Dự án không có product flavor.
3. Việc tạo APK release vẫn phải qua Flutter tool (Terminal) để có `--dart-define` và chạy `checkReleaseSigning`/`checkReleaseEndpoints`. Chọn variant trong IDE không thay thế bước này.
4. Không sửa `signingConfig` trong `build.gradle.kts`; cấu hình release đọc `key.properties` và sẽ báo lỗi rõ nếu thiếu.

## 6. Tạo APK release đã ký

Trong Android Studio, chạy External Tool **Build OurBudget Release APK** (mục 1.1) là cách ngắn nhất. Nếu chạy tay trong Terminal:

Mở **View → Tool Windows → Terminal** (đang ở `src/mobile`):

```powershell
$env:JAVA_HOME = 'E:\app\android-studio\jbr'
$env:ANDROID_HOME = 'E:\app\android-studio-sdk'
$env:PUB_CACHE = 'D:\.pub-cache'
flutter build apk --release "--dart-define=API_BASE_URL=https://ourbudget.onrender.com"
```

Nếu Android Studio đang mở từ trước khi đặt biến môi trường, khởi động lại IDE để Terminal và Gradle nhận `JAVA_HOME`/`PUB_CACHE` mới.

- Đây là cách duy nhất trong Android Studio truyền được `--dart-define` và kích hoạt kiểm tra ký/endpoint.
- Không bấm **Build → Generate Signed Bundle / APK…** cho bản phát hành: wizard không đi qua `flutter build apk`, dễ tạo APK thiếu URL hoặc không đúng pipeline tài nguyên Flutter.
- Theo dõi **Build** window/Terminal đến `BUILD SUCCESSFUL` và `✓ Built ...app-release.apk`.

## 7. Xác định APK

```powershell
Get-Item '.\build\app\outputs\flutter-apk\app-release.apk' |
  Format-List FullName, Length, LastWriteTime
```

Hoặc **View → Tool Windows → Terminal** → `explorer '.\build\app\outputs\flutter-apk'`. Thư mục `build/` không hiện trong chế độ xem **Android** của Project window; chuyển sang **Project** nếu cần.

## 8. Xác minh chữ ký

Trong Terminal của Android Studio:

```powershell
& "$env:ANDROID_HOME\build-tools\36.0.0\apksigner.bat" verify --verbose --print-certs `
  '.\build\app\outputs\flutter-apk\app-release.apk'
```

Đối chiếu `Signer #1 certificate DN` và SHA-256 với keystore (`keytool -list -v`). Nếu là `CN=Android Debug`, APK chưa dùng cấu hình release; kiểm tra `key.properties`, `storeFile`, rồi build lại. Có thể dùng **Build → Analyze APK…** để xem nội dung/package, nhưng `apksigner` là bước xác minh chữ ký đáng tin cậy.

## 9. Cài và kiểm tra trên thiết bị

1. Chọn thiết bị trong **Device Manager**/dropdown; bật USB debugging và chấp nhận quyền.
2. Cài bằng Terminal:

```powershell
adb install '.\build\app\outputs\flutter-apk\app-release.apk'
```

Nếu có bản debug cùng applicationId, gỡ trước như mục F.9; dữ liệu trên Supabase không mất.
3. Mở app, đăng nhập, tải dữ liệu; xem **Logcat** (lọc `flutter`) và **Logs** trên Render nếu lỗi.
4. Kiểm tra health bằng Terminal như mục F.10.

## 10. Các bản release tiếp theo

1. Tăng `version` trong `pubspec.yaml` (tăng `versionCode`).
2. Giữ nguyên `key.properties`/keystore; không tạo khóa mới.
3. Chạy lại lệnh `flutter build apk --release` trong Terminal.
4. Xác minh chữ ký bằng `apksigner`, cài đè bằng `adb install -r` để giữ dữ liệu.
5. Lưu APK, mã nguồn tương ứng và ghi chú SHA-256; sao lưu keystore vẫn giữ nguyên.

---

# Khắc phục sự cố

| Hiện tượng | Nguyên nhân thường gặp | Cách kiểm tra | Cách xử lý |
| --- | --- | --- | --- |
| `keytool` không được nhận diện | Không có trong `PATH` hoặc gọi nhầm JDK | `$env:JAVA_HOME`, `Test-Path $Keytool` | Dùng `"$env:JAVA_HOME\bin\keytool.exe"`; đặt `JAVA_HOME` = JBR. |
| `Alias <name> does not exist` | Sai `keyAlias` hoặc keystore khác | `keytool -list -keystore ...` | Dùng đúng alias đã tạo (`ourbudget`) và đúng tệp. |
| `Keystore was tampered with, or password was incorrect` | Sai mật khẩu/keystore hỏng | `keytool -list -v` | Nhập lại mật khẩu đúng; khôi phục keystore từ bản sao lưu. |
| `key.properties` không được đọc | Sai vị trí/tên tệp | `Test-Path src/mobile/android/key.properties` | Tạo đúng `src/mobile/android/key.properties`; không đặt trong `src/mobile/`. |
| `Release signing requires ...key.properties` | Chưa tạo tệp | Thông báo Gradle | Tạo `key.properties` theo mục C. |
| `Release signing configuration is missing: ...` | Thiếu `storeFile`/`keyAlias`/mật khẩu | Mở tệp kiểm tra | Điền đủ bốn thuộc tính, không để trống. |
| `The release keystore ... was not found` | `storeFile` sai đường dẫn/tên | So với tệp thực tế | Dùng đường dẫn tương đối từ `src/mobile/android` hoặc tuyệt đối với `/`. |
| `storeFile` lỗi do dấu `\` | `.properties` coi `\` là escape | Nội dung tệp | Đổi sang `/`, ví dụ `D:/keys/ourbudget-release.jks`. |
| Build dừng: `OurBudget release requires --dart-define=API_BASE_URL=...` | Thiếu URL, dùng HTTP/localhost hoặc có path/query | Lệnh build | Truyền origin HTTPS Render, không thêm `/api/v1` hay `/` cuối. |
| Build dừng: `SUPABASE_URL must be an HTTPS URL` | URL Supabase sai giao thức | Tham số `--dart-define` | Dùng `https://<project-ref>.supabase.co`. |
| Build dừng: `Provide a non-empty Supabase publishable or legacy anon key` | Key rỗng hoặc là secret | Tham số build | Dùng publishable/anon key của đúng dự án; không dùng `sb_secret_*`. |
| APK vẫn ký bằng debug | `key.properties` sai/không được đọc | `apksigner verify --print-certs` | Sửa cấu hình, build lại; kiểm tra DN `CN=OurBudget`. |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Khác chứng chỉ debug/release hoặc keystore cũ | So DN/SHA-256 hai APK | Gỡ bản cũ rồi cài; dữ liệu Supabase còn, đăng nhập lại. |
| `INSTALL_FAILED_VERSION_DOWNGRADE` | `versionCode` thấp hơn bản đã cài | So `versionCode` bằng `aapt2 dump badging` | Tăng `+N` trong `pubspec.yaml`, build lại. |
| `INSTALL_PARSE_FAILED_NO_CERTIFICATES` | APK không được ký đúng | `apksigner verify` | Kiểm tra `key.properties`/keystore; build lại, không cài APK từ thư mục `intermediates`. |
| `App not installed` / cài thủ công bị chặn | Chưa cho phép nguồn không rõ | Cài đặt điện thoại | Bật **Install unknown apps** cho trình quản lý tệp. |
| App báo không kết nối máy chủ | Mạng, Render ngủ, URL sai hoặc timeout | Health, Logcat, Render Logs | Thử lại sau cold start; kiểm tra URL đã nhúng; app timeout 10 s/15 s. |
| `CLEARTEXT communication ... not permitted` | Dùng `http://` trên bản release | Log app | Dùng HTTPS Render; không bật cleartext cho release. |
| Render trả 404/503 | Deploy thiếu route, DB/migration lỗi | Render Logs, health, gọi endpoint | Deploy đúng commit; sửa biến `DB_*` trên Render; health không kiểm tra DB. |
| API trả 401/403 | Phiên hết hạn, chưa xác minh email | `error.code` | Đăng nhập lại/xác minh email. |
| Gradle sync lỗi JDK | JDK không khớp | **Gradle JDK**, log `Unsupported class file` | Chọn JBR 25; không nâng Gradle/AGP. |
| `Starting the CLR failed with HRESULT 80004005` / `Unable to determine engine version` | Gradle daemon cũ giữ môi trường Flutter/JDK lỗi thời | Log build, chạy `gradlew --stop` | Dừng daemon rồi chạy lại script; daemon mới nhận `JAVA_HOME`/`PUB_CACHE` hiện tại. |
| `Multiple build operations failed` + `this and base files have different roots` | `PUB_CACHE` ở ổ khác dự án (`C:` vs `D:`) | `$env:PUB_CACHE`, `package_config.json` | Đặt `PUB_CACHE=D:\.pub-cache`, `gradlew --stop`, `flutter clean`, `flutter pub get`, sync lại. |
| `Could not create task ':<plugin>:generateDebugUnitTestConfig'` | Cùng nguyên nhân cross-drive | Log Gradle | Sửa `PUB_CACHE` như trên rồi chạy lại. |
| `Undefined Toolchain Download Repositories` / `Toolchain download repositories have not been configured` | Chưa áp dụng foojay resolver hoặc thiếu `toolchainUrl.*` | `settings.gradle.kts`, `gradlew --version` | Giữ plugin `org.gradle.toolchains.foojay-resolver-convention` 1.0.0; đặt `JAVA_HOME` = JBR 25; chạy `updateDaemonJvm --jvm-version=25`. |
| `OutOfMemoryError: Metaspace` ở `lintVitalAnalyzeRelease` | `MaxMetaspaceSize` quá thấp (512m) | Log Gradle, `gradle.properties` | Tăng `-XX:MaxMetaspaceSize=1024m`, `gradlew --stop`, build lại. |
| Gradle sync thất bại (lỗi chung) | JDK/SDK/AGP không khớp, thiếu dependency hoặc cache | Log **Build**, `flutter doctor -v` | Chọn JBR 25, cài SDK 36/NDK, kiểm tra `PUB_CACHE`, `flutter clean` + `flutter pub get`, sync lại. |
| `SDK location not found` | Thiếu `sdk.dir` | `android/local.properties` | Trỏ `sdk.dir` tới `E:\app\android-studio-sdk`. |
| Thiếu quyền `INTERNET` | Manifest bị sửa hoặc xóa | `AndroidManifest.xml` | Giữ `android.permission.INTERNET` và `ACCESS_NETWORK_STATE`; build lại. |
| `flutter`/`adb` không nhận diện | `PATH` thiếu | `Get-Command` | Thêm thư mục vào `PATH` hoặc dùng đường dẫn tuyệt đối. |
| `pub get`/tải dependency lỗi | Mạng, proxy, phiên bản Dart | Log lỗi | Kiểm tra mạng; dùng Flutter 3.50.1/Dart 3.14.0; chạy lại. |
| Lỗi biên dịch Dart/Java | Mã nguồn/dependency | `flutter analyze`, log | Sửa lỗi; `flutter clean` + `pub get` nếu cache hỏng. |
| Android SDK thiếu license | Chưa chấp nhận license | `flutter doctor -v` | `flutter doctor --android-licenses`. |

# Bảo mật và sao lưu

- Không commit `key.properties`, file `.jks`/`.keystore`, APK ký hoặc mật khẩu. Các mẫu đã có trong `src/mobile/android/.gitignore`; kiểm tra bằng `git check-ignore`.
- Không gửi keystore qua chat/email; sao lưu mã hóa ở hai nơi, một bản offline.
- Mất khóa ký: không thể cập nhật ứng dụng đã phát hành; người dùng phải gỡ và cài lại, mất dữ liệu cục bộ. Ghi lại SHA-1/SHA-256 và ngày tạo khóa.
- APK chỉ chứa URL backend, Supabase URL và publishable key — những giá trị client được phép công khai. Không chứa mật khẩu database, `SUPABASE_SECRET_KEY`, `service_role`, mật khẩu SMTP hay token Render.
- Không đưa `API_BASE_URL` về `http://`, IP LAN hay `10.0.2.2` cho bản phát hành; Gradle đã chặn nhưng không nên cố vượt.
- Giữ `minSdk 24`, `targetSdk 36` và các dependency hiện có; nâng cấp ngoài phạm vi tài liệu cần kiểm thử lại toàn bộ.

# Checklist phát hành

- [ ] `flutter doctor -v` sạch; đúng Flutter 3.50.1/Dart 3.14.0, JBR 25, SDK 36.
- [ ] `PUB_CACHE` cùng ổ với dự án (`D:\.pub-cache`); `package_config.json` không còn trỏ `C:`.
- [ ] `version` trong `pubspec.yaml` đúng (ví dụ `0.1.1+2`), `versionCode` lớn hơn bản trước.
- [ ] Keystore `ourbudget-release.jks` đã tạo, alias `ourbudget`, đã sao lưu hai nơi.
- [ ] `key.properties` đủ bốn thuộc tính, bị Git bỏ qua.
- [ ] `config/production.json` đúng ba khóa, bị Git bỏ qua; `production.example.json` không chứa giá trị thật.
- [ ] `API_BASE_URL=https://ourbudget.onrender.com` (HTTPS, không path).
- [ ] `flutter analyze` sạch, `flutter test` đạt.
- [ ] `tool/build-release.ps1` chạy thành công và tự xác minh chữ ký, phiên bản.
- [ ] Build release thành công, APK tại `build/app/outputs/flutter-apk/app-release.apk`.
- [ ] `apksigner` xác nhận chữ ký `CN=OurBudget`, SHA-256 khớp keystore.
- [ ] Cài trên điện thoại thật, đăng nhập và tải dữ liệu qua Render.
- [ ] Đã tăng `versionCode` so với bản phát hành trước.
- [ ] Đã lưu APK, tệp ký và ghi chú phiên bản; không commit bí mật.

# Ghi chú xác minh và giới hạn

- Ngày 02/12/2026 đã chạy và đạt: `flutter doctor -v`, `gradlew --version`, `gradlew help`, ba task `generateDebugUnitTestConfig` của plugin, `updateDaemonJvm --jvm-version=25`, `flutter analyze` (`No issues found!`), `flutter test` (49/49), build release `1.1.2+4`, build debug với cùng `production.json`, `apksigner verify` và `aapt2 dump badging`. Log nằm ở `src/logs/android-*.log`.
- Cùng ngày, đã kiểm tra thật Supabase Auth/PostgreSQL và backend Render: đăng ký/đăng nhập thử, `/api/v1/me`, ví, danh mục, giao dịch, ngân sách, chuyển ví và báo cáo đều trả đúng; tài khoản thử đã được xóa sau kiểm tra.
- Chưa cài APK lên điện thoại thật trong lần xác minh này vì máy không có thiết bị/emulator; các bước F.9/F.10 vẫn cần thực hiện trên thiết bị.
- Tài liệu không ghi mật khẩu/khóa; keystore `ourbudget-release.jks` và `key.properties` chỉ tồn tại cục bộ, bị Git bỏ qua.
- Đường dẫn JBR/SDK/Pub cache phản ánh máy phát triển hiện tại; máy khác cần sửa `JAVA_HOME`, `ANDROID_HOME`, `PUB_CACHE`, `Flutter SDK path`.
- URL Render được kiểm tra health ngày 02/12/2026; đăng nhập và tải dữ liệu thật đã được xác minh bằng tài khoản thử, không dùng dữ liệu người dùng thật.
- Android Studio có thể đổi tên menu giữa các phiên bản; các bước dùng menu hiện có của Android Studio đã cài (`AI-262.10968.63.2622.17032966`).
