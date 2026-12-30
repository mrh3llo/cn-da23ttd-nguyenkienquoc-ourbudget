# OurBudget 1.1.3

OurBudget giúp bạn ghi chép thu chi, chuyển tiền giữa các ví và theo dõi ngân sách cá nhân trên Android.

## Điểm mới trong phiên bản 1.1.3

- Trong **Quản lý ví**, mở menu **⋮ → Đổi độ ưu tiên** để chọn vị trí của ví. Vị trí 1 là ví mặc định. Danh sách ví khi tạo giao dịch hiển thị các ví đang hoạt động theo thứ tự này.
- Ngân sách hỗ trợ kỳ ngày, tuần, tháng và khoảng ngày tùy chọn. Bạn có thể xem chi tiết, sửa hạn mức và đổi kỳ.
- Màn hình **Thông tin tài khoản** đã bỏ trường số điện thoại.

## Cài đặt

1. Tải `OurBudget-1.1.3.apk` trên điện thoại chạy Android 7.0 trở lên.
2. Mở tệp APK. Nếu Android yêu cầu, cho phép ứng dụng đang mở tệp cài đặt APK.
3. Chọn **Cập nhật** nếu đã cài OurBudget 1.1.2 có cùng chữ ký. Sau khi cài, mở OurBudget và đăng nhập.

## Kiểm tra tệp

| Thông tin | Giá trị |
| --- | --- |
| Gói Android | `com.ourbudget.ourbudget` |
| Phiên bản | `1.1.3` |
| Kích thước | 59.800.979 byte |
| SHA-256 | `630D3DE025A88C3A0821DF1096768A42F7248214C096F63CDA5E451B1CFEDDFC` |
| Mã nguồn | `6d0ea367e6c467259bd3c2beea2da39c57b53984` |

Để đối chiếu SHA-256 trên Windows, mở PowerShell trong thư mục chứa APK và chạy lệnh sau.

```powershell
Get-FileHash -Algorithm SHA256 .\OurBudget-1.1.3.apk
```

## Ghi chú triển khai

Máy chủ cần API hỗ trợ `PATCH /api/v1/wallets` với trường `priority`. Triển khai API trước khi chạy migration xóa các cột hồ sơ cũ. Sao lưu dữ liệu và kiểm tra lịch sử migration của môi trường trước khi nâng cấp.
