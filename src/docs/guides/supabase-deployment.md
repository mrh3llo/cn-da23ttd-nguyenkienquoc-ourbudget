# Triển khai Supabase PostgreSQL

Từ SQL Editor của **dự án Supabase mới và trống**, chạy [schema.sql](../../supabase/schema.sql) một lần. Supabase cung cấp sẵn bảng `auth.users` và vai trò `anon`, `authenticated`. Schema tạo bảy bảng nghiệp vụ, chỉ mục, ràng buộc, trigger liên kết hồ sơ với Auth và danh mục dùng chung. Sau khi chạy, kiểm tra bảng, khóa ngoại, RLS và dữ liệu danh mục.

## Nâng cấp cơ sở dữ liệu hiện có

Các bản cập nhật tăng dần có dấu thời gian nằm trong `src/supabase/migrations/`. Đối chiếu lịch sử phiên bản và cấu trúc đang triển khai, thử trên CSDL riêng rồi chỉ áp dụng các phiên bản còn thiếu. Sau khi xác minh, hợp nhất thay đổi vào schema khởi tạo và giữ lịch sử migration. Áp dụng lại toàn bộ schema khởi tạo trên môi trường đang dùng có thể gây xung đột.

Nếu dự án được quản lý bằng Supabase CLI, xem trước các phiên bản chờ bằng `supabase --workdir src db push --dry-run` từ gốc repo. Nếu đã khởi tạo bằng SQL Editor, đối chiếu schema và lịch sử migration trước khi chuyển sang quản lý bằng CLI.

Lần kiểm tra ngày 23/11/2026 xác nhận có bảy bảng qua Data API. Kết nối PostgreSQL trực tiếp khi đó hết thời gian chờ, nên kết quả chỉ xác nhận tên bảng.

## Cấu hình và chuyển dữ liệu

Cấu hình CSDL trong `src/backend/.env` trên máy chủ và giữ `DB_SSLMODE=require`. Nếu máy chủ chỉ có IPv4, dùng Session Pooler hoặc kết nối trực tiếp khi đã cấu hình IPv4. Flutter nhận URL API PHP và thông tin công khai dành cho Supabase Auth. Thông tin đăng nhập PostgreSQL và khóa đặc quyền chỉ lưu phía máy chủ. [Thiết lập Backend API](BACKEND_API_SETUP.md)

Khi chuyển dữ liệu từ MySQL, xuất dữ liệu nguồn và nhập theo thứ tự khóa ngoại. Giữ ID, chuyển các hash nhị phân 32 byte sang `bytea`, rồi đưa sequence lên cao hơn ID lớn nhất đã nhập. Đối chiếu số hàng và tổng số dư trên môi trường thử trước khi chuyển endpoint. Giữ dữ liệu nguồn đến khi nghiệm thu.
