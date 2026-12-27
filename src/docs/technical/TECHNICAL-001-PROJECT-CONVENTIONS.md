# Quy ước dự án OurBudget

- Lưu tài liệu hướng dẫn, đặc tả kỹ thuật, sơ đồ, kiến trúc và báo cáo dự án lần lượt ở `guides/`, `technical/`, `diagrams/`, `architecture/` và `reports/`. Lưu báo cáo lỗi và kết quả kiểm thử theo từng bước trong `src/bugs/`.
- Đặt tên tệp kiểm thử theo chức năng. Giữ hậu tố `_test.dart` của Flutter và dùng tên kebab-case cho script PHP. Fixture HTTP dùng chung nằm trong `src/backend/tests/fixtures/`.
- Đặt log dự án trong `src/logs/`. Ứng dụng tạo thư mục lúc cần. Giữ log nội bộ theo cấu hình của từng SDK. Tránh ghi thông tin xác thực.
- Kiểm thử thay đổi PostgreSQL trong `src/supabase/migrations/`, sau đó hợp nhất vào [lược đồ khởi tạo](../../supabase/schema.sql). Cập nhật cơ sở dữ liệu hiện có theo lịch sử migration.
- Ứng dụng Flutter nhắm Android. Xem [hướng dẫn chạy ứng dụng](../architecture/ARCHITECTURE-002-FLUTTER-APPLICATION.md) và [lộ trình triển khai](TECHNICAL-005-IMPLEMENTATION-ROADMAP.md).
