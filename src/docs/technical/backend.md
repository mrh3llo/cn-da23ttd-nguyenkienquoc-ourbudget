# API PHP của OurBudget

Backend dùng PHP 8.2, PDO PostgreSQL, PHPMailer và firebase/php-jwt. Flutter gọi API REST theo phiên bản. Thông tin xác thực PostgreSQL chỉ lưu phía máy chủ.

## Cấu hình và vận hành

- Cài phụ thuộc Composer và bật `pdo_pgsql` và `openssl`. Sao chép `src/backend/.env.example` thành `src/backend/.env` và cập nhật thông số kết nối. [Thiết lập Backend API](../guides/BACKEND_API_SETUP.md)
- Giữ `DB_SSLMODE=require` để mã hóa kết nối. Nếu không truy cập được địa chỉ trực tiếp, dùng thông số Session Pooler cho `DB_HOST`, `DB_PORT` và `DB_USERNAME`. Transaction Pooler không phù hợp với prepared statement của backend.
- Cấu hình, phụ thuộc Composer và thư mục runtime nằm ngoài web root `src/backend/public/`. API và mail worker dùng chung thư mục runtime để lưu hàng đợi email và bộ đếm giới hạn truy cập.
- API ghi log ứng dụng vào `src/logs/backend-php.log`. Cấp quyền ghi cho tiến trình PHP. Nếu không ghi được, API gửi sự kiện qua log lỗi của PHP. Đối chiếu lỗi theo `meta.request_id`.

## Cơ sở dữ liệu và kiểm thử

Khởi tạo mới bằng [schema SQL](../../supabase/schema.sql). Dùng migration có phiên bản để nâng cấp. RLS bật trên bảy bảng nghiệp vụ và các vai trò client không có quyền đọc trực tiếp. [Triển khai PostgreSQL](../guides/supabase-deployment.md)

Từ gốc repo, chạy `php src/backend/tests/wallet-category-rules-test.php`. Để kiểm tra schema, dùng CSDL trống có tên kết thúc bằng `_test`, chạy `php src/supabase/tests/verify.php` rồi `php src/supabase/tests/verify-report.php` trên schema vừa tạo.
