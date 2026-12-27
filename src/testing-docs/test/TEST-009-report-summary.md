# Kiểm thử Bước 9 – Số liệu báo cáo thu chi

Phạm vi gồm API báo cáo và màn hình số liệu ban đầu của UC22. Flutter mở báo cáo từ Ngân sách hoặc Cá nhân và lọc theo tháng hoặc ví. Kỳ mặc định là tháng hiện tại theo giờ Việt Nam. API dùng giao dịch đã lưu để tính tổng thu, tổng chi, phân bổ chi theo danh mục và chuỗi tuần. Toàn bộ khoản thu, chi và tên danh mục được trình bày bằng văn bản. [Lộ trình](../../docs/technical/TECHNICAL-005-IMPLEMENTATION-ROADMAP.md) · [Hợp đồng HTTP](../../docs/technical/TECHNICAL-002-HTTP-API-CONTRACT.md#báo-cáo-thu-chi)

## Kết quả

| Ca kiểm thử | Kết quả quan sát | Trạng thái |
| --- | --- | --- |
| Hợp đồng và phân quyền | HTTP 401 khi thiếu phiên. Ngày không tồn tại, kỳ đảo chiều và kỳ quá 366 ngày trả 422. Khi dùng ID ví của tài khoản khác, kết quả trống. | Đạt |
| Tổng, danh mục và tuần dùng cùng dữ liệu | Với tháng 11/2026, phạm vi 16–29/11 và ví thử, tổng thu 10.000 đ, tổng chi 25.000 đ. Hàng danh mục và các tổng theo tuần khớp các số này. | Đạt |
| Ranh giới ngày và tuần trống | Báo cáo ngày 28/11 tính khoản chi 25.000 đ và bỏ khoản thu ngày 29/11. Chuỗi tuần bắt đầu thứ Hai, tuần 16/11 trả số 0. | Đạt |
| Kỳ chỉ có chuyển ví hoặc ví không có giao dịch | Các trường tiền trả chuỗi `0`, danh mục trống và `has_transactions=false`. | Đạt |
| Đổi bộ lọc nhanh, lỗi tải và thử lại | Widget test đổi tháng trong khi yêu cầu cũ đang chờ. Lỗi từ yêu cầu cũ bị bỏ qua. Đổi ví gửi đúng ID, lỗi hiện nút thử lại, kỳ trống hiện thông báo riêng và thử lại hiển thị được dữ liệu. | Đạt |
| Điều hướng | Widget test mở báo cáo từ Ngân sách và Cá nhân, rồi dùng nút quay lại của màn hình. Ứng dụng trở về đúng tab. | Đạt |
| Hồi quy PHP | Cú pháp PHP đạt. Kịch bản HTTP đi qua tạo ví, thu, chi, chuyển ví, gửi lại và các ca báo cáo trên PostgreSQL 17 cục bộ. | Đạt |
| Hồi quy Flutter | `flutter analyze --no-pub` sạch, `flutter test --no-pub --concurrency=1` đạt 33/33. | Đạt |

Các bài kiểm thử nằm trong [transactions-test.php](../../backend/tests/transactions-test.php) và [report_filters_test.dart](../../mobile/test/report_filters_test.dart). Log kiểm thử nằm trong `src/logs/`.

Biểu đồ vòng, cột nhóm và tự làm mới một màn hình báo cáo đang mở khi dữ liệu thay đổi từ bên ngoài còn chờ. Báo cáo hiện tải lại khi mở màn hình hoặc đổi bộ lọc. Chưa kiểm thử trên điện thoại thật hoặc Supabase từ xa.
