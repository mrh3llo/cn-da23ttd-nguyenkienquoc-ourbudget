# Báo cáo kiểm thử Bước 6 – Ghi thu chi và đọc lịch sử

Ngày kiểm thử 28/11/2026. Phạm vi lấy từ [lộ trình triển khai](../../docs/technical/TECHNICAL-005-IMPLEMENTATION-ROADMAP.md), phần Bước 05 và Bước 06. Môi trường gồm PHP 8.2, PostgreSQL 17 cục bộ có cơ sở dữ liệu `_test`, và Flutter chạy unit/widget test trên Windows. Các ca HTTP sử dụng hai tài khoản thử có phiên Bearer. Các ca xác thực Flutter sử dụng dữ liệu và dịch vụ giả lập.

## Đánh giá Bước 5 – Nguồn tiền và danh mục

| Yêu cầu | Kết quả đối chiếu |
| --- | --- |
| UC6–UC9. Danh sách, tạo, sửa, ngừng dùng ví, số dư, thứ tự mặc định | API đã kiểm tra tài khoản trống, tạo hai ví, số dư ban đầu, đổi mặc định, ngừng dùng, kích hoạt lại, và sửa số dư đầu kỳ. Khi số dư đầu kỳ tăng 50.000 đ, số dư sau các giao dịch tăng đúng 50.000 đ. `FinanceDirectory` dùng khóa theo tài khoản và chuẩn hóa thứ tự ví trong cùng giao tác. |
| UC11–UC14. Tách danh mục thu/chi, quyền sở hữu và nhãn lịch sử | API đã kiểm tra danh mục hệ thống đúng loại và trả 403 khi sửa, tài khoản B không đọc hoặc sửa danh mục riêng của A, và danh mục có giao dịch được ngừng dùng và giữ nhãn trong lịch sử. Kiểm thử Flutter đã chạy ca hiển thị và tạo danh mục theo từng loại. |
| Dùng dữ liệu ví/danh mục trong Ghi nhanh, làm mới sau quản lý | Ghi nhanh dùng danh sách ví từ `LedgerViewModel` và chọn danh mục bằng màn hình dùng chung với quản lý danh mục. Bộ chọn mang ID và loại danh mục. Khi rời quản lý ví, Flutter tải lại dữ liệu. Khi danh sách ví hoạt động rỗng, mã điều hướng sang quản lý ví. Chưa chạy nhánh điều hướng tài khoản rỗng với Flutter kết nối API trên Android. |

Các lỗi quan trọng đã xử lý gồm lỗi kích hoạt lại ví khi trùng thứ tự, nguy cơ xung đột giữa các thao tác sắp xếp ví và việc từ chối xóa danh mục đang được tham chiếu thay vì ngừng dùng. Migration liên kết tài khoản cũng được sửa đích của hai trigger để có thể chạy chuỗi migration trên cơ sở dữ liệu mới. Không dùng tỷ lệ 95% trong ghi chú lộ trình làm kết quả nghiệm thu.

## Mục tiêu và phạm vi Bước 6

- UC15–UC17 và UC23. Ghi thu/chi thật, kiểm tra quyền và trạng thái ví/danh mục, trả HTTP 201 cùng số dư, và ghi dữ liệu cùng khóa chống lặp trong một giao tác PostgreSQL. Gửi lại cùng khóa vẫn trả cùng ID và đọc số dư mới nhất. API giữ khả năng phát lại khóa hợp lệ từ kho tệp cũ.
- Ghi nhanh mặc định Chi tiêu, dùng thời điểm hiện tại khi người dùng chưa chọn giờ và cho mở ghi chú/ngày giờ. Biểu mẫu chặn gửi hai lần khi đang lưu. Khi chưa rõ kết quả, biểu mẫu giữ nội dung và khóa tới lần thử lại. Phản hồi xác nhận cập nhật số dư và giao dịch hiển thị trên Trang chủ, đồng thời tải lại truy vấn Lịch sử.
- Lịch sử nhóm theo ngày phát sinh, tìm theo tên danh mục hoặc ghi chú, lọc khoảng ngày, ví và danh mục, tải theo trang, giữ bộ lọc khi đổi tab, bỏ phản hồi cũ khi đổi bộ lọc và gộp theo ID.
- Plugin thiết kế Figma trong repo được cập nhật trước mã giao diện Flutter theo phương án đã thống nhất. Thiết kế dùng các thành phần, kiểu chữ, màu và khoảng cách có sẵn. Figma MCP từ chối thao tác trên tệp gốc do giới hạn lượt gọi của gói Starter.

## Kết quả kiểm thử

| Ca kiểm thử | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
| --- | --- | --- | --- |
| Cài phụ thuộc Flutter | Phân giải thành công theo lockfile | `flutter pub get` chạy thành công. | Pass |
| Phân tích Flutter | Không có lỗi hay cảnh báo | `flutter analyze --no-pub` báo `No issues found!`. Đã chạy lại sau lần Dart hết bộ nhớ. | Pass |
| Hồi quy Flutter | Các unit/widget test đều qua | `flutter test --no-pub --concurrency=1` qua **28/28**, gồm xác thực giả lập, điều hướng, định dạng, biểu đồ và chuyển ví giả lập. | Pass |
| Bản nháp khi mất phản hồi | Giữ số tiền, khóa, thời điểm và dữ liệu giao dịch | Widget test mô phỏng mất phản hồi sau ghi. Hai lần gọi dùng cùng khóa và dữ liệu, nút Thử lại hoạt động. | Pass |
| Phân trang và phản hồi sai thứ tự | Kết quả cũ bị bỏ, giao dịch trùng ID chỉ hiện một lần | Widget test chủ động trả kết quả cũ đến muộn rồi trả trang hai có ID trùng. UI giữ kết quả đúng. | Pass |
| Điều hướng và bộ lọc | Quay lại tab vẫn giữ bộ lọc, giao dịch mới làm mới Lịch sử và Trang chủ | Widget test chọn ví, chuyển tab, ghi chi rồi kiểm tra số dư giảm và bộ lọc vẫn còn. | Pass |
| Mã nguồn PHP và thiết kế | Các tệp hợp lệ về cú pháp | `php -l` qua với lớp API và script HTTP. `node --check` qua với plugin Figma của repo. | Pass |
| Migration và health | Schema cài được trên PostgreSQL 17 mới | Đã chạy 5 migration. API health cục bộ trả `database: ok`. | Pass |
| Phiên HTTP và cô lập tài khoản | Thiếu phiên trả 401. B không đọc/sửa ví, danh mục hay lịch sử của A | HTTP cục bộ trả trạng thái đúng, ví/danh mục/lịch sử riêng của A không xuất hiện với B. | Pass |
| Quản lý ví và danh mục | Hai ví có thứ tự 0, 1. Đổi mặc định, ngừng dùng, kích hoạt lại và chỉnh số dư đúng. Danh mục hệ thống chỉ đọc | HTTP trả thứ tự và số dư đúng. Danh mục hệ thống trả 403 khi sửa. Ví và danh mục ngừng dùng từ chối giao dịch mới và giữ nhãn lịch sử. | Pass |
| Kiểm tra thu/chi và gửi lại | Chi 25.000 đ từ 100.000 đ còn 75.000 đ. Gửi lại cùng khóa chỉ một bản ghi. Đổi nội dung trả 409 | Script đọc dòng trạng thái 201 rồi bỏ phần nội dung phản hồi đầu, gửi lại cùng khóa và nhận cùng ID, đúng một bản ghi và 75.000 đ. Cùng khóa với số tiền khác trả 409. Thu thêm 10.000 đ trả 85.000 đ. Phát lại khoản chi cũ trả số dư mới 85.000 đ. | Pass |
| Hoàn tác khi lỗi ghi | Lỗi sau cập nhật ví phải hoàn tác số dư và giao dịch | Ràng buộc tạm trên DB thử buộc thao tác chèn giao dịch thất bại. Số dư vẫn là 85.000 đ và số bản ghi vẫn là hai. | Pass |
| Lọc HTTP và múi giờ | Kết hợp ngày, ví, danh mục và từ khóa. Phân trang đúng, không lệch ngày Việt Nam | Hai trang có ID khác nhau và cờ `has_more` đúng. Truy vấn kết hợp trả giao dịch lúc 00:01 (+07:00). Ngày không hợp lệ trả 422. | Pass |
| Ghi song song thứ tự ví | Hai tiến trình tạo ví cùng tài khoản, thứ tự vẫn liên tục | Kịch bản đã có trong script HTTP. Lần chạy hai máy chủ bị gián đoạn ở kết nối DB trước khi vào ca này. | Not Tested |
| So sánh thiết kế trên Figma và Android | Khung dựng được hiển thị đúng, đối chiếu các trạng thái trên màn hình Android | Đã kiểm tra cú pháp plugin cục bộ. Chưa render và đối chiếu với tệp Figma gốc. | Not Tested |
| Tích hợp Flutter–API–Supabase Auth trên Android | Android ghi và đọc dữ liệu qua phiên Supabase thật | Chưa chạy thư mục `integration_test/`. ADB không liệt kê thiết bị ở lần kiểm tra. | Not Tested |

Ca kiểm thử phân trang ban đầu thất bại vì callback `setState` trả về `Future` khi bấm tải thêm. Đã sửa callback đồng bộ và chạy lại bộ 28 ca. Script `wallet-category-rules-test.php` cũng chạy qua ba kiểm tra sơ bộ về phương thức, phép tính số dư và thứ tự. Các kết luận nghiệp vụ Bước 5 dựa trên các ca HTTP và Flutter bên trên.

## Tệp thay đổi

| Tệp | Vai trò |
| --- | --- |
| `src/dgr/wireframes-figma/code.js` | Khung Ghi nhanh thử lại và Lịch sử có bộ lọc/tải thêm |
| `src/backend/src/FinanceDirectory.php` | Thứ tự ví, trạng thái danh mục, ghi thu chi nguyên tử và truy vấn lịch sử |
| `src/backend/tests/transactions-test.php` | Kiểm thử API HTTP với PostgreSQL riêng |
| `src/supabase/migrations/20261123061525_auth_user_link.sql` | Sửa schema trong tên hàm của trigger |
| `src/supabase/migrations/20261128090000_finance_write_integrity.sql` | Migration mới cho thứ tự ví, danh mục và khóa chống lặp trên bảng giao dịch |
| `src/mobile/lib/core/network/api_client.dart` | Đọc từng trang và kiểm tra cấu trúc phản hồi |
| `src/mobile/lib/features/transactions/data/transaction_repository.dart` | Payload định danh, số dư xác nhận và tham số lọc |
| `src/mobile/lib/features/transactions/presentation/ledger_view_model.dart` | Trạng thái lưu và đọc từng trang theo bộ lọc |
| `src/mobile/lib/features/transactions/presentation/quick_transaction_bottom_sheet.dart` | Giữ bản nháp và khóa qua lần thử lại |
| `src/mobile/lib/features/transactions/presentation/history_page.dart` | Bộ lọc, trạng thái tải và phân trang |
| `src/mobile/lib/features/finance/presentation/finance_directory_page.dart` | Trả danh mục có ID và loại cho bộ chọn |
| `src/mobile/lib/features/profile/presentation/profile_page.dart` | Tải lại ví sau khi rời màn hình quản lý |
| `src/mobile/lib/widgets/main_navigation_shell.dart` | Nối bộ chọn danh mục vào Ghi nhanh |
| `src/mobile/test/widget_test.dart` | Ca hồi quy thử lại, lọc và phân trang |
| `src/docs/technical/TECHNICAL-002-HTTP-API-CONTRACT.md` | Hợp đồng ghi thu/chi và truy vấn lịch sử |
| `src/bugs/REPORT-004-step06-tets.md` | Báo cáo này |

## Đánh giá và giới hạn còn lại

Các tiêu chí số dư, gửi lại và 409 của Bước 6 đã qua trên HTTP cục bộ. Luồng giao diện đã qua kiểm thử widget. Cần áp dụng migration cho môi trường đích trước khi chạy backend mới. Nghiệm thu trực quan trên tệp Figma gốc và kiểm thử tích hợp Android bằng dữ liệu thử vẫn còn.

Phân trang theo offset có thể dịch chuyển nếu dữ liệu thay đổi giữa hai lần đọc. Lịch sử gộp theo ID và tải lại trang đầu sau khi ghi hoặc đổi bộ lọc. Bản nháp đang chờ xác nhận tồn tại trong phiên Ghi nhanh hiện tại. Chưa kiểm thử phục hồi sau khi hệ điều hành đóng ứng dụng. Môi trường mới dùng [schema hợp nhất](../../supabase/schema.sql).

## APK Android debug

| Kiểm tra | Kết quả | Trạng thái |
| --- | --- | --- |
| Build từ `src/mobile/` | `flutter build apk --debug --no-pub --target-platform android-arm64 --dart-define=API_BASE_URL=http://127.0.0.1:8080` hoàn tất thành công. | Pass |
| Tệp và chữ ký APK | Tệp mới có 137.420.163 byte. `apksigner` xác minh chữ ký v2. Package `com.ourbudget.ourbudget`, minSdk 24, targetSdk 36. Đã xác nhận có thư viện Flutter ARM64. | Pass |
| Địa chỉ API và thông tin nhạy cảm | Tìm thấy URL `http://127.0.0.1:8080` trong APK. Kiểm tra nội dung gói không tìm thấy tệp `.env`, giá trị bí mật backend được đối chiếu, token Supabase đặc quyền hoặc URI PostgreSQL có mật khẩu. Chuỗi trùng tiền tố khóa trong mã biên dịch được đối chiếu với hằng tiền tố và định danh công khai của Supabase SDK. | Pass |
| Cài đặt và kiểm thử trên điện thoại | Chưa cài hoặc chạy trên thiết bị thật. | Not Tested |

Đường dẫn tuyệt đối: `D:\.system\documents\School\DACN\git\src\mobile\build\app\outputs\flutter-apk\app-debug.apk`.

SHA-256: `463833f24855f90af9a789838ae20857e57d5bd7687661c8acb2645f3b2ae2ae`.

Để dùng cấu hình USB, chạy backend trên máy phát triển ở cổng 8080 với schema đã cập nhật, rồi chạy `adb reverse tcp:8080 tcp:8080` cho điện thoại đã kết nối.
