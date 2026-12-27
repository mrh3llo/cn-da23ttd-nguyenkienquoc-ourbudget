# Hướng dẫn cài đặt Backend API OurBudget

Tài liệu mô tả cách cài đặt, cấu hình và kiểm thử Backend API PHP của OurBudget, dựa trên mã nguồn hiện có trong `src/backend/`. Ứng dụng Flutter **không** kết nối trực tiếp tới PostgreSQL; mọi thao tác dữ liệu đi qua API này.

> Tài liệu không chứa mật khẩu, khóa bí mật hay chuỗi kết nối thật. Mọi giá trị nhạy cảm chỉ được điền trong `.env` và `config/local.php` trên máy chủ.

## 1. Kiến trúc Backend

```
Flutter app  ──HTTP/JSON──▶  PHP API (public/index.php)  ──PDO pgsql──▶  Supabase PostgreSQL
                                   │
                                   ├─ src/AuthService.php      xác thực, phiên, email
                                   ├─ src/FinanceDirectory.php ví, danh mục, giao dịch
                                   ├─ src/MailQueue.php        hàng đợi email trong DB/storage
                                   └─ storage/runtime          idempotency, rate limit, hàng đợi
```

- Điểm vào duy nhất: `src/backend/public/index.php`. Router `src/backend/router.php` chuyển mọi request về đó, nên không file cấu hình/mã nguồn nào bị phục vụ trực tiếp.
- Toàn bộ endpoint nằm dưới tiền tố `/api/v1`.
- Xác thực bằng bearer token nội bộ (64 ký tự hex, hạn 30 ngày). Mỗi lần đăng nhập mới sẽ thay thế phiên cũ.
- PostgreSQL là nơi lưu dữ liệu; RLS được bật và không cấp quyền cho client, backend dùng tài khoản PostgreSQL phía máy chủ.
- Outbox email và bộ đếm rate limit nằm trong `storage/runtime`, không nằm trong mã nguồn công khai.

## 2. Yêu cầu và công cụ

| Thành phần | Yêu cầu |
|---|---|
| PHP | 8.2 trở lên (`"php": "^8.2"` trong `composer.json`) |
| Extension PHP | `pdo`, `pdo_pgsql`, `openssl` (bắt buộc); `mbstring` nếu môi trường Composer yêu cầu |
| Composer | 2.x |
| Cơ sở dữ liệu | PostgreSQL của một project Supabase (hoặc PostgreSQL tương đương) |
| Web server | `php -S` cho phát triển; Apache/Nginx cho triển khai |
| Công cụ phụ | `curl` (hoặc `curl.exe` trên Windows), `psql`/SQL Editor của Supabase |

Kiểm tra nhanh:

```powershell
php -v
php -m | Select-String pdo_pgsql
composer --version
```

Nếu `php -m` không có `pdo_pgsql`, bật extension trong `php.ini` hoặc nạp tạm khi chạy:

```powershell
php -d extension=pdo_pgsql -S 0.0.0.0:8080 -t src/backend/public src/backend/router.php
```

## 3. Cài đặt Backend

Từ thư mục gốc repository:

```powershell
cd src\backend
composer install
Copy-Item .env.example .env
```

Trên Linux/macOS:

```bash
cd src/backend
composer install
cp .env.example .env
```

Sau đó:

1. Điền `DB_PASSWORD` (và các giá trị `DB_*` nếu khác) trong `src/backend/.env`.
2. Với dự án Supabase mới và trống, chạy [lược đồ hợp nhất](../../supabase/schema.sql) một lần. Với dự án đang dùng, chỉ áp dụng phiên bản còn thiếu theo [hướng dẫn nâng cấp](GUIDES-002-SUPABASE-DEPLOYMENT.md).
3. Có thể kiểm tra schema bằng các script dưới đây. Trỏ PHP tới CSDL thử trống có tên kết thúc bằng `_test` và chạy hai lệnh theo thứ tự từ `src/backend/`.

```powershell
php ..\supabase\tests\verify.php
php ..\supabase\tests\verify-report.php
```

Không chạy các script kiểm thử trên database thật hoặc database dùng chung.

Thư mục `src/backend/storage/` phải ghi được bởi tiến trình PHP (idempotency, rate limit, mail queue). Backend tự tạo thư mục con với quyền `0700` khi cần.

Log ứng dụng nằm ở `src/logs/backend-php.log`. Tiến trình PHP cần quyền ghi `src/logs/`. Khi thư mục không ghi được, sự kiện được gửi qua log lỗi mặc định của PHP.

## 4. Cấu hình `.env` cho Supabase/PostgreSQL

File mẫu `src/backend/.env.example` (đã được commit, không chứa bí mật):

```dotenv
DB_HOST=db.<project-ref>.supabase.co
DB_PORT=5432
DB_DATABASE=postgres
DB_USERNAME=postgres
DB_PASSWORD=<MAT_KHAU_DATABASE>
DB_SSLMODE=require
SUPABASE_URL=https://<project-ref>.supabase.co
SUPABASE_PUBLISHABLE_KEY=<PUBLISHABLE_KEY>
SUPABASE_SECRET_KEY=<SECRET_KEY>
```

Quy tắc đọc file (theo `src/Environment.php`):

- Mỗi dòng dạng `KEY=value`, không có comment cuối dòng; giá trị có thể đặt trong nháy đơn hoặc nháy kép.
- Giá trị được đọc nguyên văn, không nội suy biến hay chạy shell.
- `DB_SSLMODE` chỉ nhận `require`, `verify-ca`, `verify-full`.
- `DB_PASSWORD` phải được thay khỏi giá trị mẫu `<INSERT_DATABASE_PASSWORD>`, nếu không API trả `503 service_unavailable`.
- Biến môi trường hệ thống được ưu tiên hơn file: `DB_*` cho database, `SUPABASE_URL`/`SUPABASE_PUBLISHABLE_KEY` cho xác thực Supabase.
- Các khóa khác trong `src/backend/config/example.php` (mail, Google client id, `runtime_directory`) có thể ghi đè bằng biến `OURBUDGET_<TÊN_KHÓA>` hoặc bằng `src/backend/config/local.php`.
- `SUPABASE_SECRET_KEY` là khóa phía máy chủ, **không** dùng trong ứng dụng Flutter.

### Chọn cự ly kết nối tới Supabase

Host trực tiếp `db.<project-ref>.supabase.co` chỉ có bản ghi IPv6 ở nhiều mạng, nên máy chủ không có IPv6 sẽ báo lỗi kết nối. Khi đó dùng **Session pooler** của Supabase:

```dotenv
DB_HOST=aws-1-ap-southeast-1.pooler.supabase.com
DB_PORT=5432
DB_USERNAME=postgres.<project-ref>
DB_PASSWORD=<MAT_KHAU_DATABASE>
```

Ưu tiên Session Pooler (cổng `5432`) cho cấu hình bên trên. Nếu triển khai qua Transaction Pooler, lấy đúng thông số Supabase cấp và kiểm tra các endpoint có truy cập dữ liệu với môi trường thử. PDO hiện bật mô phỏng câu lệnh chuẩn bị.

### Cấu hình email (tuỳ chọn)

Mặc định backend ghi email vào hộp thư file trong `storage/mail`. Để gửi thật, tạo `src/backend/config/local.php` (đã bị Git bỏ qua) từ `config/example.php` và đặt `mail_transport => 'smtp'` cùng thông tin SMTP. Không đưa mật khẩu SMTP vào tài liệu, commit hay mã Flutter.

## 5. Khởi động và dừng Backend API

### Phát triển (PHP built-in server)

Chạy từ thư mục gốc repository:

```powershell
php -d extension=pdo_pgsql -S 0.0.0.0:8080 -t src/backend/public src/backend/router.php
```

- `-t src/backend/public` đặt web root đúng thư mục công khai.
- `router.php` bảo đảm mọi đường dẫn đều đi qua front controller.
- `0.0.0.0` cho phép thiết bị thật trong cùng mạng LAN gọi API; nếu chỉ test trên máy, dùng `127.0.0.1:8080`.

Kiểm tra sống:

```powershell
Invoke-RestMethod http://127.0.0.1:8080/api/v1/health
```

Kết quả mong đợi:

```json
{"data":{"status":"ok","database":"ok","schema":"report-standardized-sign-amount"},"meta":{"request_id":"..."}}
```

### Dừng server

- Cửa sổ đang chạy: `Ctrl + C`.
- Nếu chạy nền trên Windows:

```powershell
Get-CimInstance Win32_Process -Filter "Name = 'php.exe'" |
  Where-Object { $_.CommandLine -like '*-S 0.0.0.0:8080*' } |
  ForEach-Object { Stop-Process -Id $_.ProcessId }
```

- Linux/macOS: `pkill -f "php.*-S 0.0.0.0:8080"`.

### Triển khai

- Apache: document root trỏ vào `src/backend/public`, bật `mod_rewrite`; `.htaccess` ở `src/backend/` chặn truy cập mã nguồn/cấu hình khi thư mục cha bị đặt dưới web root.
- Nginx: `root .../src/backend/public;` và chuyển mọi request không phải file tĩnh về `index.php`.
- Không phục vụ `src/backend/config/`, `src/backend/storage/`, `vendor/` hay `.env` qua HTTP.
- Chạy `mail-worker` định kỳ mỗi phút nếu dùng hàng đợi email:

```powershell
php src\backend\bin\mail-worker.php --once
```

## 6. Kiểm thử các endpoint hiện có

Định dạng phản hồi:

```json
{"data": ..., "meta": {"request_id": "..."}}
{"error": {"code": "...", "message": "...", "fields": {}}, "meta": {"request_id": "..."}}
```

Quy ước chung:

- Request có body phải gửi `Content-Type: application/json`, body tối đa 32 KB.
- Endpoint cần đăng nhập dùng header `Authorization: Bearer <token>`.
- Giới hạn tần suất: 120 request/phút/IP; thao tác ghi 10 request/phút; đăng ký/quên mật khẩu/gửi lại xác minh 5 request/phút. Vượt giới hạn trả `429` kèm `Retry-After`.

| Method | Đường dẫn | Xác thực | Mục đích |
|---|---|---|---|
| GET | `/api/v1/health` | Không | Trạng thái API, database và schema |
| POST | `/api/v1/auth/register` | Không | Đăng ký `{name,email,password}` |
| POST | `/api/v1/auth/login` | Không | Đăng nhập `{email,password}` → `{token,expires_at,user}` |
| POST | `/api/v1/auth/google` | Không | Đăng nhập Google `{id_token}` |
| POST | `/api/v1/auth/forgot-password` | Không | Gửi mã đặt lại `{email}` |
| POST | `/api/v1/auth/reset-password` | Không | Đặt lại `{email,code,password}` |
| POST | `/api/v1/auth/verify-email` | Có | Xác minh email `{code}` |
| POST | `/api/v1/auth/resend-verification` | Có | Gửi lại mã xác minh |
| POST | `/api/v1/auth/logout` | Có | Thu hồi phiên hiện tại |
| POST | `/api/v1/auth/google/link` | Có | Liên kết Google `{id_token,password}` |
| GET | `/api/v1/me` | Có | Hồ sơ người dùng |
| PATCH | `/api/v1/me` | Có | Cập nhật `{name,email,phone,avatar_url}` (đổi email cần `current_password`) |
| GET | `/api/v1/wallets` | Có | Danh sách ví (phân trang) |
| POST | `/api/v1/wallets` | Có | Tạo ví `{name,category_id,opening_balance}` |
| GET | `/api/v1/categories?type=income\|expense` | Có | Danh mục thu/chi |
| POST | `/api/v1/categories` | Có | Tạo danh mục `{type,name}` |
| GET | `/api/v1/wallet-categories` | Có | Loại ví dùng chung |
| GET | `/api/v1/transactions` | Có | Lịch sử giao dịch (phân trang, lọc) |
| POST | `/api/v1/transactions` | Có | Tạo giao dịch thu/chi |

Tham số lọc của `GET /api/v1/transactions`:

| Tham số | Giá trị |
|---|---|
| `page` | Số trang, bắt đầu từ 1 |
| `page_size` | 1–100 (mặc định 20) |
| `wallet_id` | Lọc theo ví nguồn hoặc ví đích |
| `type` | `income`, `expense`, `transfer` |
| `start_date`, `end_date` | `YYYY-MM-DD` theo giờ Việt Nam |
| `search` | Tìm trong ghi chú và tên danh mục |

Quy tắc số tiền: `amount` là **chuỗi số nguyên VND**, dương là thu, âm là chi; giao dịch có `destination_wallet_id` là chuyển ví nội bộ và không được tính vào thu/chi. Hiện tại `POST /api/v1/transactions` chỉ tạo giao dịch thu/chi; giao dịch chuyển ví có thể đọc qua `type=transfer` nhưng chưa tạo được qua endpoint này.

### Ví dụ kiểm thử bằng curl

```powershell
# 1) Trạng thái
curl.exe -s http://127.0.0.1:8080/api/v1/health

# 2) Đăng ký
curl.exe -s -X POST http://127.0.0.1:8080/api/v1/auth/register `
  -H "Content-Type: application/json" `
  -d '{"name":"Nguyen Van A","email":"a@example.com","password":"MatKhau123"}'

# 3) Đăng nhập và lấy token
curl.exe -s -X POST http://127.0.0.1:8080/api/v1/auth/login `
  -H "Content-Type: application/json" `
  -d '{"email":"a@example.com","password":"MatKhau123"}'

# 4) Dùng token (thay <TOKEN>)
curl.exe -s http://127.0.0.1:8080/api/v1/me -H "Authorization: Bearer <TOKEN>"
curl.exe -s "http://127.0.0.1:8080/api/v1/wallets?page=1&page_size=100" -H "Authorization: Bearer <TOKEN>"
curl.exe -s "http://127.0.0.1:8080/api/v1/categories?type=expense" -H "Authorization: Bearer <TOKEN>"
curl.exe -s "http://127.0.0.1:8080/api/v1/transactions?page=1&page_size=100&type=expense" -H "Authorization: Bearer <TOKEN>"

# 5) Tạo giao dịch chi 45.000 đ
curl.exe -s -X POST http://127.0.0.1:8080/api/v1/transactions `
  -H "Content-Type: application/json" `
  -H "Authorization: Bearer <TOKEN>" `
  -H "Idempotency-Key: demo-001" `
  -d '{"wallet_id":"1","category":"Ăn uống","amount":"-45000","occurred_at":"2026-11-25T12:30:00+07:00","note":"Cơm trưa"}'
```

Lặp lại cùng `Idempotency-Key` với cùng nội dung sẽ trả lại giao dịch đã tạo thay vì tạo trùng; dùng cùng khóa với nội dung khác trả `409 conflict`.

Kiểm thử trạng thái lỗi:

```powershell
# 401 khi thiếu token
curl.exe -s -i http://127.0.0.1:8080/api/v1/transactions

# 404 với đường dẫn không tồn tại
curl.exe -s -i http://127.0.0.1:8080/api/v1/unknown
```

## 7. Kết nối Flutter tới Backend API

Base URL được truyền lúc build/run qua `--dart-define=API_BASE_URL=...` (`lib/core/config/api_config.dart`):

- Chỉ nhận địa chỉ gốc `http(s)://host:port`, không có path, query hay thông tin đăng nhập.
- Ứng dụng tự ghép `/api/v1/...` vào sau.

```powershell
# Máy ảo Android (10.0.2.2 là host của máy tính)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080

# Thiết bị thật trong cùng Wi-Fi: dùng IP LAN của máy tính
flutter run --dart-define=API_BASE_URL=http://192.168.10.26:8080
```

Lưu ý khi dùng thiết bị thật:

1. Điện thoại và máy tính phải cùng mạng.
2. Mở cổng inbound TCP 8080 trên Windows (PowerShell với quyền Administrator):

```powershell
New-NetFirewallRule -DisplayName "OurBudget PHP API 8080" -Direction Inbound `
  -Protocol TCP -LocalPort 8080 -Action Allow -Profile Private -RemoteAddress LocalSubnet
```

3. Gọi thử `http://<IP-LAN>:8080/api/v1/health` từ trình duyệt điện thoại trước khi mở app.
4. APK debug cho phép HTTP thường qua `android/app/src/debug/res/xml/network_security_config.xml`; bản release cần HTTPS.
5. IP LAN có thể đổi sau khi khởi động lại máy hoặc đổi Wi-Fi, khi đó phải build lại với `API_BASE_URL` mới.

Build APK debug:

```powershell
flutter build apk --debug --target-platform android-arm64 `
  --dart-define=API_BASE_URL=http://192.168.10.26:8080
```

## 8. Lỗi thường gặp và cách xử lý

| Hiện tượng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| `503 service_unavailable` ngay cả với `/health` | Sai host/port, sai mật khẩu, chưa bật SSL, chưa chạy migration | Kiểm tra `DB_*`, log PHP; so schema với danh sách bảng `users, wallet_categories, wallets, income_categories, outcome_categories, transactions, budgets` |
| Log `Configure DB_PASSWORD in the backend .env file` | `.env` còn giá trị mẫu | Điền `DB_PASSWORD` thật |
| Log `Migration required` | Thiếu migration hoặc còn cột `transactions_type` | Áp đủ 4 file migration theo thứ tự |
| `could not find driver` | Thiếu `pdo_pgsql` | Bật extension trong `php.ini` hoặc thêm `-d extension=pdo_pgsql` |
| Kết nối treo/timeout tới `db.<ref>.supabase.co` | Mạng không có IPv6 | Chuyển sang Session pooler (mục 4) |
| `401 unauthenticated` | Thiếu/sai token, phiên hết hạn, hoặc bị thay bởi lần đăng nhập mới | Đăng nhập lại để lấy token mới |
| `403 email_unverified` | Token Supabase của tài khoản chưa xác minh email | Xác minh email rồi đăng nhập lại |
| `415 unsupported_media_type` | Thiếu `Content-Type: application/json` | Thêm header cho mọi request có body |
| `413 payload_too_large` | Body > 32 KB | Giảm kích thước, đặc biệt là `note`/`avatar_url` |
| `429` + `Retry-After` | Vượt giới hạn tần suất | Chờ theo header rồi thử lại |
| `422 validation_failed` | Thiếu `category`, `wallet_id`, sai định dạng `amount`/`occurred_at` | Gửi `amount` dạng chuỗi số nguyên, thời gian ISO 8601 kèm múi giờ |
| App báo không tải được dữ liệu nhưng `/health` vẫn OK | Điện thoại không tới được cổng 8080 | Kiểm tra firewall, cùng mạng, IP trong `API_BASE_URL` |
| Danh sách rỗng | Chưa có ví/danh mục cho tài khoản | Tạo ví và danh mục qua API hoặc ứng dụng |

Xem log: server built-in in log ra cửa sổ terminal; mỗi phản hồi lỗi có `meta.request_id`, dùng mã này để đối chiếu dòng log tương ứng. Log chỉ ghi loại lỗi, không ghi mật khẩu.

## 9. Yêu cầu bảo mật

- **Không commit** `src/backend/.env`, `src/backend/config/local.php`, `vendor/`, `storage/*`; các mục này đã có trong `.gitignore`.
- Chỉ backend giữ thông tin database. Không nhúng chuỗi kết nối, mật khẩu PostgreSQL hay `SUPABASE_SECRET_KEY` vào Flutter, APK hay tài liệu.
- Production bắt buộc HTTPS; không mở cổng 8080 ra Internet. Nếu cần truy cập LAN, giới hạn firewall ở `LocalSubnet` và profile `Private`.
- Đặt web root đúng `src/backend/public`; không để lộ `config/`, `src/`, `storage/`, `.env`.
- Dùng mật khẩu database mạnh, xoay vòng định kỳ; mật khẩu SMTP nên là mật khẩu ứng dụng riêng và cũng cần xoay vòng.
- Giữ `DB_SSLMODE=require` (hoặc `verify-ca`/`verify-full` khi có CA) để mã hoá đường truyền.
- Backend đã bật rate limit, giới hạn kích thước body, kiểm tra `Content-Type`, thu hồi phiên cũ khi đăng nhập mới, và trả lỗi chung `500` không kèm chi tiết nội bộ.
- Không dùng tài khoản database thật cho kiểm thử; dùng database tạm kết thúc bằng `_test`.
- Kiểm tra lại quyền thư mục `storage/runtime`: chỉ tiến trình PHP được đọc/ghi.

## 10. Checklist xác minh nhanh

1. `php -v` ≥ 8.2 và `php -m` có `pdo_pgsql`.
2. `composer install` chạy thành công trong `src/backend`.
3. `.env` đã điền `DB_PASSWORD`, `DB_SSLMODE=require`.
4. Đủ 4 migration đã áp.
5. `GET /api/v1/health` trả `status: ok`, `database: ok`.
6. Đăng ký → xác minh email → đăng nhập lấy token thành công.
7. `GET /api/v1/wallets` và `GET /api/v1/transactions` trả `200` với token hợp lệ.
8. `POST /api/v1/transactions` tạo được giao dịch và số dư ví thay đổi.
9. Thiết bị thật mở được `http://<IP-LAN>:8080/api/v1/health`.
10. Flutter chạy với `--dart-define=API_BASE_URL=http://<IP-LAN>:8080` và tải được dữ liệu.

## Quyền ghi log và truy vết

Cấp quyền ghi `src/logs/backend-php.log` cho tiến trình PHP. Khi không ghi được, API chuyển sang log lỗi của PHP. Đối chiếu lỗi qua `meta.request_id`. API và mail worker dùng chung thư mục runtime.
