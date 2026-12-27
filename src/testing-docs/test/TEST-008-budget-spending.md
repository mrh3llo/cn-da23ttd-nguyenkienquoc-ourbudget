# Kiểm thử Bước 8 – Đọc ngân sách và cảnh báo theo hạn mức

Phạm vi là phần đọc của [Bước 8](../../docs/technical/TECHNICAL-005-IMPLEMENTATION-ROADMAP.md) và [hợp đồng API](../../docs/technical/TECHNICAL-002-HTTP-API-CONTRACT.md#đọc-ngân-sách-chi-tiêu). Kiểm thử dùng PHP 8.2, PostgreSQL 17 cục bộ với CSDL riêng và unit/widget test Flutter.

API đọc ngân sách tổng và ngân sách theo danh mục chi từ lược đồ hiện có. Tab Ngân sách hiển thị danh sách và số đã chi theo kỳ. Trang chủ ưu tiên ngân sách tổng còn hiệu lực, sau đó xét ngày kết thúc sớm hơn, ngày bắt đầu muộn hơn và ID nhỏ hơn. Flutter tải lại ngân sách sau khi máy chủ xác nhận giao dịch. Nếu lỗi đọc xảy ra, giao dịch vẫn được báo đã lưu và người dùng có thể tải lại riêng phần ngân sách.

| Ca kiểm thử | Kết quả quan sát | Trạng thái |
| --- | --- | --- |
| Cú pháp PHP | `php -l` đạt với bộ định tuyến, lớp truy vấn và script kiểm thử. | Đạt |
| Giờ Việt Nam và ranh giới kỳ | Khoản chi trước đầu kỳ bị loại. Khoản đúng đầu kỳ và ở cuối ngày kết thúc được tính. Khoản đúng đầu ngày kế tiếp bị loại khỏi kỳ ngắn và được tính vào kỳ dài hơn. | Đạt |
| Ngân sách tổng, ngân sách danh mục, phạm vi tài khoản | Kỳ ngắn tổng trả 101.000 đ, kỳ dài tổng trả 103.000 đ, danh mục trả 80.000 đ. Khoản thu và chuyển ví bị loại. Tài khoản thứ hai chỉ thấy ngân sách của mình và khoản chi 42 đ. | Đạt |
| Ưu tiên và phân trang | Trang một trả ngân sách tổng còn hiệu lực kết thúc sớm nhất và báo còn trang sau. | Đạt |
| HTTP và xác thực | `GET /api/v1/budgets` trả 401 khi thiếu phiên. Phiên hợp lệ nhận 200, số đã chi và hạn mức có dạng chuỗi. | Đạt |
| Bốn mốc hạn mức | Widget hiển thị 79% An toàn, 80% Cảnh báo, 100% Chạm hạn mức, 101% Vượt hạn mức. Ở 101%, thanh tiến trình đầy và nhãn vẫn là 101%. | Đạt |
| Lỗi tải ngân sách sau ghi | Kiểm thử ViewModel xác nhận thao tác lưu vẫn thành công khi đọc ngân sách lỗi. Thử lại cập nhật được dữ liệu và phản hồi cũ đến muộn không ghi đè kết quả mới. | Đạt |
| Hồi quy | `flutter analyze --no-pub` sạch, `flutter test --no-pub --concurrency=1` đạt 32/32. Script hồi quy giao dịch PHP chạy qua các ca thu, chi và chuyển ví trên API cục bộ. | Đạt |
| Tạo, sửa, xóa và chống trùng ngân sách | Còn trong phạm vi triển khai tiếp theo. Các ca hiện tại tạo dữ liệu ngân sách bằng fixture SQL. | Chưa thực hiện |
| Đổi số chi hoặc chuyển kỳ sau sửa/xóa giao dịch | Còn phụ thuộc luồng sửa/xóa của Bước 7. | Chưa kiểm thử |

Tệp kiểm thử chính gồm [budget-spending-test.php](../../backend/tests/budget-spending-test.php) và [budget_read_test.dart](../../mobile/test/budget_read_test.dart). Các log cục bộ nằm trong `src/logs/`. Chưa kiểm thử trên điện thoại hoặc Supabase từ xa.
