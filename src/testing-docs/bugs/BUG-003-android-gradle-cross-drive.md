# BUG-003 — Gradle sync thất bại do Pub cache khác ổ đĩa

- **Ngày:** 02/12/2026
- **Môi trường:** Windows 10 22H2, Flutter 3.50.1 / Dart 3.14.0, Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20, JBR 25.0.4.1, Android SDK 36 / Build-Tools 36.0.0
- **Dự án:** `D:\.system\documents\School\DACN\git\src\mobile`
- **Mức độ:** chặn Gradle sync và build Android

## Hiện tượng

Android Studio sync và build báo:

```text
Multiple build operations failed.
    Could not create task ':flutter_secure_storage:generateDebugUnitTestConfig'.
    Could not create task ':shared_preferences_android:generateDebugUnitTestConfig'.
    Could not create task ':url_launcher_android:generateDebugUnitTestConfig'.

this and base files have different roots:
D:\...\src\mobile\build\flutter_secure_storage and
C:\Users\...\AppData\Local\Pub\Cache\hosted\pub.dev\flutter_secure_storage-11.2.0\android
```

Kèm các vấn đề môi trường:

- `Undefined Toolchain Download Repositories` khi chạy `updateDaemonJvm`.
- `java` trên `PATH` là JDK 27, trong khi dự án cần JBR 25.
- Flutter/Android Studio không thấy `PUB_CACHE`, `ANDROID_HOME` trong phiên mới.

## Nguyên nhân gốc

1. `PUB_CACHE` mặc định nằm ở `C:\Users\_koocs\AppData\Local\Pub\Cache`, còn dự án ở `D:`.
2. Flutter đưa plugin vào Gradle dưới dạng project con trỏ trực tiếp vào thư mục trong Pub cache. Khi tạo `generateDebugUnitTestConfig`, AGP tính đường dẫn tương đối giữa thư mục build (`D:`) và thư mục plugin (`C:`). `Path.relativize` ném `IllegalArgumentException: this and base files have different roots` vì hai đường dẫn khác ổ đĩa.
3. `android/gradle/gradle-daemon-jvm.properties` yêu cầu Java 25. JDK 27 trên `PATH` không khớp; nếu `JAVA_HOME` không trỏ JBR 25 và criteria thiếu URL tải, Gradle báo `Undefined Toolchain Download Repositories`.

## Cách sửa

Đã áp dụng thay đổi tối thiểu, không nâng Flutter/Gradle/AGP/Kotlin:

- Đặt `PUB_CACHE=D:\.pub-cache` (cùng ổ `D:` với dự án) ở cấp người dùng Windows.
- Đặt `JAVA_HOME=E:\app\android-studio\jbr` (JBR 25) và `ANDROID_HOME=E:\app\android-studio-sdk`.
- Thêm Flutter `bin`, JBR `bin`, `platform-tools`, `cmdline-tools\latest\bin`, `emulator` vào PATH người dùng.
- Dừng Gradle daemon, `flutter clean`, xóa `android\.gradle` / `android\.kotlin`, chạy lại `flutter pub get`.
- Giữ nguyên `gradle-daemon-jvm.properties` (`toolchainVersion=25` + các dòng `toolchainUrl.*`); không tải JDK mới.
- `settings.gradle.kts`: thêm `org.gradle.toolchains.foojay-resolver-convention` 1.0.0 để `updateDaemonJvm` tính được `toolchainUrl.*` (trước đó báo `Toolchain download repositories have not been configured`).
- `gradle.properties`: tăng `-XX:MaxMetaspaceSize` từ `512m` lên `1024m`; lint lần đầu của bản rebuild chết vì `OutOfMemoryError: Metaspace` ở `:jni:lintVitalAnalyzeRelease`.
- Không sửa `build.gradle.kts` hay mã ứng dụng.

## Xác minh

| Bước | Kết quả |
| --- | --- |
| `flutter doctor -v` | Flutter 3.50.1, Android SDK 36, Java = JBR 25.0.4.1, licenses accepted |
| `gradlew --version` | Launcher JVM 25.0.4.1; `Daemon JVM: Compatible with Java 25 ... (from gradle/gradle-daemon-jvm.properties)` |
| `gradlew help` | `BUILD SUCCESSFUL` |
| `:flutter_secure_storage:generateDebugUnitTestConfig` và hai plugin còn lại | `BUILD SUCCESSFUL` (78 tasks) |
| `gradlew updateDaemonJvm --jvm-version=25` | `BUILD SUCCESSFUL`, criteria có `toolchainUrl.*` |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 46/46 passed |
| `flutter build apk --release` | `✓ Built ...app-release.apk` (59.784.199 bytes) |
| `apksigner verify` | `Verifies`, v2 scheme, chứng chỉ `CN=OurBudget`, SHA-256 khớp keystore |
| `aapt2 dump badging` | `versionCode='2'`, `versionName='0.1.1'`, minSdk 24, targetSdk 36 |

Log chi tiết nằm trong `src/logs/android-*.log` (thư mục log bị Git bỏ qua).

## Tệp thay đổi

- `src/mobile/pubspec.yaml`: `version: 0.1.0+1` → `version: 0.1.1+2`.
- `src/mobile/android/settings.gradle.kts`: thêm foojay resolver 1.0.0 cho `updateDaemonJvm`.
- `src/mobile/android/gradle.properties`: `MaxMetaspaceSize` 512m → 1024m cho lint release.
- `src/docs/guides/GUIDES-007-ANDROID-RELEASE-BUILD.md`: bổ sung `PUB_CACHE`, Gradle daemon JVM criteria, troubleshooting cross-drive/lint và kết quả xác minh.
- `src/docs/guides/GUIDES-005-ANDROID-GRADLE-SETUP.md`: tài liệu kỹ thuật môi trường.

## Việc còn lại

- Cài APK lên điện thoại thật, đăng nhập và tải dữ liệu qua `https://ourbudget.onrender.com` để xác minh DB thật.
- Không có thay đổi nào được commit/push.
