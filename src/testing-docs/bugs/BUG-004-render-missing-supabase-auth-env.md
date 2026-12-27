# BUG-004 — APK release không gọi được Render vì thiếu cấu hình Supabase

- **Ngày:** 02/12/2026
- **Môi trường:** Windows 10 22H2, Flutter 3.50.1 / Dart 3.14.0, JBR 25.0.4.1, Android SDK 36, PostgreSQL Supabase (project `ohztwpsabwfhovrcvxnq`), backend Render `https://ourbudget.onrender.com`
- **Dự án:** `D:\.system\documents\School\DACN\git`
- **Mức độ:** chặn đăng nhập và tải dữ liệu trên bản release

## Hiện tượng

APK release mở được màn hình đăng nhập nhưng mọi thao tác tải dữ liệu đều lỗi:

- `Chưa cấu hình dịch vụ xác thực.`
- `Không thể kết nối máy chủ`
- `Không thể tải dữ liệu`

Gọi trực tiếp backend bằng token giả cho kết quả:

```text
GET https://ourbudget.onrender.com/api/v1/me      -> 503 service_unavailable
GET https://ourbudget.onrender.com/api/v1/wallets -> 503 service_unavailable
{"error":{"code":"service_unavailable","message":"Chưa cấu hình dịch vụ xác thực."}}
```

## Nguyên nhân gốc

1. **Render thiếu biến môi trường Supabase.** Web service chỉ có `DB_HOST`, `DB_NAME`, `DB_PASSWORD`, `DB_PORT`, `DB_USERNAME`. `SupabaseIdentity::verify()` nhận `supabase_url`/`supabase_publishable_key` rỗng nên chặn mọi request đã xác thực bằng `503 service_unavailable` (`Chưa cấu hình dịch vụ xác thực.`). Health check vẫn trả 200 vì endpoint này không kiểm tra xác thực, nên lỗi bị che.
2. **Timeout của app ngắn hơn cold start của Render.** Render free đo được khoảng 25,8 giây cho request đầu sau khi ngủ, trong khi `ApiClient` chỉ chờ 10 giây kết nối và 15 giây phản hồi. Mọi exception mạng bị đổi thành `Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.`
3. **`Không thể tải dữ liệu` là hệ quả.** Đây là thông báo chung của `ApiFailure.unavailable` khi request thất bại; không phải lỗi riêng của màn hình.

## Cách sửa

- Thêm `SUPABASE_URL=https://ohztwpsabwfhovrcvxnq.supabase.co` và `SUPABASE_PUBLISHABLE_KEY=<publishable key>` vào **Environment** của service `ourbudget` trên Render, sau đó deploy lại. Đây là thay đổi dashboard, không nằm trong mã nguồn.
- `src/mobile/lib/core/network/api_client.dart`:
  - Tăng timeout kết nối lên 15 giây và timeout phản hồi/đọc body lên 30 giây.
  - Thử lại **một lần** cho `GET` khi gặp `TimeoutException`/`SocketException`. Không thử lại `POST`/`PATCH`/`DELETE` để tránh tạo giao dịch trùng.
  - Cho phép truyền timeout qua constructor để kiểm thử nhanh, mặc định giữ nguyên hành vi production.
- `src/mobile/lib/core/config/api_config.dart`: bỏ segment rỗng khi ghép `/api/v1/...`.
- Không đổi kiến trúc, không thêm dependency, không tắt xác thực/RLS/TLS.

## Xác minh

| Bước | Kết quả |
| --- | --- |
| Render env sau deploy | Có đủ 7 biến, gồm `SUPABASE_URL` và `SUPABASE_PUBLISHABLE_KEY` |
| Token giả gọi `/api/v1/me` | `401 unauthenticated` (`Phiên Supabase đã hết hạn.`) thay cho 503 — cấu hình đã được nạp |
| Tài khoản thử Supabase | Đăng ký và đăng nhập thật thành công; `/api/v1/me` trả hồ sơ, email đã xác minh |
| CRUD thật | Ví, danh mục, giao dịch, ngân sách, chuyển ví và báo cáo đều trả 200/201 đúng |
| Dọn dữ liệu thử | Đã xóa ví, giao dịch, ngân sách và tài khoản QA; còn đúng 2 người dùng thật |
| `flutter analyze` | `No issues found!` |
| `flutter test` | 48/48 đạt, gồm 2 ca mô phỏng Render chậm và chống retry POST |
| Build release | `0.1.2+3`, 59.784.203 bytes, chữ ký `CN=OurBudget` |
| Build debug | Thành công với cùng `config/production.json` |
| Cấu hình trong APK | `libapp.so` (release) và `kernel_blob.bin` (debug) đều chứa Render URL, Supabase URL và publishable key |

Chi tiết từng request nằm trong [REPORT-005](../report/REPORT-005-production-connectivity.md) và log `src/logs/production-connectivity-2026-12-02.log`.

## Tệp thay đổi

- `src/mobile/lib/core/network/api_client.dart`
- `src/mobile/lib/core/config/api_config.dart`
- `src/mobile/test/api_client_retry_test.dart` (mới)
- `src/mobile/test/finance_format_test.dart`
- `src/mobile/pubspec.yaml` (`0.1.1+2` → `0.1.2+3`)
- `src/docs/guides/GUIDES-007-ANDROID-RELEASE-BUILD.md`
- `src/docs/guides/GUIDES-006-ANDROID-DEBUG-BUILD.md`

## Việc còn lại

- Cài APK lên điện thoại thật/emulator và chạy luồng đăng nhập → tải dữ liệu trên thiết bị. Máy kiểm thử hiện không có thiết bị ADB và không có AVD.
- Kiểm tra Google OAuth trên thiết bị; phiên này chỉ xác minh email/mật khẩu qua Supabase Auth.
- Không có thay đổi nào được commit/push.
