# Cấu hình môi trường Flutter/Gradle cho OurBudget trên Windows

Tài liệu kỹ thuật cho máy phát triển đang dùng. Quy trình build release đầy đủ nằm trong [ANDROID_RELEASE_BUILD_GUIDE.md](ANDROID_RELEASE_BUILD_GUIDE.md). Các giá trị dưới đây đã được chạy và xác minh ngày 02/12/2026.

## 1. Biến môi trường

| Biến | Giá trị | Vai trò |
| --- | --- | --- |
| `JAVA_HOME` | `E:\app\android-studio\jbr` | JBR 25.0.4.1 dùng cho Flutter và Gradle; không dùng JDK 27 trên `PATH` |
| `ANDROID_HOME` / `ANDROID_SDK_ROOT` | `E:\app\android-studio-sdk` | Android SDK 36, Build-Tools 36.0.0 |
| `PUB_CACHE` | `D:\.pub-cache` | Pub cache cùng ổ `D:` với dự án |

Đặt cố định ở cấp người dùng Windows (không cần quyền admin):

```powershell
[Environment]::SetEnvironmentVariable('JAVA_HOME', 'E:\app\android-studio\jbr', 'User')
[Environment]::SetEnvironmentVariable('ANDROID_HOME', 'E:\app\android-studio-sdk', 'User')
[Environment]::SetEnvironmentVariable('ANDROID_SDK_ROOT', 'E:\app\android-studio-sdk', 'User')
[Environment]::SetEnvironmentVariable('PUB_CACHE', 'D:\.pub-cache', 'User')
New-Item -ItemType Directory -Force -Path 'D:\.pub-cache' | Out-Null
```

Mở PowerShell/Android Studio mới sau khi đặt. Thêm vào PATH người dùng nếu cần gọi trực tiếp:

- `%JAVA_HOME%\bin`
- `%ANDROID_HOME%\platform-tools`
- thư mục `bin` của Flutter SDK
- `%ANDROID_HOME%\cmdline-tools\latest\bin`

Không cần gỡ JDK 27 khỏi máy; `JAVA_HOME` là biến quyết định phiên bản JDK mà Flutter/Gradle dùng.

## 2. Vì sao `PUB_CACHE` phải cùng ổ với dự án

Flutter đưa plugin vào Gradle như project con, thư mục nguồn nằm trong Pub cache. Nếu cache ở `C:` và dự án ở `D:`, AGP không tính được đường dẫn tương đối khi tạo `generateDebugUnitTestConfig`:

```text
Multiple build operations failed.
    Could not create task ':flutter_secure_storage:generateDebugUnitTestConfig'.
this and base files have different roots: D:\...\build\flutter_secure_storage and C:\...\Pub\Cache\...
```

Đặt `PUB_CACHE` cùng ổ với dự án là cách sửa gốc. Cache cũ trên `C:` có thể giữ nguyên cho dự án khác.

Kiểm tra sau `flutter pub get`:

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile'
(Select-String .dart_tool\package_config.json -Pattern 'Pub/Cache').Count      # 0
(Select-String .dart_tool\package_config.json -Pattern 'D:/.pub-cache').Count # > 0
```

## 3. Gradle daemon JVM criteria

`android/gradle/gradle-daemon-jvm.properties` do Gradle sinh, khai báo `toolchainVersion=25` và các dòng `toolchainUrl.*`. Gradle 9.5 chọn JVM daemon theo tiêu chí này. Khi `JAVA_HOME` trỏ JBR 25, Gradle dùng JDK cục bộ và không tải JDK.

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile\android'
.\gradlew.bat --version
```

Kết quả mong đợi:

```text
Launcher JVM:  25.0.4.1 (JetBrains s.r.o. ...)
Daemon JVM:    Compatible with Java 25, any vendor ... (from gradle/gradle-daemon-jvm.properties)
```

- `settings.gradle.kts` áp dụng `org.gradle.toolchains.foojay-resolver-convention` 1.0.0. Plugin này cung cấp toolchain download repositories để `updateDaemonJvm` sinh `toolchainUrl.*`; thiếu nó, Gradle báo `Toolchain download repositories have not been configured.`
- Chạy `.\gradlew.bat updateDaemonJvm --jvm-version=25` khi muốn đổi JVM yêu cầu (đã xác minh thành công).
- Không xóa các dòng `toolchainUrl.*`. Nếu gặp `Undefined Toolchain Download Repositories`, kiểm tra plugin foojay và đặt `JAVA_HOME` = JBR 25 để khớp criteria thay vì tải JDK mới.
- Không nâng Gradle/AGP/Kotlin chỉ để xử lý cảnh báo deprecation.

### Bộ nhớ Gradle cho lint

`android/gradle.properties` dùng `-Xmx1280m -XX:MaxMetaspaceSize=1024m -XX:ReservedCodeCacheSize=256m`. Metaspace 512m từng làm `:jni:lintVitalAnalyzeRelease` chết với `OutOfMemoryError: Metaspace`; 1024m đã build release thành công. Giữ heap 1280m để phù hợp máy ít RAM, không tăng song song/worker.

## 4. Làm sạch khi đổi cache hoặc cấu hình

```powershell
Set-Location 'D:\.system\documents\School\DACN\git\src\mobile\android'
.\gradlew.bat --stop
Set-Location ..
flutter clean
Remove-Item -Recurse -Force 'android\.gradle','android\.kotlin' -ErrorAction SilentlyContinue
flutter pub get
```

`flutter clean` xóa `build/`, `.dart_tool/` và `.flutter-plugins-dependencies`; `flutter pub get` tạo lại theo `PUB_CACHE` hiện tại.

## 5. Kết quả xác minh 02/12/2026

| Kiểm tra | Kết quả |
| --- | --- |
| `flutter doctor -v` | Flutter 3.50.1, Dart 3.14.0, Android SDK 36, Java JBR 25.0.4.1, licenses accepted |
| `gradlew --version` | Daemon JVM tương thích Java 25, không tải JDK |
| `gradlew help` | `BUILD SUCCESSFUL` |
| `generateDebugUnitTestConfig` cho 3 plugin | `BUILD SUCCESSFUL` |
| `gradlew updateDaemonJvm --jvm-version=25` | `BUILD SUCCESSFUL`, criteria có `toolchainUrl.*` |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 46/46 passed |
| Release build `0.1.1+2` | APK 59.784.199 bytes, v2 signature, `CN=OurBudget` |

Log: `src/logs/android-doctor-d-drive.log`, `android-gradle-version.log`, `android-gradle-sync-check.log`, `android-gradle-unit-test-config.log`, `android-updateDaemonJvm-run.log`, `android-analyze-release-prep.log`, `android-flutter-tests-release-prep.log`, `android-release-build-0.1.1-final.log`, `android-release-apksigner-verify.log`.

## 6. Cảnh báo không cần xử lý

- `android.builtInKotlin=false` và `android.newDsl=false` là deprecation của AGP 9.3; dự án vẫn build/sync bình thường.
- `Chrome` và `Visual Studio` báo thiếu trong `flutter doctor` không ảnh hưởng build Android.
- JDK 27 vẫn nằm trên `PATH` hệ thống; chỉ cần `JAVA_HOME` trỏ JBR 25.

## 7. Giới hạn

- Đường dẫn phản ánh máy phát triển hiện tại; máy khác phải sửa `JAVA_HOME`, `ANDROID_HOME`, `PUB_CACHE`, Flutter SDK path.
- Chưa cài APK lên thiết bị thật và chưa đăng nhập qua Render trong lần xác minh này.
