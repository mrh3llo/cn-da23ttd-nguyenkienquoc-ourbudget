# Cơ sở dữ liệu của dự án OurBudget

OurBudget dùng Supabase PostgreSQL. Lược đồ giữ bảy thực thể trong báo cáo và các thuộc tính kỹ thuật đã duyệt. [Lược đồ khởi tạo](../../supabase/schema.sql) · [Metadata của báo cáo](../../supabase/report-schema.json) · [Hướng dẫn triển khai](../guides/supabase-deployment.md)

- Với dự án mới và trống, chạy toàn bộ `src/supabase/schema.sql` một lần.
- Với CSDL hiện có, chỉ chạy các phiên bản còn thiếu trong `src/supabase/migrations/` theo lịch sử của môi trường.
- Các bài kiểm tra lược đồ nằm trong `src/supabase/tests/` và chạy trên CSDL dùng riêng cho kiểm thử.
- Giao dịch chuyển ví có số tiền dương và ví đích. Báo cáo thu/chi và ngân sách chỉ cộng giao dịch không có ví đích.

Lần thăm dò Data API ngày 23/11/2026 xác nhận bảy tên bảng trong schema `public`. Yêu cầu đọc bằng khóa client bị từ chối như dự kiến, và lần gọi thử bằng khóa đặc quyền cũng bị từ chối. Kết nối TCP trực tiếp khi đó hết thời gian chờ. Lần kiểm tra chỉ đối chiếu tên bảng.
