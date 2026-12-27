# REPORT-005 — Kiểm tra kết nối production và APK release

**Ngày:** 02/12/2026

**Phạm vi:** Xác minh Render, Supabase Auth/PostgreSQL, luồng API thật bằng tài khoản thử, build và kiểm tra APK release `0.1.2+3`. Không sửa/xóa dữ liệu người dùng thật.

## 1. Kết luận

- **Render:** Web service `ourbudget` đang chạy; `/api/v1/health` trả 200. Request đầu sau khi ngủ đo được khoảng 25,8 giây.
- **Supabase:** Auth GoTrue hoạt động, đăng ký/đăng nhập email–mật khẩu thành công; PostgreSQL phản hồi qua backend.
- **Nguyên nhân lỗi production:** Render thiếu `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY`, khiến mọi request đã xác thực trả 503. Đã bổ sung biến môi trường và deploy lại; token giả hiện trả 401 thay vì 503.
- **Ứng dụng:** Đã tăng timeout và thêm một lần thử lại cho GET để chịu được cold start. APK release `0.1.2+3` build và ký thành công; cấu hình production được nhúng đúng.
- **Chưa xác minh trên thiết bị:** Máy không có điện thoại ADB và không có AVD, nên chưa cài/chạy APK để kiểm tra đăng nhập và tải dữ liệu bằng giao diện.

## 2. Môi trường và cấu hình

| Hạng mục | Giá trị |
| --- | --- |
| Thời điểm | 02/12/2026, khoảng 07:27–07:50 UTC |
| Backend | `https://ourbudget.onrender.com` (Render Docker, Singapore, gói Free) |
| Supabase | `https://ohztwpsabwfhovrcvxnq.supabase.co` (Auth GoTrue v2.199.0) |
| Ứng dụng | Flutter 3.50.1 / Dart 3.14.0, `version: 0.1.2+3` |
| APK release | `src/mobile/build/app/outputs/flutter-apk/app-release.apk` |
| Tài khoản thử | Hai tài khoản `qa.ourbudget.*@example.com`, tạo và xóa trong phiên kiểm tra |

## 3. Kiểm tra hạ tầng

| Đích | Kết quả | Ghi chú |
| --- | --- | --- |
| `GET /` (Render) | 404 sau ~25,8 giây | Cold start; 404 là bình thường vì không có route gốc |
| `GET /api/v1/health` | 200 sau ~135 ms | `{"data":{"status":"ok","database":"not_checked","schema":"not_checked"}}` |
| `GET /auth/v1/health` | 200 sau 1.021 ms | GoTrue v2.199.0 |
| `GET /auth/v1/settings` | 200 sau 210 ms | `mailer_autoconfirm=true`, email và Google bật |
| `GET /rest/v1/` | 401 sau 112 ms | Đúng: REST cần JWT, publishable key một mình không đủ |
| `POST /auth/v1/token` sai mật khẩu | 400 `invalid_credentials` | Đúng |
| TLS Render | Kết nối HTTPS thành công | `connect=0,087 s`, `tls=0,724 s`, tổng `0,915 s` |
| TLS Supabase | Kết nối HTTPS thành công | `connect=0,051 s`, `tls=0,735 s`, tổng `0,858 s` |

`/api/v1/health` chỉ kiểm tra web service, không kiểm tra PostgreSQL hay migration. Vì vậy health 200 không đủ để kết luận app tải được dữ liệu.

## 4. Trước và sau khi sửa cấu hình Render

| Ca | Trước | Sau |
| --- | --- | --- |
| `GET /api/v1/me` với token giả | 503 `service_unavailable` — `Chưa cấu hình dịch vụ xác thực.` | 401 `unauthenticated` — `Phiên Supabase đã hết hạn.` |
| `GET /api/v1/wallets` với token giả | 503 `service_unavailable` | 401 `unauthenticated` |

Nguyên nhân: service chỉ có các biến `DB_*`. `SupabaseIdentity::verify()` thấy URL/key rỗng nên chặn trước khi gọi Supabase. Sau khi thêm `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` và deploy lại, request đi tới Supabase và trả đúng lỗi xác thực.

## 5. Kiểm thử end-to-end bằng tài khoản thử

Đăng ký qua Supabase Auth (autoconfirm bật), đăng nhập lại bằng mật khẩu, rồi dùng access token gọi backend Render.

| Bước | HTTP | Thời gian | Kết quả |
| --- | --- | --- | --- |
| Đăng ký Supabase | 200 | 954 ms | Có access token, user `3ade4ea5…` |
| Đăng nhập lại | 200 | 384 ms | `expires_in=3600` |
| `GET /api/v1/me` | 200 | 2.382 ms | Hồ sơ đúng, `email_verified=true` |
| `GET /api/v1/wallets` | 200 | 297 ms | Danh sách rỗng ban đầu |
| `GET /api/v1/wallet-categories` | 200 | 278 ms | 3 loại ví hệ thống |
| `GET /api/v1/categories?type=expense` | 200 | 1.237 ms | 12 danh mục |
| `GET /api/v1/categories?type=income` | 200 | 361 ms | 12 danh mục |
| `GET /api/v1/transactions` | 200 | 278 ms | Trang rỗng |
| `GET /api/v1/budgets` | 200 | 240 ms | Trang rỗng |
| `GET /api/v1/reports` thiếu ngày | 422 | 236 ms | Đúng validation |
| `POST /api/v1/wallets` | 201 | 403 ms | Tạo ví thử |
| `POST /api/v1/wallets` (ví thứ hai) | 201 | 806 ms | Phục vụ ca chuyển ví |
| `GET /api/v1/reports` kỳ 12/2026 | 200 | 228 ms | Thu/chi bằng 0 trước khi ghi |
| `POST /api/v1/transactions` | 201 | 564 ms | Chi 25.000 đ, có `Idempotency-Key` |
| `GET /api/v1/transactions` | 200 | 220 ms | 1 dòng, `-25000`, `expense` |
| `POST /api/v1/budgets` | 201 | 795 ms | Ngân sách tháng 500.000 đ |
| `GET /api/v1/budgets` | 200 | 895 ms | `spent=25000` |
| `DELETE /api/v1/budgets` | 200 | 226 ms | `deleted=true` |
| `POST /api/v1/transfers` | 201 | 265 ms | Chuyển 10.000 đ giữa hai ví |
| `GET /api/v1/reports` sau ghi | 200 | 779 ms | `expense=25000`, `has_transactions=true` |
| `DELETE /api/v1/wallets` | 200 | 241–302 ms | Ví có giao dịch được `deactivated`, không xóa cứng |
| `GET /api/v1/me` với token giả | 401 | 229–1.010 ms | Đúng lỗi phiên |

Tất cả request dùng tài khoản thử, không đọc hay sửa dữ liệu của hai người dùng thật. Sau kiểm tra, đã xóa ví, giao dịch, ngân sách và tài khoản QA; Supabase Auth còn đúng 2 người dùng thật.

## 6. Cold start và xử lý trong app

- Đo thực tế: request đầu tới Render sau thời gian ngủ mất khoảng 25,8 giây; các request sau 220–2.382 ms.
- Trước sửa: `ApiClient` chờ 10 giây kết nối và 15 giây phản hồi → cold start rơi vào `Không kết nối được máy chủ`.
- Sau sửa: chờ 15 giây kết nối, 30 giây phản hồi; `GET` thử lại một lần sau 500 ms khi timeout hoặc lỗi socket. `POST`/`PATCH`/`DELETE` không thử lại để tránh ghi trùng.
- Hai widget/unit test mới mô phỏng máy chủ chậm: GET lần đầu vượt timeout rồi thành công ở lần hai; POST chỉ gửi đúng một request và trả `network_unavailable`.

## 7. Kiểm tra build

| Bước | Kết quả |
| --- | --- |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 48/48 đạt |
| Build release `tool/build-release.ps1` | `0.1.2 (3)`, 59.784.203 bytes |
| SHA-256 APK | `77B7EDD54FB3C5DEDA9BA0DBA6A1775AF39F46AD460960D1593C16B48251DEA2` |
| Chứng chỉ ký | SHA-256 `497cec1668fd4eff51965b68a780e36da93088d13bdba8772db58f8ac2f1ea70`, `CN=OurBudget` |
| `aapt2 dump badging` | `versionCode='3'`, `versionName='0.1.2'`, minSdk 24, targetSdk 36 |
| Build debug với `config/production.json` | Thành công |
| Cấu hình nhúng trong APK | Release `libapp.so` và debug `kernel_blob.bin` đều chứa Render URL, Supabase URL, publishable key |
| Kiểm tra `production.json` | Từ chối placeholder, `sb_secret_*`, URL có path, thiếu tệp |

## 8. Giới hạn

- **Chưa cài APK trên thiết bị:** `adb devices` rỗng và `emulator -list-avds` không có AVD. Chưa xác minh luồng đăng nhập → tải dữ liệu bằng giao diện, chưa kiểm tra cold start khi app thật đang mở.
- **Chưa kiểm tra Google OAuth trên thiết bị:** chỉ xác minh email/mật khẩu qua Supabase Auth.
- **Thay đổi Render nằm ngoài repository:** hai biến môi trường được thêm trên dashboard; mã nguồn không chứa secret.
- **Render free có thể ngủ lại:** hành vi chậm 25–50 giây vẫn có thể tái diễn; app đã chịu được một chu kỳ cold start, không đảm bảo mọi mạng chậm.
- **Không commit/push:** working tree còn nhiều thay đổi khác của dự án.

## 9. Tệp liên quan

- [BUG-004](../bugs/BUG-004-render-missing-supabase-auth-env.md)
- `src/mobile/lib/core/network/api_client.dart`
- `src/mobile/lib/core/config/api_config.dart`
- `src/mobile/test/api_client_retry_test.dart`
- `src/docs/guides/GUIDES-007-ANDROID-RELEASE-BUILD.md`
- Log sanitized: `src/logs/production-connectivity-2026-12-02.log`
