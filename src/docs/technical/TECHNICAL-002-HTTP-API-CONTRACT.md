# Hợp đồng HTTP dùng chung — OurBudget
CSDL runtime: Supabase PostgreSQL; Flutter tiếp tục chỉ truy cập qua API PHP.

Phiên bản `/api/v1`; HTTPS ở production, UTF-8 JSON và `Cache-Control: no-store`. Backend sinh mã request 32 ký tự hex, trả trong `meta.request_id` và header `X-Request-ID`. Mã này dùng đối chiếu log, không nhận nguyên giá trị client cung cấp. Xem [fixture dùng chung PHP/Flutter](../../backend/tests/fixtures/http-fixtures.json).

## Kết quả và lỗi

Phản hồi thành công có `data` và `meta`. Tạo mới dùng 201, đọc/cập nhật/xóa có phản hồi dùng 200. Lỗi có `error.code`, `error.message`, `error.fields` (object, kể cả rỗng) và `meta`. Mỗi khóa trong fields chứa danh sách thông báo. Client điều hướng theo HTTP status và code; không so khớp nội dung tiếng Việt.

| HTTP | Code dùng chung | Client xử lý |
| --- | --- | --- |
| 400 | `bad_request` | JSON hoặc cấu trúc request sai |
| 401 | `unauthenticated` | Phiên thiếu/hết hạn/thu hồi; chuyển về cổng phiên |
| 404 | `not_found` | Không tồn tại hoặc không thuộc tài khoản; không tiết lộ dữ liệu người khác |
| 405 | `method_not_allowed` | Sai phương thức; trả header Allow |
| 409 | `conflict` | Xung đột nghiệp vụ/idempotency; đọc lại trước khi quyết định gửi lại |
| 422 | `validation_failed` | Giữ biểu mẫu và hiển thị lỗi theo trường |
| 429 | `rate_limited` | Tuân thủ Retry-After, không lặp tức thời |
| 500 | `internal_error` | Lỗi ngoài dự kiến; chỉ trả thông báo chung |
| 503 | `service_unavailable` | DB/schema chưa sẵn sàng; cho phép thử lại thao tác đọc |

API hiện có health, xác thực, hồ sơ, ví, danh mục và ghi/đọc giao dịch thu chi. Health trả trạng thái sẵn sàng của schema.

## Xác thực và dữ liệu

Bước 04 triển khai `Authorization: Bearer <OurBudget session token>`. Google ID token chỉ dùng ở endpoint trao đổi Google; không dùng làm session token cho API nghiệp vụ. Backend xác minh chữ ký, issuer, audience Web client ID và thời hạn; liên kết bằng `user_google_sub`, không tự gộp theo email. Token session ngẫu nhiên được hash SHA-256 trong `users.users_sessions_hash`. Mọi truy vấn dữ liệu cá nhân lấy users_id từ phiên, không tin users_id trong request.

ID và tiền trong JSON là chuỗi số nguyên thập phân. Tiền VND có dấu, không có dấu phân cách hay phần thập phân, không đi qua float. Thời điểm dùng ISO 8601 có `Z` hoặc offset. Backend chuyển về `Asia/Ho_Chi_Minh` trước khi lưu vào cột PostgreSQL `timestamp without time zone`. Kỳ lọc nhận ngày địa phương `YYYY-MM-DD` và dùng khoảng nửa mở từ đầu ngày bắt đầu tới trước ngày sau ngày kết thúc.

## Phân trang và gửi lại

Danh sách dùng `page` (mặc định 1, tối thiểu 1) và `page_size` (mặc định 20, từ 1 đến 100). Giá trị sai trả 422. Phản hồi gồm mảng `data` và `meta.page`, `meta.page_size`, `meta.has_more`, `meta.request_id`. Truy vấn thêm một hàng để xác định `has_more`. Lịch sử sắp `transactions_occured_at DESC, transactions_id DESC`. Danh sách ví sắp `wallets_is_active DESC, wallets_priority ASC, wallets_id ASC`. Khi dữ liệu thay đổi giữa hai lần đọc, phân trang theo offset có thể dịch chuyển. Flutter gộp theo ID và tải lại trang đầu sau khi ghi hoặc đổi bộ lọc.

### Ghi và đọc giao dịch thu chi

- `POST /api/v1/transactions` nhận `wallet_id`, `type` (`income` hoặc `expense`), `category_id` theo loại, `amount` dạng chuỗi nguyên có dấu theo loại, `occurred_at` và `note` tối đa 500 ký tự. Client cũ có thể gửi tên danh mục khớp chính xác qua `category` và suy loại theo dấu số tiền.
- Flutter gửi `Idempotency-Key` ASCII 1–128 ký tự. Backend lưu khóa, hash và phản hồi trong cùng giao tác với giao dịch và số dư. Khi thử lại, Flutter giữ nguyên khóa và nội dung. Cùng khóa với nội dung khác trả HTTP 409. Phản hồi trước và sau phát lại đều là HTTP 201, gồm `id`, `wallet_id`, `wallet_name`, `type`, `category_id`, `category`, `amount`, `occurred_at`, `note` và `wallet_current_balance`. Khi phát lại, số dư được đọc lại từ ví.
- `GET /api/v1/transactions` nhận `wallet_id`, `type`, `category_id`, `start_date`, `end_date`, `search`, `page` và `page_size`. Ghép `category_id` với `type=income` hoặc `type=expense`. Tìm kiếm khớp tên danh mục hoặc ghi chú. Mỗi hàng trả thêm định danh và tên ví đích nếu giao dịch là chuyển tiền. `created_at` là thời điểm ghi giao dịch vào CSDL, trả theo ISO 8601 với độ lệch `+07:00`. Màn hình thông báo gửi `sort=created_at` để lấy các giao dịch mới ghi trước. Thứ tự mặc định vẫn theo `occurred_at`.
- `GET /api/v1/categories?type=expense&include_inactive=1` cho phép bộ lọc lịch sử chọn cả danh mục đã ngừng dùng thuộc tài khoản. Bộ chọn khi tạo giao dịch sử dụng danh mục hoạt động.
- `GET /api/v1/categories?type=expense&sync=summary` trả `data.count` và `data.version` cho các danh mục chi đang hoạt động mà tài khoản được dùng. `sync=snapshot` trả thêm `data.items` gồm toàn bộ danh mục trong cùng ảnh chụp dữ liệu. `type=income` dùng cho danh mục thu. Máy chủ tính phiên bản từ ID, tên, biểu tượng và trạng thái danh mục hệ thống theo thứ tự ID. Cách gọi phân trang hiện tại vẫn được hỗ trợ.

## Chuyển tiền giữa hai ví

`POST /api/v1/transfers` yêu cầu phiên đăng nhập và header `Idempotency-Key`. JSON gồm `wallet_id`, `destination_wallet_id`, `amount` là chuỗi số nguyên VND dương, cùng `occurred_at` và `note` tùy chọn. Hai ví phải khác nhau, đang hoạt động và thuộc tài khoản hiện tại. API khóa ví theo ID tăng dần rồi ghi một giao dịch và cập nhật cả hai số dư trong cùng giao tác.

Khoản chi và khoản chuyển vượt số dư hiện tại của ví nguồn trả HTTP 422 với mã `insufficient_balance`. API kiểm tra số dư PostgreSQL trong cùng giao tác ghi.

Phản hồi `201` gồm ID giao dịch, `type=transfer`, ví nguồn, ví đích, số tiền và hai trường số dư `wallet_current_balance`, `destination_wallet_current_balance`. Gửi lại cùng khóa và nội dung trả cùng ID cùng số dư hiện tại. Dùng lại khóa với nội dung khác trả `409`. Lịch sử hiển thị hướng chuyển theo hai ví.

## Thứ tự và đồng bộ ví

`PATCH /api/v1/wallets` nhận `id` và `priority` là số nguyên từ 0 đến số ví đang hoạt động trừ 1. Vị trí 0 là ví mặc định, hiển thị là vị trí 1. API dời các ví còn lại trong cùng giao dịch. Ví ngừng hoạt động nằm cuối danh sách và không xuất hiện trong biểu mẫu giao dịch. `is_default: true` vẫn kích hoạt ví và đưa lên đầu.

`GET /api/v1/wallets` và `GET /api/v1/wallet-categories` hỗ trợ `sync=summary` để lấy `count` và `version`. `sync=snapshot` trả thêm `items`. Phiên bản phản ánh nội dung, kể cả tên loại ví và số dư. Đồng bộ ví giới hạn theo tài khoản hiện tại. Cả hai đường dẫn giữ định dạng cũ khi gọi theo cách hiện tại.

<a id="đọc-ngân-sách-chi-tiêu"></a>

## Ngân sách chi tiêu

`GET /api/v1/budgets` yêu cầu phiên đăng nhập và hỗ trợ `page`, `page_size`. Dùng `GET /api/v1/budgets?id=<id>` để đọc một ngân sách. Mỗi mục gồm `id`, `category_id` (null với ngân sách tổng), `name`, `period_type`, `start_date`, `end_date`, `amount_limit`, `spent`, `usage_percentage` và `is_current`. ID, tiền và tỷ lệ nguyên trả dạng chuỗi. Các ngày có dạng `YYYY-MM-DD`. Trường `period` được giữ cho client cũ.

`POST /api/v1/budgets` tạo ngân sách và trả HTTP 201. `PATCH /api/v1/budgets` cập nhật theo `id` trong nội dung JSON. Hạn mức là chuỗi số nguyên dương theo đơn vị đồng. Chọn `daily`, `weekly`, `monthly` hoặc `custom` qua `period_type`. Kỳ tùy chọn cần đủ hai ngày với ngày kết thúc bằng hoặc sau ngày bắt đầu. Ba kỳ cố định tính ngày theo giờ Việt Nam tại lúc tạo hoặc đổi kỳ. Khi sửa hạn mức, có thể bỏ `period_type` để giữ kỳ đã lưu. API trả HTTP 422 cho dữ liệu không hợp lệ và HTTP 404 nếu ngân sách nằm ngoài tài khoản hiện tại. [Đặc tả kỳ ngân sách](../features/FEATURES-001-BUDGET-PERIODS.md)

Số đã chi là tổng độ lớn khoản chi của tài khoản và phạm vi danh mục, tính từ đầu ngày bắt đầu đến trước đầu ngày sau ngày kết thúc theo giờ Việt Nam. Khoản thu và chuyển ví nội bộ nằm ngoài phép tính.

Trang chủ chọn ngân sách hiệu lực đầu tiên trong thứ tự API. Ngân sách tổng được ưu tiên, sau đó xét kỳ kết thúc sớm hơn, kỳ bắt đầu muộn hơn và ID nhỏ hơn.

## Báo cáo thu chi

`GET /api/v1/reports` yêu cầu phiên đăng nhập và hai tham số `start_date`, `end_date` dạng `YYYY-MM-DD`, tối đa 366 ngày bao gồm cả hai ngày biên. `wallet_id` là tùy chọn. API đọc giao dịch của tài khoản hiện tại và lọc theo ví nguồn khi có tham số. Ví không khớp cho kết quả trống.

Phản hồi gồm `income`, `expense`, `has_transactions`, `categories` và `weeks`. Danh mục gồm `id`, `name` và `expense`. Mỗi tuần gồm `week_start` (thứ Hai), `income` và `expense`. Tiền có dạng chuỗi VND. Mỗi tuần giao với kỳ đều xuất hiện, kể cả tuần không có giao dịch. Số liệu chỉ tính từ đầu ngày bắt đầu đến trước đầu ngày sau ngày kết thúc theo giờ Việt Nam. Tổng, danh mục và tuần dùng cùng tập giao dịch và đều loại chuyển ví nội bộ.

## Endpoint xác thực

| Phương thức/đường dẫn | JSON đầu vào | Kết quả |
| --- | --- | --- |
| POST auth/register | name, email, password | 201: token, expires_at, user |
| POST auth/login | email, password | 200: token, expires_at, user |
| POST auth/google | id_token | 200: token, , user |
| POST auth/google/link | Bearer; id_token, password | 200: user |
| GET me | Bearer | 200: user |
| PATCH me | Bearer; name, email; avatar_url tùy chọn; current_password hoặc id_token khi đổi email | 200: user |
| POST auth/logout | Bearer; object rỗng | 200: revoked |
| POST auth/verify-email | Bearer; code | 200: user |
| POST auth/resend-verification | Bearer; object rỗng | 200: accepted |
| POST auth/forgot-password | email | 200: accepted, kể cả email không tồn tại |
| POST auth/reset-password | email, code, new_password | 200: reset |

user gồm id dạng chuỗi, name, email, avatar_url, email_verified, has_password, google_linked. Không trả hash. PATCH là biểu mẫu đầy đủ: bỏ avatar_url sẽ xóa giá trị cũ. Name tối đa 50 ký tự Unicode, email 150, avatar_url 2048. Mật khẩu 8–72 byte. Avatar chỉ nhận HTTPS không userinfo, chưa upload. Request là JSON object tối đa 32 KiB, sai content type trả 415.

Một tài khoản có một token 64 ký tự hex, tối đa 30 ngày. Đăng nhập mới thay phiên cũ. Mã xác minh 30 phút, mã reset 15 phút, dùng một lần. Sai mật khẩu trả 401 invalid_credentials; chỉ 401 unauthenticated làm client xóa phiên hiện hành. Xung đột email/Google trả 409; mã sai/hết hạn trả 422. IP giới hạn 120 request/15 phút; mỗi hành động/định danh 10, riêng đăng ký/quên mật khẩu/gửi lại mã là 5. Bộ đếm lưu tệp riêng.

Sau commit, enqueue lỗi trả data.mail_warning=true; UI báo đã lưu nhưng chưa xếp thư, không tự đăng ký lại. SMTP chạy qua worker ngoài request. Health chỉ kiểm tra tối thiểu đúng bảy bảng và cột phiên; test schema kiểm tra ràng buộc chi tiết.
