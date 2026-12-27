# Các bảng thay thế cho báo cáo OurBudget

Vị trí chèn và đoạn dẫn xem [PROJECT_REPORT_ALIGNMENT.md](REPORTS-001-PROJECT-REPORT-ALIGNMENT.md). Đánh số lại sau khi dàn trang Word.

## Yêu cầu chức năng — mục 3.1.2

| Nhóm | Yêu cầu có trong bản triển khai | Mức hiện thực |
| --- | --- | --- |
| Tài khoản | Đăng ký bằng email và mật khẩu có xác nhận, xác minh email, đăng nhập email hoặc Google, khôi phục mật khẩu, cập nhật hồ sơ, liên kết Google và đăng xuất. Tài khoản có phương thức email có thể đổi mật khẩu qua màn hình riêng. | Đã hiện thực trong mã nguồn. Phụ thuộc cấu hình Auth và email ở môi trường triển khai. |
| Ví | Tạo ví thủ công, xem tên/loại/số dư, sửa tên/loại/số dư đầu kỳ, đặt mặc định, xóa hoặc ngừng dùng, chuyển số dư giữa hai ví. | Đã hiện thực. Ví ngân hàng là mục ghi chép thủ công. |
| Danh mục | Xem danh mục hệ thống và danh mục riêng, tạo, đổi tên, xóa hoặc ngừng dùng danh mục riêng. Bộ chọn phân biệt loại thu và chi. | Đã hiện thực. API có trường biểu tượng, giao diện quản lý hiện có ô tên và loại, chưa có bộ chọn biểu tượng cho danh mục tùy chỉnh. |
| Giao dịch | Ghi khoản thu, chi hoặc chuyển ví, xem lịch sử, lọc theo ngày, loại, danh mục hoặc ví, tìm theo tên danh mục hoặc ghi chú. | Đã hiện thực. Sửa và xóa giao dịch thuộc đặc tả ban đầu. |
| Ngân sách | Xem và xóa cấu hình, thêm ngân sách cho tháng hiện tại theo danh mục chi hoặc toàn bộ chi tiêu, đọc số đã chi và mức cảnh báo trên thẻ. | Hiện thực một phần so với đặc tả rộng. API tiếp nhận kỳ tuần/tháng/năm và khoảng ngày hợp lệ. Flutter tạo kỳ tháng hiện tại. Chưa có chức năng chỉnh sửa hoặc ghi đè ngân sách. |
| Báo cáo | So sánh thu/chi ở Trang chủ theo ngày, tháng hoặc năm, xem báo cáo tháng dưới bộ lọc nguồn tiền, tổng thu/chi, chi theo danh mục và số liệu theo tuần. | Đã hiện thực theo giao diện và API hiện hành. |
| Thông báo và hỗ trợ | Mở chuông để xem giao dịch mới ghi, hiển thị thời gian tương đối, mở biểu mẫu phản hồi bằng trình duyệt, xem giới thiệu ứng dụng. | Đã hiện thực các chức năng nêu trên. Mục Trợ giúp mới có giao diện. |
| Mở rộng | Ảnh hóa đơn, kết nối ngân hàng, thông báo đẩy, ghi giao dịch khi ngoại tuyến. | Ngoài phạm vi hoặc hướng phát triển. |

## Từ điển dữ liệu — Bảng 3.1 đến 3.7

Các bảng sau sử dụng tên cột chính xác của lược đồ. PK là khóa chính, FK là khóa ngoại, UNIQUE là ràng buộc duy nhất. Các kiểu `timestamp` trong bảng nghiệp vụ là `timestamp without time zone`. Giá trị thời gian của nghiệp vụ dùng giờ Việt Nam trong phiên SQL, còn API truyền thời điểm có độ lệch múi giờ.

### Bảng 3.1 — users

| Thuộc tính | Kiểu PostgreSQL | Mô tả |
| --- | --- | --- |
| `users_id` | `integer` | PK sinh bằng identity. |
| `users_name`, `users_email` | `varchar(50)`, `varchar(150)` | Tên và email hồ sơ, đều bắt buộc. Email có UNIQUE. |
| `users_supabase_uid` | `uuid` | UNIQUE, có thể rỗng với hồ sơ cũ. Liên kết logic với định danh Supabase Auth, được xử lý bằng trigger và API. |
| `users_phonenumber`, `users_avatar_url` | `varchar(10)`, `text` | Điện thoại và URL ảnh đại diện tùy chọn. |
| `users_is_active` | `smallint` | Giá trị 0 hoặc 1, mặc định 1. |
| `users_created_at`, `users_updated_at` | `timestamp` | Thời điểm tạo và sửa hồ sơ, có giá trị mặc định. |
| `users_verified_at`, `users_welcomed_at` | `timestamp` | Các mốc xác minh và đánh dấu chào mừng. |
| `users_password`, `user_google_sub` | `text`, `varchar(255)` | Chuỗi băm mật khẩu và định danh Google của cơ chế PHP tương thích. `user_google_sub` có UNIQUE. |
| `users_sessions_hash`, `users_verification_hash`, `users_reset_hash` | `bytea` | Dấu băm 32 byte khi có dữ liệu. Hash phiên có UNIQUE. |
| `users_sessions_expires_at`, `users_verification_experes_at`, `users_reset_expires_at` | `timestamp` | Thời hạn của dữ liệu xác thực tương thích. Tên `users_verification_experes_at` giữ theo SQL. |

### Bảng 3.2 — wallet_categories

| Thuộc tính | Kiểu PostgreSQL | Mô tả |
| --- | --- | --- |
| `walletcates_id` | `bigint` | PK sinh bằng identity. |
| `walletcates_name` | `varchar(150)` | Tên loại ví duy nhất và bắt buộc. |
| `walletcates_icon` | `varchar(150)` | Mã biểu tượng tùy chọn. |

### Bảng 3.3 — wallets

| Thuộc tính | Kiểu PostgreSQL | Mô tả |
| --- | --- | --- |
| `wallets_id`, `users_id` | `integer` | PK identity của ví và FK bắt buộc đến chủ ví. Cặp `(users_id, wallets_id)` có UNIQUE. |
| `walletcates_id`, `wallets_name` | `bigint`, `varchar(100)` | FK loại ví và tên bắt buộc. |
| `wallets_opening_balance`, `wallets_current_balance` | `bigint` | Số dư đầu kỳ và số dư hiện tại, theo VND, mặc định 0. |
| `wallets_priority`, `wallets_is_active` | `smallint` | Thứ tự không âm và trạng thái 0/1. |
| `wallets_active_priority` | `smallint` | Cột sinh từ thứ tự của ví đang dùng, rỗng khi ngừng dùng. UNIQUE ghép với `users_id` và có thể trì hoãn kiểm tra trong giao tác. |
| `wallets_created_at` | `timestamp` | Thời điểm tạo ví. |

### Bảng 3.4 — outcome_categories

| Thuộc tính | Kiểu PostgreSQL | Mô tả |
| --- | --- | --- |
| `outcome_id`, `outcome_name`, `outcome_icon` | `bigint`, `varchar(150)`, `varchar(150)` | PK identity, tên bắt buộc và mã biểu tượng tùy chọn của danh mục chi. |
| `users_id`, `is_active` | `integer`, `boolean` | FK tùy chọn đến chủ danh mục và cờ hoạt động mặc định `true`. Chủ rỗng biểu thị danh mục hệ thống. |

### Bảng 3.5 — income_categories

| Thuộc tính | Kiểu PostgreSQL | Mô tả |
| --- | --- | --- |
| `income_id`, `income_name`, `income_icon` | `bigint`, `varchar(150)`, `varchar(150)` | PK identity, tên bắt buộc và mã biểu tượng tùy chọn của danh mục thu. |
| `users_id`, `is_active` | `integer`, `boolean` | FK tùy chọn đến chủ danh mục và cờ hoạt động mặc định `true`. Chủ rỗng biểu thị danh mục hệ thống. |

### Bảng 3.6 — transactions

| Thuộc tính | Kiểu PostgreSQL | Mô tả |
| --- | --- | --- |
| `transactions_id`, `users_id` | `integer` | PK identity của giao dịch và FK bắt buộc đến tài khoản. |
| `wallets_id`, `destination_wallet_id` | `integer` | Ví nguồn bắt buộc và ví đích tùy chọn. Mỗi ID cùng với `users_id` tạo FK ghép đến ví cùng chủ. |
| `income_id`, `outcome_id` | `bigint` | FK danh mục thu hoặc chi. Với chuyển ví, cả hai rỗng. |
| `transactions_amount`, `transactions_note` | `bigint`, `text` | Số tiền VND bắt buộc và ghi chú tùy chọn. Thu và chuyển dương, chi âm. |
| `transactions_occured_at`, `transactions_created_time`, `transactions_updated_at` | `timestamp` | Thời điểm phát sinh, ghi nhận trong hệ thống và cập nhật. |
| `transactions_idempotency_key`, `transactions_request_hash` | `text` | Khóa chống ghi lặp và dấu vết nội dung. Cặp tài khoản–khóa có UNIQUE. |
| `transactions_create_response` | `jsonb` | Dữ liệu phản hồi dùng khi phát lại yêu cầu. |

### Bảng 3.7 — budgets

| Thuộc tính | Kiểu PostgreSQL | Mô tả |
| --- | --- | --- |
| `budgets_id`, `users_id` | `integer` | PK identity của ngân sách và FK bắt buộc đến tài khoản. |
| `outcome_id`, `income_id` | `bigint` | FK tùy chọn đến danh mục chi và thu. API ghi ngân sách theo `outcome_id` hoặc để rỗng cho tổng chi. |
| `budgets_amount_limit` | `numeric(19,0)` | Hạn mức VND nguyên dương. |
| `budgets_period` | `varchar(5)` | `WEEK`, `MONTH` hoặc `YEAR`. |
| `budgets_start`, `budgets_end` | `date` | Hai đầu kỳ, ngày kết thúc bằng hoặc sau ngày bắt đầu. |
| `budgets_created_at` | `timestamp` | Thời điểm tạo. |

Ràng buộc `ck_transactions_shape` chỉ cho phép đúng ba tổ hợp thu, chi hoặc chuyển ví. Lược đồ đặt chỉ mục theo tài khoản, ví, ngày phát sinh, danh mục và kỳ ngân sách ở những truy vấn liên quan. Bảy bảng `public` bật RLS và thu hồi quyền trực tiếp từ các vai trò `anon` và `authenticated`. API áp dụng kiểm tra chủ sở hữu khi thao tác bằng kết nối PostgreSQL của máy chủ. [Lược đồ khởi tạo](../../supabase/schema.sql) · [Lịch sử migration](../../supabase/migrations/)

## Đặc tả API — Bảng 3.10

Tiền tố đường dẫn là `/api/v1`. Ngoại trừ kiểm tra sức khỏe và các điểm cuối xác thực công khai tương thích, yêu cầu nghiệp vụ sử dụng Bearer token. Cách gọi danh sách phân trang dùng `page`, `page_size` và đọc `meta.has_more`. Phản hồi thành công có `data` và `meta`. Phản hồi lỗi có `error.code`, `error.message`, `error.fields` và `meta`.

| Điểm cuối | Phương thức | Dữ liệu và kết quả |
| --- | --- | --- |
| `/health` | GET | Kiểm tra kết nối và cấu trúc cơ sở dữ liệu dự kiến. |
| `/me` | GET, PATCH | Điểm cuối hồ sơ nghiệp vụ còn tồn tại. Đăng nhập và sửa hồ sơ trong Flutter đi qua Supabase SDK. |
| `/wallets` | GET, POST, PATCH, DELETE | Xem danh sách, tạo, sửa/đặt mặc định, xóa hoặc ngừng dùng. Thao tác sửa/xóa gửi `id`. GET hỗ trợ `sync=summary\|snapshot`. |
| `/wallet-categories` | GET | Trả loại ví dùng chung. Hỗ trợ `sync=summary\|snapshot`. |
| `/categories` | GET, POST, PATCH, DELETE | Quản lý danh mục theo `type=income\|expense`. GET hỗ trợ đồng bộ theo số lượng và phiên bản, hoặc đọc thêm danh mục đã ngừng dùng cho bộ lọc lịch sử. |
| `/transactions` | GET, POST | Lịch sử phân trang có tìm kiếm và bộ lọc. Ghi thu/chi bằng POST. Thông báo đọc trang đầu theo `sort=created_at`. |
| `/transfers` | POST | Ghi một giao dịch chuyển giữa hai ví đang hoạt động và cùng chủ. Phản hồi kèm số dư hai ví. |
| `/budgets` | GET, POST, DELETE | Đọc hạn mức và tổng chi, tạo hạn mức theo kỳ và xóa bằng ID. |
| `/reports` | GET | Bắt buộc `start_date` và `end_date`, tối đa 366 ngày tính cả hai đầu. `wallet_id` tùy chọn. Trả tổng thu/chi, chi theo danh mục và số liệu từng tuần. |
| `/auth/…` | POST | Các điểm cuối PHP tương thích gồm đăng ký, đăng nhập, Google/liên kết, xác minh/gửi lại email, khôi phục/đặt lại mật khẩu và đăng xuất. |

Các thao tác tạo trả `201`, thao tác đọc/sửa/xóa thành công trả `200`. Giao dịch tạo mới dùng `Idempotency-Key`. Gửi lại cùng nội dung sau khi ghi thành công trả cùng ID, còn khóa trùng với nội dung khác trả `409`. Ví thiếu số dư trả `422 insufficient_balance`. Các mã còn lại có thể gặp gồm `400`, `401`, `403`, `404`, `405`, `415`, `429`, `500` và `503`. [Định tuyến PHP](../../backend/public/index.php) · [Hợp đồng chi tiết](../technical/TECHNICAL-002-HTTP-API-CONTRACT.md)

## Kết quả kiểm thử — mục 3.7 và Chương 4

| Kiểm tra và kỳ vọng | Kết quả được ghi nhận | Bằng chứng |
| --- | --- | --- |
| Flutter kiểm tra tĩnh | Đạt, không có vấn đề được báo. | `src/logs/wallet-auth-flutter-analyze.log`. |
| Flutter chạy bộ kiểm thử tự động | Đạt, 45 ca. Có nhập sai xác nhận mật khẩu, nút hiện/ẩn, màn ví hẹp, cache ví/loại ví và luồng giao diện khác. | `src/logs/wallet-auth-flutter-test.log`, [test Flutter](../../mobile/test/). |
| API tích hợp với PostgreSQL cục bộ | Đạt 26 nhận định. Bao gồm từ chối thiếu số dư, hoàn tác khi ghi lỗi, phát lại không nhân đôi, chuyển hai ví, cô lập tài khoản, ngân sách, truy vấn báo cáo và hai yêu cầu đồng thời. | `src/logs/wallet-transaction-integration.log`, [kịch bản API](../../backend/tests/transactions-test.php). |
| Đổi mật khẩu chỉ chạy cập nhật sau xác minh | Đạt trong kiểm thử dùng máy chủ giả lập cục bộ và kiểm thử giao diện. | [AuthController test](../../mobile/test/auth_controller_test.dart) · [Kiểm thử hồ sơ](../../mobile/test/profile_enhancements_test.dart). |
| Thông báo tương đối đổi nhãn mà không gọi lại API mỗi 30 giây | Đạt trong kiểm thử widget dùng dữ liệu mô phỏng. | [Kiểm thử hồ sơ](../../mobile/test/profile_enhancements_test.dart). |
| Đóng gói Android debug | Đạt. Gradle tạo `src/mobile/build/app/outputs/flutter-apk/app-debug.apk`. | `src/logs/wallet-auth-android-build.log`. |
| Đăng nhập Google, thư xác minh, thư khôi phục và đổi mật khẩu với Supabase trực tuyến trên bản nghiệm thu | Chưa có bằng chứng đầu cuối cho chính bản build trên. | Điền biên bản khi chạy trên môi trường nghiệm thu. |
| Android thực, đối chiếu thiết kế và hiệu năng, API công khai, ký bản release và phân phối | Chưa xác minh ở bản nghiệm thu. | Điền cấu hình, kết quả và minh chứng thực tế khi có. |

Các tệp nhật ký nằm trong thư mục log cục bộ và có thể vắng mặt ở bản sao kho. Khi nộp phụ lục minh chứng, dùng log đã loại dữ liệu nhạy cảm, ghi rõ phiên bản, ngày, môi trường và phạm vi của từng lượt kiểm thử.

## Danh sách ảnh cần chụp cho Chương 4

| Nhóm ảnh | Trạng thái nên chụp | Vị trí |
| --- | --- | --- |
| Xác thực | Splash, đăng nhập và đăng ký với ô xác nhận. Chụp màn đổi mật khẩu với dữ liệu thử đã che. | 4.1, kết quả giao diện. |
| Trang chủ và giao dịch | Thẻ số dư, cột thu/chi, giao dịch gần đây, biểu mẫu thu/chi/chuyển ví và thông báo thiếu số dư. | 4.1. |
| Lịch sử và thông báo | Bộ lọc đang dùng, một hàng chuyển ví và chuông có mốc thời gian tương đối. | 4.1. |
| Quản lý ví và danh mục | Ví có ba dòng, nhãn mặc định và danh mục thu/chi thực tế. | 4.1. |
| Ngân sách và báo cáo | Chọn một danh mục chi hoặc Tất cả chi tiêu. Chụp thẻ cảnh báo/chạm mức và báo cáo tháng có số liệu theo tuần. | 4.1. |
| Cá nhân | Thông tin tài khoản, màn trợ giúp/phản hồi và giới thiệu. | 4.1. |
| Kiểm thử hoặc phát hành | Kết quả lệnh phân tích và kiểm thử, thông tin APK và màn cài thành công khi có thiết bị. | 4.2–4.3 hoặc phụ lục. |

Chụp từ bản chạy đúng phiên bản, dùng tài khoản và dữ liệu mẫu, loại thông tin đăng nhập hoặc định danh tài khoản thực khỏi ảnh. Ghi rõ ảnh thiết bị thật hay trình giả lập trong chú thích.
