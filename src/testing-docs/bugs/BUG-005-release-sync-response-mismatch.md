# BUG-005 — Release báo “Phản hồi từ máy chủ không hợp lệ” ở Quản lý ví và Danh mục thu/chi

- **Ngày:** 02/12/2026
- **Môi trường:** APK release `0.1.2+3`, backend Render `https://ourbudget.onrender.com`, Supabase `ohztwpsabwfhovrcvxnq`
- **Dự án:** `D:\.system\documents\School\DACN\git`

## Hiện tượng

Sau khi sửa BUG-004, các màn hình sau vẫn báo `Phản hồi từ máy chủ không hợp lệ.`:

- **Quản lý ví** (menu Hồ sơ).
- **Danh mục thu/chi** (menu Hồ sơ).
- Bảng giao dịch nhanh hiện nút **Tải lại danh mục** vì không tải được danh mục.

## Nguyên nhân gốc

Backend trên Render đang chạy commit `bc34bd7`, chưa có hỗ trợ `sync=summary|snapshot`. Trong khi đó APK release dùng `CategoryCache` gửi:

```text
GET /api/v1/wallets?sync=summary
GET /api/v1/wallets?sync=snapshot
GET /api/v1/categories?type=expense&sync=summary
GET /api/v1/categories?type=expense&sync=snapshot
GET /api/v1/wallet-categories?sync=snapshot
```

- Backend cũ trả danh sách phân trang `{ "data": [ ... ], "meta": {...} }` và bỏ qua `sync`.
- `ApiClient._objectData()` yêu cầu `data` là `Map<String, dynamic>`; gặp `List` thì ném `invalid_response` với đúng câu `Phản hồi từ máy chủ không hợp lệ.`
- Với `/wallet-categories`, backend cũ trả `{items: [...]}` (không có `count`/`version`) nên `CategoryCache._decode()` cũng từ chối.

Đây là lệch giao thức giữa APK và backend đang triển khai, không phải lỗi mạng hay dữ liệu người dùng.

## Cách sửa

Commit `add46fe` — `FIX: Dong bo vi va danh muc cho ung dung release`:

- `src/backend/src/FinanceDirectory.php`
  - `wallets()` và `categories()` trả `{count, version}` cho `sync=summary`, thêm `items` cho `sync=snapshot`.
  - `walletTypes()` nhận `$query` và dùng chung `directorySnapshot()`.
  - Phiên bản snapshot đổi khi tên/danh sách thay đổi, kể cả khi số lượng giữ nguyên.
- `src/backend/public/index.php`
  - Truyền `$_GET` vào `walletTypes()`.

Commit này cũng gồm các thay đổi backend đang có trong cây làm việc: `sort=created_at` + trường `created_at`, chỉ cho dùng danh mục đang hoạt động, và từ chối giao dịch/chuyển ví vượt số dư (`422 insufficient_balance`).

## Xác minh trên production

Dùng một tài khoản QA tạo qua `/api/v1/auth/register`, gọi trực tiếp Render, sau đó xóa tài khoản. Không đọc hay sửa dữ liệu của 2 người dùng thật.

| Endpoint | Kết quả |
| --- | --- |
| `GET /wallets?sync=summary` | `200`, `{count, version}` |
| `GET /wallets?sync=snapshot` | `200`, `{count, version, items}` |
| `GET /categories?type=expense&sync=summary` | `200`, `{count: 12, version}` |
| `GET /categories?type=expense&sync=snapshot` | `200`, 12 phần tử khớp `count` |
| `GET /categories?type=income&sync=summary` | `200`, `{count: 12, version}` |
| `GET /categories?type=income&sync=snapshot` | `200`, 12 phần tử khớp `count` |
| `GET /wallet-categories?sync=summary` | `200`, `{count: 3, version}` |
| `GET /wallet-categories?sync=snapshot` | `200`, 3 phần tử khớp `count` |
| Tạo 1 ví QA rồi `GET /wallets?sync=snapshot` hai lần | `200`, `count=1`, `items[0].name` đúng, `version` ổn định và khớp `sync=summary` |

- `php -l` sạch cho `FinanceDirectory.php` và `index.php`.
- Dọn dẹp: xóa tài khoản QA, còn đúng 2 người dùng thật.
- Log chi tiết (không có token/email): `src/logs/production-sync-2026-12-02.log`.

## Ảnh hưởng tới bản build

Không có thay đổi mã Flutter, cấu hình build hay chữ ký. APK `0.1.2+3` đã phát hành vẫn dùng được sau khi backend deploy. Bản final `1.1.2+4` được build lại sau đó chỉ để đổi phiên bản phát hành; giao thức đồng bộ đã có sẵn trong mã nguồn nên không cần sửa thêm.

## Việc còn lại

- Chưa cài APK lên thiết bị/emulator để bấm trực tiếp 3 màn hình: máy không có `adb devices` và không có AVD. Phần giao thức và dữ liệu đã được xác minh qua request thật tới production.
- Chưa kiểm tra cold start của Render ngay sau deploy trên thiết bị; client đã có timeout 15 giây kết nối / 30 giây phản hồi và một lần thử lại GET.

## Tệp thay đổi

- `src/backend/src/FinanceDirectory.php`
- `src/backend/public/index.php`
- `src/backend/tests/transactions-test.php`
