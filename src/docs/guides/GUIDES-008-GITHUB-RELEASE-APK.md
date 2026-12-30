# Đưa APK OurBudget lên GitHub Releases

Tài liệu này hướng dẫn đưa APK release đã ký lên trang **Releases** của GitHub để người khác tải và cài trực tiếp, không cần Android Studio hay Flutter.

- Repository: `https://github.com/mrh3llo/cn-da23ttd-nguyenkienquoc-ourbudget`
- Trang Releases: `https://github.com/mrh3llo/cn-da23ttd-nguyenkienquoc-ourbudget/releases`
- APK hiện tại: `src/mobile/build/app/outputs/flutter-apk/app-release.apk`
- Phiên bản final: `1.1.3+7` → `versionName=1.1.3`, `versionCode=7`
- Kích thước: `59.800.979 bytes`
- SHA-256 APK: `630D3DE025A88C3A0821DF1096768A42F7248214C096F63CDA5E451B1CFEDDFC`

> Không commit APK, keystore, `key.properties`, `config/production.json` hay `.env` vào Git. APK được tải lên **Releases**, không nằm trong lịch sử mã nguồn. GitHub giới hạn mỗi tệp Release 2 GB; APK ~57 MB nằm trong giới hạn.

## 1. Kiểm tra APK trước khi phát hành

Từ `src/mobile`:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\build-release.ps1
```

Script đọc phiên bản từ `pubspec.yaml`, build bằng `config/production.json`, rồi tự kiểm tra:

- `versionCode`/`versionName` trong APK khớp `pubspec.yaml`.
- Chữ ký không phải `CN=Android Debug`.
- In kích thước, SHA-256 APK và SHA-256 chứng chỉ.

Kết quả mong đợi của bản final:

```text
Version : 1.1.3 (7)
Size    : 59800979 bytes
SHA-256 : 630D3DE025A88C3A0821DF1096768A42F7248214C096F63CDA5E451B1CFEDDFC
Cert    : 497cec1668fd4eff51965b68a780e36da93088d13bdba8772db58f8ac2f1ea70
```

Nếu số liệu khác, dùng đúng số liệu script in ra cho bước 5. Không phát hành APK ký bằng debug key.

Đổi tên tệp để người tải dễ nhận biết (không bắt buộc):

```powershell
Copy-Item '.\build\app\outputs\flutter-apk\app-release.apk' `
  '.\build\app\outputs\flutter-apk\OurBudget-1.1.3.apk'
```

## 2. Commit mã nguồn và tạo tag

Chỉ tag khi mã nguồn đã được commit và push. Thay `1.1.3` bằng đúng `versionName` trong `pubspec.yaml`.

```powershell
Set-Location 'D:\.system\documents\School\DACN\git'
git status --short
git log -1 --oneline

git tag -a v1.1.3 6d0ea36 -m "OurBudget 1.1.3 (versionCode 7)"
git push origin v1.1.3
```

Quy ước:

- Tag trùng `versionName`: `v1.1.3`.
- Mỗi lần phát hành tăng `versionCode` trong `pubspec.yaml` (ví dụ `1.1.2+6` → `1.1.3+7`), rồi tạo tag mới.
- Không sửa hoặc xóa tag đã phát hành; tạo bản mới thay thế.

## 3. Tạo Release trên giao diện GitHub

1. Mở `https://github.com/mrh3llo/cn-da23ttd-nguyenkienquoc-ourbudget/releases`.
2. Bấm **Draft a new release**.
3. Ở **Choose a tag**, chọn tag `v1.1.3` vừa push. Nếu chưa thấy, bấm **Create new tag on publish** và nhập `v1.1.3`.
4. **Release title:** `OurBudget 1.1.3`.
5. **Describe this release:** dán nội dung README ở mục 4 và sửa lại nếu cần.
6. Kéo tệp `OurBudget-1.1.3.apk` (hoặc `app-release.apk`) vào ô **Attach binaries by dropping them here**.
7. Giữ **Set as the latest release**.
8. Bấm **Publish release**.

Sau khi publish, kiểm tra:

- Trang Release hiện đúng tiêu đề, tag và tệp APK.
- Bấm tải APK bằng một tài khoản GitHub khác hoặc cửa sổ ẩn danh; tệp tải về có đúng kích thước và SHA-256.
- Mở link Release trên điện thoại, tải và cài; Android sẽ hỏi cho phép cài từ nguồn không xác định.

## 4. Nội dung phát hành

Sao chép nội dung Markdown dưới đây vào phần mô tả trên GitHub. [README OurBudget 1.1.3](../releases/RELEASES-001-OURBUDGET-1-1-3.md)

## 5. Kiểm tra SHA-256 sau khi tải

Trên Windows:

```powershell
Get-FileHash -Algorithm SHA256 .\OurBudget-1.1.3.apk
```

So sánh với SHA-256 ghi trong Release. Nếu khác, tệp tải bị lỗi hoặc đã bị thay thế — tải lại, không cài.

Trên điện thoại có Termux:

```bash
sha256sum OurBudget-1.1.3.apk
```

## 6. Cách làm nhanh bằng GitHub CLI (tùy chọn)

Máy phát triển hiện chưa cài `gh`. Nếu muốn dùng dòng lệnh:

```powershell
winget install --id GitHub.cli
gh auth login
gh release create v1.1.3 `
  '.\build\app\outputs\flutter-apk\OurBudget-1.1.3.apk' `
  --title 'OurBudget 1.1.3' `
  --notes-file '../docs/releases/RELEASES-001-OURBUDGET-1-1-3.md' `
  --latest
```

`gh` sẽ tạo tag nếu tag chưa tồn tại. Nếu đã push tag ở bước 2, `gh` dùng lại tag đó.

## 7. Lỗi thường gặp

| Hiện tượng | Nguyên nhân | Cách sửa |
| --- | --- | --- |
| Không thấy tag khi tạo Release | Chưa `git push origin v1.1.3` | Push tag rồi tải lại trang Releases |
| GitHub báo tag đã tồn tại | Tag đã tạo trước đó | Dùng đúng tag, hoặc tăng phiên bản và tạo tag mới |
| Người dùng không cài được | Điện thoại chặn nguồn không xác định | Bật **Cài đặt → Bảo mật → Cài đặt từ nguồn không xác định** cho trình duyệt/tệp |
| Cài đè bản cũ thất bại | APK mới có `versionCode` thấp hơn hoặc khác chữ ký | Tăng `versionCode`, build và ký bằng đúng keystore release |
| APK quá lớn | Build kèm nhiều kiến trúc | Giữ nguyên APK hiện tại (~57 MB) hoặc tách ABI nếu thật sự cần |
| Lộ keystore/bí mật | Đã commit `key.properties`, `.jks`, `.env` | Gỡ khỏi Git, đổi khóa/bí mật, không chỉ xóa tệp ở commit sau |

## 8. Việc không nên làm

- Không commit `src/mobile/build/` hoặc tệp `.apk` vào Git.
- Không tải lên keystore `ourbudget-release.jks`, `key.properties`, `config/production.json`, `src/backend/.env`.
- Không dùng `service_role`/`sb_secret_*` trong APK. APK chỉ được chứa `SUPABASE_URL` và publishable key.
- Không sửa `applicationId` giữa các bản phát hành; người dùng sẽ phải cài lại và mất liên kết dữ liệu cũ.
- Không phát hành APK chưa chạy `apksigner verify`.
