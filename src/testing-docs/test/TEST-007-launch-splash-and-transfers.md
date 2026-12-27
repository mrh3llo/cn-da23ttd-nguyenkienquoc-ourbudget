# Kiểm thử màn hình khởi động và chuyển ví

Ngày 29/11/2026. Phạm vi gồm màn hình khởi động và phần chuyển ví của [Bước 7](../../docs/technical/TECHNICAL-005-IMPLEMENTATION-ROADMAP.md).

Màn hình Flutter hiển thị logo OurBudget ở giữa khi khởi tạo Supabase và khôi phục phiên. Logo hiện dần, nhích lên và nổi nhẹ. Khi bật chế độ giảm chuyển động, logo đứng yên. Ứng dụng tự mở Đăng nhập/Đăng ký khi chưa có phiên, hoặc mở Trang chủ khi khôi phục được phiên hợp lệ.

Trong Ghi giao dịch, mục Chuyển ví xuất hiện khi có ít nhất hai ví hoạt động. Sau khi chọn ví nguồn, ví đích và số tiền, biểu mẫu dùng API `POST /api/v1/transfers`. Lịch sử hiển thị hướng chuyển. Giao dịch chuyển ví được loại khỏi tổng thu và chi.

| Ca kiểm thử | Kết quả | Trạng thái |
| --- | --- | --- |
| Phân tích và hồi quy Flutter | `flutter analyze --no-pub` sạch. Bộ kiểm thử unit/widget đạt 30/30. | Đạt |
| Logo và điều hướng tự động | Widget test xác nhận vị trí logo thay đổi khi phiên đang tải, sau đó biểu mẫu xác thực tự xuất hiện. | Đạt |
| Biểu mẫu chuyển ví và lịch sử | Chọn được ví nhận. Tổng số dư giữ nguyên và Lịch sử hiện Ví nguồn → Ví đích. Kiểm thử dùng kho dữ liệu giả. | Đạt |
| Kiểm tra cú pháp PHP | Hai tệp xử lý API đều qua `php -l`. | Đạt |
| Chuyển 20.000 đ từ ví 75.000 đ sang ví 10.000 đ | HTTP 201, số dư lần lượt là 55.000 đ và 30.000 đ. | Đạt |
| Gửi lại cùng khóa và đổi nội dung | Cùng khóa và nội dung trả cùng ID với một bản ghi. Đổi số tiền với cùng khóa trả 409. | Đạt |
| Kiểm tra đầu vào | Thiếu khóa, trùng ví, ví ngoài tài khoản hoặc số tiền âm trả 422. | Đạt |
| Lỗi chèn bản ghi sau cập nhật số dư | Phản hồi 500 trong ca cố ý tạo lỗi. Cả hai số dư giữ nguyên. | Đạt |
| Hồi quy thu/chi | Các ca HTTP thu/chi và quản lý ví, danh mục đi kèm đều qua trên PostgreSQL 17 cục bộ. | Đạt |
| Hai yêu cầu chuyển ví chạy đồng thời | Chưa chạy ca tải đồng thời. | Chưa kiểm thử |
| Build và kiểm tra APK debug | Gradle hoàn tất, `apksigner verify` thành công. Gói có Flutter ARM64, package `com.ourbudget.ourbudget`, minSdk 24 và URL API USB. | Đạt |
| Màn hình khởi động trên điện thoại và kết nối USB | Chưa cài APK trên điện thoại thật. | Chưa kiểm thử |

Bước 7 còn luồng sửa và xóa giao dịch, xác minh kết quả sửa/xóa khi mất kết nối và gửi thông báo cho các thao tác sửa/xóa. Chưa triển khai backend mới lên máy chủ. Bản debug dùng cổng 8080 qua USB, theo [hướng dẫn cài Android](../../docs/guides/GUIDES-006-ANDROID-DEBUG-BUILD.md).

Lần chạy Flutter đầu tiên phát hiện ca biểu đồ dùng ngày cố định đã nằm ngoài khoảng bảy ngày. Đã đổi dữ liệu ca kiểm thử sang ngày hiện tại theo giờ Việt Nam và chạy lại cả bộ.

## APK

Tệp `src/mobile/build/app/outputs/flutter-apk/app-debug.apk` được build từ `src/mobile/` với `--debug --target-platform android-arm64 --dart-define=API_BASE_URL=http://127.0.0.1:8080`. SHA-256 là `9f8c2bf4dfbb90f9bf7d9dd4b22b8bcc7ecbf99fe9e97faaa1f171a7fb63b523`.

Để thử kết nối API từ điện thoại qua USB, chạy backend mới trên máy ở cổng 8080 và chạy `adb reverse tcp:8080 tcp:8080` trước khi mở ứng dụng. Log kiểm thử và build nằm trong `src/logs/`.
