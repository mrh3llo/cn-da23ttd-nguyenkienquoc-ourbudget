# Lỗi tạo ngân sách trên bản release

## Nguyên nhân

Biểu mẫu báo “Không thể xử lý yêu cầu.” API PHP trả thông báo chung này khi gặp ngoại lệ máy chủ. Bảng `public.budgets` trên Supabase thiếu ba cột `period_type`, `start_date` và `end_date` mà mã PHP dùng để ghi và đọc ngân sách. Truy vấn kiểm tra ba cột trả mã PostgreSQL `42703` (cột không tồn tại). Lịch sử triển khai thiếu migration kỳ ngân sách.

## Khắc phục

Đã áp dụng [migration kỳ ngân sách](../supabase/migrations/20261217090000_flexible_budget_periods.sql) trong một giao dịch cùng bản ghi phiên bản `20261217090000` trong lịch sử Supabase. Hai cột ngày được sinh từ `budgets_start` và `budgets_end`. Bảng có 0 bản ghi trước khi nâng cấp. Phạm vi sửa giới hạn ở kỳ ngân sách.

## Xác minh

- Truy vấn danh sách ngân sách qua `FinanceDirectory` thành công.
- Tạo thử ngân sách tháng qua PHP trên Supabase trả đúng loại kỳ, số đã chi và tỷ lệ sử dụng. Đã hoàn tác giao dịch thử và xác nhận bảng có 0 bản ghi.
- Render trả HTTP 401 khi gọi `PATCH /api/v1/budgets` thiếu phiên, đúng quy tắc xác thực.
- Chưa kiểm thử luồng tạo qua ứng dụng trên điện thoại hoặc HTTP với phiên đăng nhập thật.

## Bản Android release

Đã build thành công `1.1.2+5` tại `src/mobile/build/app/outputs/flutter-apk/app-release.apk`. Công cụ `aapt2` xác nhận mã dựng 5 và gói `com.ourbudget.ourbudget`. Công cụ `apksigner` xác minh chữ ký hợp lệ và chứng thư trùng với bản dựng 4.

SHA-256 của APK `E614657F8CEBA17F873CDCC4C0E475C45DC5B1A49C8CAD1AA935AEE29EA92D41`.
