# Kỳ ngân sách và danh mục mặc định

## Kỳ ngân sách

| Lựa chọn | Giá trị API | Khoảng ngày trên máy chủ |
| --- | --- | --- |
| Theo ngày | `daily` | Ngày hiện tại |
| Theo tuần | `weekly` | Thứ Hai đến Chủ nhật của tuần hiện tại |
| Theo tháng | `monthly` | Ngày đầu đến ngày cuối của tháng hiện tại |
| Tùy chọn | `custom` | Hai ngày người dùng chọn, gồm cả hai ngày biên |

Máy chủ tính kỳ hiện tại theo `Asia/Ho_Chi_Minh` và lưu hai ngày lịch. Mỗi ngân sách ứng với khoảng ngày đã lưu. Hệ thống chưa tự sinh ngân sách cho kỳ kế tiếp. Khi đổi kỳ, máy chủ tính lại khoảng ngày cho ba lựa chọn cố định. Biểu mẫu chỉ hiện bộ chọn ngày ở chế độ tùy chọn. Danh sách và chi tiết hiển thị nhãn kỳ. Kỳ tùy chọn hiển thị khoảng ở dạng `dd/MM/yyyy – dd/MM/yyyy`.

Số tiền đã chi là tổng độ lớn các khoản chi của tài khoản trong khoảng ngày, bao gồm cả hai biên. Ngân sách danh mục chỉ tính chi tiêu thuộc danh mục đó. Khoản thu và chuyển ví được loại khỏi phép tính. Tỷ lệ phần trăm được tính bằng số học chính xác và lấy phần nguyên.

`period_type` lưu kiểu kỳ trong `budgets`. Hai cột `start_date` và `end_date` kiểu `DATE` được tạo từ `budgets_start` và `budgets_end` để duy trì tương thích. Hai cột cũ bắt buộc và có ràng buộc thứ tự ngày. Migration ánh xạ `WEEK` sang `weekly`, `MONTH` sang `monthly` và `YEAR` sang `custom`, giữ nguyên mọi ngày đã lưu. [Hợp đồng API](../technical/TECHNICAL-002-HTTP-API-CONTRACT.md) · [Migration kỳ ngân sách](../../supabase/migrations/20261217090000_flexible_budget_periods.sql)

## Danh mục hệ thống

Hai bảng `income_categories` và `outcome_categories` lưu khóa chính `BIGINT`, tên `VARCHAR(150)`, biểu tượng `VARCHAR(150)`, chủ sở hữu `users_id` và trạng thái `is_active`. `users_id IS NULL` đánh dấu danh mục dùng chung. Loại thu hoặc chi xác định theo bảng. Schema hiện hành không có cột slug, màu hoặc thứ tự và không đặt ràng buộc duy nhất cho tên.

| Loại | Tên lưu | Slug đối chiếu | Biểu tượng lưu |
| --- | --- | --- | --- |
| Chi | Ăn uống | `food-drink` | `restaurant` |
| Chi | Đi lại | `transport` | `directions_bus` |
| Chi | Nhà ở & Hóa đơn | `housing-bills` | `receipt_long` |
| Chi | Mua sắm | `shopping` | `shopping_bag` |
| Chi | Học tập & Công việc | `education-work` | `school` |
| Chi | Sức khỏe | `health` | `medical_services` |
| Chi | Giải trí & Xã hội | `entertainment-social` | `movie` |
| Chi | Khác | `expense-other` | `more_horiz` |
| Thu | Lương | `salary` | `payments` |
| Thu | Thưởng & Hỗ trợ | `bonus-allowance` | `emoji_events` |
| Thu | Thu nhập phụ | `side-income` | `laptop` |
| Thu | Khác | `income-other` | `more_horiz` |

Slug chỉ dùng để đối chiếu yêu cầu. Seed giữ ID nhỏ nhất của danh mục hệ thống đã trùng đúng tên và tạo dòng còn thiếu. Các dòng hệ thống còn lại chuyển sang ngừng hoạt động để giữ khóa ngoại và tên trên dữ liệu lịch sử. Danh mục cá nhân và loại ví giữ nguyên. Bộ seed cũ không có giao dịch hoặc ngân sách mẫu cần đổi khóa ngoại.

Khởi tạo PostgreSQL mới bằng schema tổng hợp. Với CSDL đang sử dụng, áp dụng theo thứ tự hai migration còn thiếu trong lịch sử của môi trường. Tập lệnh `seed.sql` chỉ đồng bộ bộ danh mục hệ thống và có thể chạy lại. [Lược đồ khởi tạo](../../supabase/schema.sql) · [Seed danh mục](../../supabase/seed.sql) · [Migration danh mục](../../supabase/migrations/20261217091000_approved_finance_categories.sql)
