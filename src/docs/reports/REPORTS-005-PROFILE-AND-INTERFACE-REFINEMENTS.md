# Cập nhật giao diện và tài khoản OurBudget

- Trang chủ, Lịch sử và Ngân sách dùng chỉ báo tiến trình tuyến tính khi kéo để làm mới. Khoảng cách 16 điểm chỉ xuất hiện khi đang tải. Báo cáo dùng vạch phân cách theo màu viền của Design System giữa các mục trong từng nhóm.
- Chuông thông báo nằm trên thanh tiêu đề của cả bốn màn hình chính (Trang chủ, Lịch sử, Ngân sách, Cá nhân) và mở danh sách 20 giao dịch ghi gần nhất. API trả thời điểm ghi từ CSDL. Bộ nhớ đệm mã hóa trên thiết bị được lưu riêng theo tài khoản. Mở màn hình hoặc kéo làm mới đồng bộ dữ liệu; bộ đếm 30 giây chỉ tính lại nhãn thời gian và dừng khi rời màn hình hoặc đưa ứng dụng xuống nền.
- Trang Cá nhân mở màn hình Trợ giúp và phản hồi và Giới thiệu ứng dụng. Trợ giúp đang ở trạng thái vô hiệu hóa. Phản hồi mở biểu mẫu trong trình duyệt ngoài. Chỉnh sửa hồ sơ và ảnh đại diện vẫn nằm trong Thông tin tài khoản.
- Đổi mật khẩu dùng Supabase Auth để xác minh mật khẩu hiện tại rồi cập nhật mật khẩu mới. Biểu mẫu báo lỗi chung dưới ba trường và khóa nút gửi trong lúc xử lý. Tùy chọn đổi mật khẩu bị vô hiệu hóa với tài khoản chưa có mật khẩu hiện tại.

[Hợp đồng HTTP](../technical/TECHNICAL-002-HTTP-API-CONTRACT.md) mô tả trường `created_at` và tùy chọn sắp xếp. CSDL đã có cột thời điểm ghi giao dịch, nên đợt này không cần migration hay cập nhật `schema.sql`.

## Tệp triển khai

- Mới trong `src/mobile/lib/features/profile/presentation/`: `transaction_notifications_page.dart`, `profile_info_pages.dart` và `change_password_page.dart`.
- Cập nhật `profile_page.dart`, `auth_repository.dart`, `ledger_list.dart`, `budgets_page.dart` và `reports_page.dart`. `pubspec.yaml` và `pubspec.lock` khai báo trực tiếp phiên bản `url_launcher` đã có trong dự án.
- Cập nhật `FinanceDirectory.php` và hợp đồng HTTP. Tạo `profile_enhancements_test.dart` và bổ sung ca kiểm thử trong `auth_controller_test.dart`, `budget_read_test.dart`, `report_filters_test.dart`.

## Kết quả kiểm chứng

| Kiểm tra | Kết quả |
| --- | --- |
| Flutter unit/widget | 40/40 đạt. Bao gồm khoảng cách khi kéo làm mới, phân cách thống kê, chuyển màn hình, gọi trình duyệt và xử lý lỗi, đổi mật khẩu đúng/sai trên máy chủ Auth giả lập. |
| Thông báo | Đạt với ba loại giao dịch. Nhãn đổi sau 30 giây, số lượt gọi API giữ nguyên, đồng hồ dừng khi app xuống nền và dữ liệu đã lưu còn đọc được khi mất kết nối. |
| PHP và PostgreSQL thử | Kiểm tra cú pháp PHP đạt. Truy vấn kiểm thử xác nhận dấu thời gian `+07:00`, hai thứ tự sắp xếp và phạm vi theo tài khoản. |
| Phân tích tĩnh và build | `flutter analyze` sạch. Build APK debug từ Flutter thành công. |

APK dùng API `http://127.0.0.1:8080` cho kiểm thử cục bộ qua ADB reverse. Chưa cài APK lên điện thoại, chưa đổi mật khẩu của tài khoản Supabase thật và chưa triển khai API lên máy chủ.
