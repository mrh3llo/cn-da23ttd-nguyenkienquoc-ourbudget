<div align="center">

# Our Budget

**Ứng dụng quản lý chi tiêu cá nhân**

[![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)](https://dart.dev/)
[![PHP](https://img.shields.io/badge/PHP-777BB4?logo=php&logoColor=white)](https://www.php.net/)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org/)
[![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com/)
[![Render](https://img.shields.io/badge/Render-000000?logo=render&logoColor=white)](https://render.com/)
[![Android](https://img.shields.io/badge/Android-3DDC84?logo=android&logoColor=white)](https://www.android.com/)

Môn học: Thực tập Đồ án Chuyên ngành

[Giới thiệu](#giới-thiệu) · [Chức năng](#chức-năng-chính) · [Cài đặt](#cài-đặt-và-build) · [Kiểm thử](#kiểm-thử) · [Tác giả](#tác-giả)

</div>

## Giới thiệu

Our Budget là ứng dụng quản lý chi tiêu cá nhân trên Android, được phát triển nhằm hỗ trợ người dùng, đặc biệt là sinh viên, theo dõi thu nhập, chi tiêu và số dư ví một cách thuận tiện. Dự án hướng đến việc nâng cao kiến thức chuyên môn về phát triển phần mềm, đồng thời vận dụng kiến thức quản lý tài chính cá nhân vào thực tế.

Ứng dụng cung cấp giao diện thống nhất, hỗ trợ quản lý giao dịch, lập ngân sách và thống kê tài chính. Backend được triển khai trên Render; CSDL PostgreSQL được triển khai trên Supabase, cho phép ứng dụng kết nối qua Internet mà không cần chạy máy chủ cục bộ.

## Mục tiêu

- Hỗ trợ ghi nhận và theo dõi các khoản thu, chi.
- Quản lý số dư theo từng ví và chuyển tiền giữa các ví.
- Lập ngân sách theo danh mục chi tiêu.
- Cung cấp thông tin thống kê phục vụ việc theo dõi tài chính cá nhân.
- Vận dụng kiến trúc ứng dụng di động, API và cơ sở dữ liệu quan hệ vào một sản phẩm thực tế.

## Chức năng chính

| Chức năng | Mô tả |
| --- | --- |
| Quản lý thu chi | Ghi nhận và theo dõi các giao dịch thu nhập, chi tiêu. |
| Quản lý ví | Quản lý tên ví, loại ví và số dư. |
| Chuyển ví | Ghi nhận giao dịch chuyển tiền giữa các ví. |
| Quản lý ngân sách | Thiết lập ngân sách và theo dõi chi tiêu theo danh mục. |
| Lịch sử | Tra cứu các giao dịch đã ghi nhận. |
| Thống kê | Tổng hợp thông tin thu chi phục vụ theo dõi tài chính. |
| Thông báo | Hiển thị thông báo liên quan đến giao dịch. |
| Quản lý tài khoản | Đăng ký, đăng nhập và quản lý thông tin tài khoản. |

## Hình ảnh giao diện

<p align="center">
  <img src="src/docs/images/home.jpg" alt="Trang chủ" width="220" />
  <img src="src/docs/images/history.jpg" alt="Lịch sử" width="220" />
  <img src="src/docs/images/budget.jpg" alt="Ngân sách" width="220" />
</p>

## Công nghệ sử dụng

| Thành phần | Công nghệ | Vai trò |
| --- | --- | --- |
| Mobile | Flutter, Dart | Xây dựng giao diện và logic ứng dụng Android |
| Backend | PHP | Xử lý API và nghiệp vụ |
| Cơ sở dữ liệu | PostgreSQL | Lưu trữ dữ liệu quan hệ |
| Nền tảng dữ liệu | Supabase | Hạ tầng cơ sở dữ liệu |
| Triển khai | Render | Vận hành backend trên Internet |
| Công cụ phát triển | Android Studio | Phát triển, kiểm thử và build APK |
| Thiết kế | Figma | Thiết kế giao diện và hệ thống thiết kế |

## Kiến trúc hệ thống

Sơ đồ dưới đây mô tả kiến trúc tổng quan theo các thành phần công nghệ của dự án.

```mermaid
flowchart LR
    U[Người dùng] --> M[Android App - Flutter / Dart]
    M <-->|Đọc và cập nhật cache| C[(Bộ nhớ cục bộ)]
    M <-->|HTTPS / API| B[PHP Backend - Render]
    B <-->|Truy vấn và giao dịch| D[(PostgreSQL - Supabase)]
```

### Đồng bộ và toàn vẹn dữ liệu

- Bộ nhớ đệm cục bộ hỗ trợ hiển thị nhanh danh mục, loại ví và dữ liệu ví.
- Backend đồng bộ dữ liệu hiển thị với cơ sở dữ liệu.
- Số dư trong cache không được sử dụng làm nguồn quyết định tính hợp lệ của giao dịch.
- Các thao tác tài chính phải được xác thực với dữ liệu phía máy chủ; cơ chế giao dịch và khóa ví giúp hạn chế sai lệch khi có yêu cầu đồng thời.

## Cấu trúc mã nguồn

Cấu trúc tổng quan (không liệt kê toàn bộ tệp và thư mục con):

```text
.
├── progress-report/       # Báo cáo tiến độ
├── src/
│   ├── backend/           # Mã nguồn backend PHP
│   ├── mobile/            # Ứng dụng Flutter
│   └── docs/              # Tài liệu dự án
├── thesis/                # Tài liệu báo cáo đồ án
├── .dockerignore
├── .gitignore
├── Dockerfile
└── README.md
```

## Cài đặt và build

### Yêu cầu môi trường

- Windows và PowerShell.
- Git, Flutter SDK (kèm Dart), Android Studio, Android SDK và JDK tương thích với dự án.
- Thiết bị Android hoặc trình giả lập để kiểm thử.
- Kết nối Internet để tải thư viện và truy cập backend.

### 1. Tải mã nguồn

```powershell
git clone https://github.com/mrh3llo/cn-da23ttd-nguyenkienquoc-ourbudget.git
Set-Location cn-da23ttd-nguyenkienquoc-ourbudget/src/mobile
flutter doctor -v
flutter pub get
```

### 2. Cấu hình backend

Backend triển khai: [https://ourbudget.onrender.com](https://ourbudget.onrender.com).

Kiểm tra cấu hình API hiện có trong mã nguồn Flutter và sử dụng URL Render cho cả Debug và Release. Giữ nguyên đường dẫn API bổ sung (nếu có) theo cấu hình dự án. Không sao chép toàn bộ `.env` của backend vào ứng dụng mobile.

Các lệnh build bên dưới giả định cấu hình API đã hoàn tất. Nếu dự án sử dụng `--dart-define` hoặc build flavor, cần truyền tham số tương ứng theo tài liệu build thực tế.

### 3. Chạy ứng dụng để kiểm thử

```powershell
flutter devices
flutter run
```

### 4. Build Debug APK

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

Đường dẫn đầu ra mặc định: `src/mobile/build/app/outputs/flutter-apk/app-debug.apk`.

### 5. Build Release APK

Tạo release keystore bằng `keytool` hoặc Android Studio, cấu hình signing trong Gradle theo hướng dẫn của dự án. Không sử dụng debug key để phát hành chính thức. Sau khi hoàn tất cấu hình:

```powershell
flutter build apk --release
```

Đường dẫn đầu ra mặc định: `src/mobile/build/app/outputs/flutter-apk/app-release.apk`.

Giữ nguyên Application ID và khóa ký khi phát hành bản cập nhật. Sao lưu khóa ký an toàn; không đưa khóa hoặc mật khẩu lên GitHub.

### 6. Build bằng Android Studio

1. Mở thư mục `src/mobile` dưới dạng dự án Flutter.
2. Kiểm tra SDK và tải dependencies.
3. Chọn thiết bị Android để chạy kiểm thử.
4. Sử dụng chức năng build Flutter hoặc PowerShell tích hợp trong Android Studio để thực hiện các lệnh build ở trên.
5. Với bản release, kiểm tra cấu hình ký và URL backend trước khi phân phối APK.

### Tài liệu hướng dẫn chi tiết

Xem cây tài liệu, quy trình tạo APK và đặc tả nghiệp vụ. [Mục lục](src/docs/README.md) · [Tạo APK debug](src/docs/guides/GUIDES-006-ANDROID-DEBUG-BUILD.md) · [Tạo APK release](src/docs/guides/GUIDES-007-ANDROID-RELEASE-BUILD.md) · [Kỳ ngân sách](src/docs/features/FEATURES-001-BUDGET-PERIODS.md)

## Tải ứng dụng

Xem thay đổi, hướng dẫn cài đặt và cách kiểm tra APK Android của OurBudget 1.1.2, bản dựng 6. [Ghi chú phát hành](src/docs/releases/RELEASES-001-OURBUDGET-1-1-2.md) · [GitHub Releases](https://github.com/mrh3llo/cn-da23ttd-nguyenkienquoc-ourbudget/releases)

## Kiểm thử

Kết quả được ghi nhận theo thông tin kiểm thử của dự án:

| Hạng mục | Kết quả |
| --- | --- |
| `flutter pub get` | Đạt |
| `flutter analyze` | Đạt |
| `git diff --check` | Đạt |
| Kiểm thử Flutter | 45 kiểm thử đạt |
| Kiểm tra tích hợp API trên PostgreSQL cục bộ | 26 kiểm tra đạt |

Các kết quả trên phản ánh đợt kiểm thử đã được báo cáo, không phải kết quả CI trực tiếp của commit hiện tại. Kiểm thử API cục bộ không thay thế việc kiểm thử trên backend Render và APK release thực tế.

## Bảo mật

- Không công khai `.env`, thông tin kết nối cơ sở dữ liệu, JWT secret, khóa API riêng tư hoặc release keystore.
- Không lưu mật khẩu dưới dạng văn bản thuần trong mã nguồn hoặc nhật ký.
- Xác thực và kiểm tra quyền truy cập ở backend.
- Sử dụng HTTPS khi kết nối backend triển khai.

## Hướng phát triển

Các định hướng đề xuất cho phiên bản tương lai:

- Mở rộng báo cáo và biểu đồ thống kê tài chính.
- Bổ sung nhắc nhở ngân sách và giao dịch định kỳ.
- Cải thiện trải nghiệm ngoại tuyến và đồng bộ dữ liệu.
- Tối ưu hiệu năng, khả năng tiếp cận và quy trình kiểm thử tự động.

## Tác giả

| Thông tin | Nội dung |
| --- | --- |
| Họ và tên | Nguyễn Kiến Quốc |
| Mã số sinh viên | 110123163 |
| Mã lớp | DA23TTD |
| Trường | Đại học Trà Vinh |
| Giảng viên hướng dẫn | ThS. Trịnh Quốc Việt |
| Liên hệ | Qua mục Issues của repository |

<!-- Bổ sung địa chỉ liên hệ công khai dành cho dự án sau khi xác nhận quyền công bố. -->

Góp ý hoặc báo lỗi tại [GitHub Issues](https://github.com/mrh3llo/cn-da23ttd-nguyenkienquoc-ourbudget/issues).

## Lời cảm ơn

Xin chân thành cảm ơn ThS. Trịnh Quốc Việt và quý thầy cô Trường Đại học Trà Vinh đã tận tình hướng dẫn, hỗ trợ trong quá trình học tập và thực hiện đồ án môn học.

---

<div align="center">
  <strong>Our Budget — Quản lý chi tiêu cá nhân</strong>
</div>
