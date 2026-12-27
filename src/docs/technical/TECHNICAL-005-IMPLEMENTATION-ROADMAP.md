# Lộ trình triển khai OurBudget cho Android
API PHP dùng Supabase PostgreSQL từ ngày 22/11/2026. Các tham chiếu MySQL cũ mô tả phương án ban đầu trong báo cáo. [Ghi chú chuyển đổi](../guides/GUIDES-003-MYSQL-TO-POSTGRESQL.md) · [Hướng dẫn triển khai](../guides/GUIDES-002-SUPABASE-DEPLOYMENT.md) · [Quy ước dự án](TECHNICAL-001-PROJECT-CONVENTIONS.md)

**Cập nhật 22/11/2026:** chỉ dùng bảng và thuộc tính trong Word, trừ các điều chỉnh kỹ thuật đã duyệt. Xem [schema khởi tạo](../../supabase/schema.sql) và [hướng dẫn nâng cấp](../guides/GUIDES-002-SUPABASE-DEPLOYMENT.md).

Hiện trạng bắt đầu là cây thư mục `src/mobile/`. Mốc đầu tiên là chạy được ứng dụng Flutter trong Android Studio. Mốc chức năng đầu tiên là đăng nhập, tạo hoặc chọn ví, ghi một khoản thu/chi và thấy số dư cùng lịch sử cập nhật từ API. Sau đó mới hoàn thiện sửa/xóa, chuyển tiền, ngân sách và báo cáo. Kế hoạch bao gồm phần PHP/MySQL cần có để nghiệm thu ứng dụng với dữ liệu thật. [Cây thư mục Flutter](../architecture/ARCHITECTURE-002-FLUTTER-APPLICATION.md) · [Kiến trúc hệ thống](../architecture/ARCHITECTURE-001-SYSTEM-OVERVIEW.md) · [Kiến trúc Flutter](../architecture/ARCHITECTURE-002-FLUTTER-APPLICATION.md) · [Use-case UC1–UC24](../diagrams/DIAGRAMS-001-USE-CASES.md) · [Luồng Figma](../diagrams/DIAGRAMS-002-USER-FLOWS.md)

## Cách thực hiện từng bước

Làm theo thứ tự trong bảng. Trong mỗi bước có tích hợp, xác định hợp đồng cho riêng phân hệ đó, kiểm tra phần PHP/MySQL, nối Flutter rồi chạy ca nghiệm thu. Nếu chưa có API dùng được, có thể dựng ViewModel và giao diện với repository giả cùng kiểu dữ liệu. Ghi kết quả là **đã kiểm tra với dữ liệu giả** và giữ phần nghiệm thu API thật ở trạng thái chờ. Các bước nghiệp vụ sau có thể chuẩn bị giao diện độc lập, còn các ca phụ thuộc dữ liệu thật chạy khi API trước đó đã qua kiểm tra.

| Bước | Công việc | Phụ thuộc chính | Đầu ra để chuyển bước |
| --- | --- | --- | --- |
| 01 | Khởi tạo Flutter Android | Cây thư mục hiện có | Mở và chạy được ứng dụng từ Android Studio |
| 02 | Thiết lập theme, điều hướng, Provider và lớp dữ liệu | 01 | Khung ứng dụng chạy bằng repository giả |
| 03 | Chuẩn bị PHP/MySQL và quy ước HTTP | 01, 02 | Schema MySQL, dữ liệu kiểm thử và môi trường API truy cập được |
| 04 | Tài khoản và phiên | 02, 03 | Phiên hoạt động từ đăng nhập đến đăng xuất |
| 05 | Nguồn tiền và danh mục | 04 | Có ví và danh mục thật để ghi giao dịch |
| 06 | Ghi thu/chi, Trang chủ và Lịch sử | 05 | Luồng ghi tiền đầu tiên qua API thật |
| 07 | Sửa, xóa giao dịch và chuyển tiền | 06 | Số dư, lịch sử và quy tắc bảo toàn dữ liệu khớp |
| 08 | Ngân sách và cảnh báo | 07 | Ngân sách tổng và theo danh mục có trạng thái đúng |
| 09 | Báo cáo thống kê | 08 | Tổng và biểu đồ dùng cùng phạm vi dữ liệu |
| 10 | Nghiệm thu Android | 01–09 | Kết quả UC1–UC24 và bản cài kiểm thử |

## Bước 01. Khởi tạo dự án Flutter Android

1. Kiểm tra cây hiện có, nội dung `android/` và mọi tệp cục bộ trước khi khởi tạo. Dùng mẫu ứng dụng Flutter cho Android tại `src/mobile/`, giữ cấu trúc trong README và đối chiếu các tệp được sinh để tránh ghi đè nội dung đang có.
2. Tạo `pubspec.yaml`, entry point `lib/main.dart` và cấu hình Gradle/manifest từ mẫu. Ghi phiên bản Flutter/Dart thực tế sử dụng và lưu `pubspec.lock`.
3. Chạy `flutter doctor`, `flutter pub get` và `flutter analyze` từ dự án. Mở thư mục chứa `pubspec.yaml` trong Android Studio, chọn thiết bị Android và chạy entry point. Dùng một màn hình tối thiểu có tiêu đề OurBudget để xác nhận build và hiển thị tiếng Việt.

**Nghiệm thu** Android Studio nhận dự án Flutter, ứng dụng mở trên thiết bị kiểm thử, và kết quả phân tích không có lỗi. Ghi môi trường đã dùng để người khác chạy lại.

## Bước 02. Thiết lập nền Flutter và bản mẫu có tương tác

1. Trong `lib/design_system/`, đặt theme Material 3, màu, Inter, lưới và bo góc theo Figma. Khai báo các tài nguyên đã có trong `pubspec.yaml`. Trong `lib/widgets/`, dựng khung điều hướng bốn tab và nút **+**, cùng các thành phần dùng chung cần cho Trang chủ và biểu mẫu. Đối chiếu bố cục 390 × 844, bàn phím, cỡ chữ lớn và nút Back.
2. Trong `lib/app/`, thiết lập cổng phiên và chỗ lắp Provider. Phân hệ sở hữu màn hình, ViewModel và repository tương ứng. Giữ bản nháp ở biểu mẫu, dữ liệu ví và giao dịch ở repository theo phiên. Dùng repository giả để tập thử luồng mở Trang chủ, lịch sử và biểu mẫu, với trạng thái tải, rỗng, lỗi và làm mới.
3. Trong `lib/core/`, đặt cấu hình `API_BASE_URL`, ánh xạ lỗi HTTP và định dạng dùng chung khi được sử dụng lần đầu. Lắp tiền tố `/api/v1` ở một nơi. Tiền trên API là chuỗi số nguyên VND, client xử lý bằng số nguyên chính xác. Thời điểm giao dịch trao đổi theo ISO 8601 có độ lệch múi giờ và hiển thị theo `Asia/Ho_Chi_Minh`.

**Nghiệm thu** Tab giữ trạng thái khi chuyển qua lại, nút **+** trả về đúng màn hình nguồn, lớp giao diện chạy với dữ liệu giả và kiểm thử giải mã bảo toàn tiền lớn lẫn ngày phát sinh khi máy đặt múi giờ khác.

## Bước 03. Chuẩn bị PHP/MySQL và hợp đồng dùng chung

**Cập nhật 22/11/2026:** backend dùng Supabase PostgreSQL qua API PHP. Schema bảy thực thể nằm trong các migration tại `src/supabase/migrations`; chưa chuyển dữ liệu từ MySQL. Xem [ghi chú chuyển đổi](../guides/GUIDES-003-MYSQL-TO-POSTGRESQL.md) và [hướng dẫn triển khai](../guides/GUIDES-002-SUPABASE-DEPLOYMENT.md).


1. Kiểm tra nơi đặt mã PHP, môi trường chạy, MySQL và cách cung cấp cấu hình phát triển. Kiểm tra đích PowerDesigner trước khi sinh SQL vì PDM hiện đặt SAP SQL Anywhere 17. Đối chiếu ERD và PDM với kiến trúc đích MySQL InnoDB, sau đó dùng migration hoặc DDL đã kiểm tra trên cơ sở dữ liệu phát triển. Cơ sở dữ liệu này cần dựng lại được từ schema và dữ liệu mẫu.
2. Chỉ tạo users, wallet_categories, wallets, income_categories, outcome_categories, transactions và budgets. Google, xác minh và khôi phục là thuộc tính users; hàng đợi email và bộ đếm giới hạn truy cập nằm ngoài CSDL. Kiểm tra khóa ngoại, kiểu dữ liệu tiền, thứ tự ví 0..N−1 và hai tài khoản thử độc lập.
3. Chốt quy ước xác thực, cấu trúc lỗi có mã nghiệp vụ và lỗi theo trường, quy tắc phân trang và mẫu yêu cầu/phản hồi. Ghi rõ `401`, `404`, `409`, `422` và `500` để Flutter xử lý khác nhau. Chi tiết endpoint được chốt theo từng bước chức năng. Trong môi trường phát triển, kiểm tra đường kết nối từ Android Emulator hoặc thiết bị thật tới PHP và cấu hình HTTPS cho bản phát hành.

**Nghiệm thu** Dựng được cơ sở dữ liệu thử từ đầu. Kiểm thử được PHP kết nối MySQL và thiết bị gọi được API thử nghiệm. Có mẫu phản hồi thành công và lỗi để làm fixture cho Flutter.

## Bước 04. Tài khoản, hồ sơ và vòng đời phiên · UC1–UC5

1. Thống nhất endpoint và dữ liệu cho đăng ký, đăng nhập, đọc phiên/hồ sơ, đăng xuất, quên mật khẩu và cập nhật hồ sơ. Làm rõ hợp đồng ảnh đại diện trước khi nối trường này. Trên PHP, băm mật khẩu, xác thực token có hạn, thu hồi khi đăng xuất, dùng mã khôi phục có hạn và chỉ dùng một lần, giới hạn tần suất đăng nhập và gửi mã.
2. Trong Flutter, nối `auth/` và `profile/`. Lưu token trong vùng bảo mật, kiểm tra phiên trước khi mở dữ liệu cá nhân, tránh ghi token hoặc mã khôi phục vào log. Xử lý `401` ở một nơi đối với phiên đang dùng. Khi thoát phiên, xóa trạng thái và bỏ phản hồi trả muộn của phiên cũ, kể cả khi tài khoản khác đã đăng nhập.
3. Kiểm tra lỗi đăng ký, sai mật khẩu, phiên hết hạn, mã hết hạn hoặc đã dùng, và cập nhật hồ sơ thất bại. Phân biệt phiên hết hạn với mất mạng khi khôi phục phiên. Khi đăng xuất mất mạng, kết thúc phiên trên thiết bị và thể hiện việc thu hồi phía máy chủ còn chưa được xác nhận.

**Nghiệm thu** Tài khoản A đăng nhập, mở hồ sơ, đăng xuất và không thể dùng nút Back để xem dữ liệu cũ. Tài khoản B đăng nhập trên cùng thiết bị và không nhận trạng thái hay phản hồi của A.

## Bước 05. Nguồn tiền và danh mục · UC6–UC9, UC11–UC14

1. Nối `wallets/` với danh sách, tạo, sửa và xóa/ngừng sử dụng ví. API khởi tạo số dư hiện tại bằng số dư đầu kỳ. Khi sửa số dư đầu kỳ, áp dụng phần chênh lệch trong cùng giao tác. Ví mặc định có `wallets_priority = 0`, tiếp theo là 1, 2, …; chọn ví hoạt động theo thứ tự tăng dần rồi ID tăng dần. Chuẩn hóa thứ tự trong giao tác khi đổi mặc định, thêm/ngừng sử dụng/kích hoạt lại ví; kiểm tra cập nhật đồng thời và không có ví hoạt động.
2. Nối `categories/` với hai loại danh mục thu và chi. Cho xem danh mục hệ thống ở chế độ chỉ đọc và chỉ sửa danh mục tùy chỉnh của tài khoản hiện tại. Dùng định danh kèm loại danh mục ở nơi hợp đồng yêu cầu. Với ví và danh mục còn tham chiếu, dùng trạng thái ngừng hoạt động và giữ nhãn cho lịch sử. Kiểm tra hành vi này lại ở bước 07 sau khi đã có giao dịch.
3. Dùng chung dữ liệu từ repository cho màn hình danh sách và bộ chọn trong biểu mẫu ghi nhanh. Khi chưa có ví hoạt động, dẫn người dùng đến tạo ví. Sau khi sửa hoặc xóa, làm mới bộ chọn và danh sách liên quan.

**Nghiệm thu** Tạo được hai ví và danh mục thử, xác định đúng ví mặc định, tài khoản B không đọc hoặc sửa được dữ liệu riêng của A, và danh mục hệ thống vẫn hiển thị theo đúng loại.

## Bước 06. Ghi thu chi và đọc lịch sử · UC15–UC17, UC23

1. Chốt payload của `POST /api/v1/transactions`, kết quả `201 Created`, cấu trúc số dư trả về và hợp đồng danh sách. API kiểm tra loại giao dịch, quyền sở hữu và trạng thái tài nguyên, khóa ví rồi ghi giao dịch và số dư trong một giao tác. Lưu kết quả cùng `Idempotency-Key` để yêu cầu lặp cùng nội dung chỉ ghi một lần.
2. Nối `QuickTransactionBottomSheet` với danh mục, ví và giao dịch thật. Mặc định tab Chi tiêu, lấy ngày giờ hiện tại và mở ghi chú/ngày giờ tùy chọn. Chặn gửi hai lần khi đang lưu, giữ nội dung khi gặp lỗi. Với ghi chưa rõ kết quả, giữ nguyên nội dung và khóa cho lần thử lại. Với kết quả phát lại, tải số dư mới nhất.
3. Dùng phản hồi đã xác nhận để cập nhật Trang chủ, lịch sử và ví. Lịch sử nhóm theo ngày phát sinh và giữ bộ lọc khi quay lại. Nối bộ lọc ngày, ví, danh mục, tìm kiếm và phân trang theo hợp đồng. Khi đổi bộ lọc, tải lại trang đầu, bỏ phản hồi đến muộn của bộ lọc trước và gộp trang theo ID.

**Nghiệm thu** Ghi được cả thu lẫn chi. Ví có 100.000 đ, ghi chi 25.000 đ thì sau xác nhận còn 75.000 đ. Mất phản hồi sau khi máy chủ đã lưu rồi gửi lại cùng khóa vẫn chỉ có một bản ghi và số dư 75.000 đ. Khóa cũ với nội dung khác trả `409`.

## Bước 07. Sửa, xóa giao dịch và chuyển tiền · UC10, UC18–UC19, UC23

1. Nối thao tác sửa/xóa theo ID đã chọn. API khóa bản ghi và các ví bị ảnh hưởng, hoàn tác biến động cũ và áp dụng biến động mới trong cùng giao tác. Xử lý đổi số tiền, ví, danh mục hoặc kỳ. Khi kết quả sửa/xóa chưa rõ và hợp đồng không có chống lặp, đọc lại bản ghi trước khi cho phép thực hiện lại.
2. Chốt payload `POST /api/v1/transfers` và phạm vi thao tác với dòng chuyển trong lịch sử. Kiểm tra hai ví khác nhau, hoạt động, cùng tài khoản và số tiền dương. Khóa ví theo thứ tự ID thống nhất, ghi một bản ghi `TRANSFER` và cập nhật hai số dư trong cùng giao tác. Dùng khóa chống ghi trùng như bước 06.
3. Sau xác nhận, làm mới các ví, lịch sử và Trang chủ. Khi đổi kỳ hoặc danh mục, đánh dấu cả phạm vi cũ lẫn mới cần đọc lại. Kiểm tra xóa hoặc ngừng sử dụng ví/danh mục đã có dữ liệu và vẫn đọc được nhãn trong lịch sử.

**Nghiệm thu** Chuyển 20.000 đ khi A có 75.000 đ và B có 10.000 đ cho kết quả A còn 55.000 đ, B có 30.000 đ và tổng vẫn là 85.000 đ. Ca ghi đồng thời giữ đúng số dư. Ca lỗi sau một bước ghi hoàn tác toàn bộ giao tác.

**Cập nhật 29/11/2026.** API và biểu mẫu chuyển ví đã được triển khai. Kiểm thử HTTP xác nhận số dư, phát lại và hoàn tác khi lỗi. Sửa/xóa giao dịch và ca chuyển ví đồng thời còn chờ. [Báo cáo kiểm thử](../../testing-docs/test/TEST-007-launch-splash-and-transfers.md)

## Bước 08. Ngân sách và cảnh báo · UC20–UC21, UC24

1. Chốt hợp đồng kỳ, phạm vi tổng/danh mục, quy tắc ngân sách trùng và dữ liệu ưu tiên hiển thị trên Trang chủ nếu có nhiều kỳ. API tính tổng độ lớn các khoản chi theo thời điểm phát sinh và loại trừ chuyển nội bộ. Dùng khoảng từ đầu ngày bắt đầu đến trước đầu ngày sau ngày kết thúc theo `Asia/Ho_Chi_Minh`.
2. Nối `budgets/` cho tạo, đọc, sửa và xóa ngân sách tổng hoặc theo danh mục chi. Hiển thị số đã chi, hạn mức, tỷ lệ và nhãn trạng thái. Thanh tiến trình có thể dừng ở 100% về chiều dài, còn nhãn giữ tỷ lệ thực.
3. Nối cập nhật ngân sách sau khi giao dịch đã commit. Khi bước đọc ngân sách lỗi, vẫn báo giao dịch đã lưu và cung cấp thao tác tải lại ngân sách riêng. Khi sửa/xóa khoản chi hoặc chuyển kỳ, đọc lại phạm vi liên quan và cập nhật thẻ/bản cảnh báo trên Trang chủ.

**Nghiệm thu** Với hạn mức 100.000 đ, kiểm tra dưới 80.000 đ, đúng 80.000 đ, đúng 100.000 đ và trên 100.000 đ. Kiểm tra giao dịch ngay trước và đúng mốc đầu kỳ, chuyển nội bộ, sửa khoản chi sang kỳ khác, và lưu thành công khi đọc ngân sách thất bại.

**Cập nhật 29/11/2026.** Đã nối đọc ngân sách từ PostgreSQL, hiển thị tiến độ và tải lại sau ghi giao dịch. Tạo, sửa, xóa và kiểm tra trùng còn chờ. [Báo cáo kiểm thử](../../testing-docs/test/TEST-008-budget-spending.md)

## Bước 09. Báo cáo thống kê · UC22

1. Chốt cấu trúc phản hồi cho tổng thu, tổng chi, phân bổ danh mục và chuỗi thời gian. Thống nhất cách lọc theo kỳ và ví, cách chia nhóm tuần và cách hiển thị kỳ trống. API dùng cùng tập điều kiện cho tổng và biểu đồ, loại chuyển nội bộ khỏi thu/chi.
2. Nối `reports/` từ Ngân sách và Cá nhân, giữ đường quay lại đúng nơi mở. Dựng biểu đồ vòng và cột nhóm theo phương án Flutter đối chiếu Figma. Trình bày chú giải và số liệu bằng văn bản để đọc được cả khi biểu đồ khó phân biệt.
3. Làm mới báo cáo khi thay đổi kỳ, ví hoặc khi dữ liệu giao dịch liên quan thay đổi. Dùng dữ liệu xác nhận từ API cho nhãn tiền và tổng. Kiểm tra phản hồi đến muộn khi người dùng đổi bộ lọc liên tục.

**Nghiệm thu** Cùng kỳ và ví, tổng thu/chi và chuỗi biểu đồ khớp với tập giao dịch thử. Giao dịch chuyển nội bộ giữ nguyên các tổng. Kỳ trống và lỗi tải có thể phân biệt.

**Cập nhật 29/11/2026.** API báo cáo và màn hình số liệu theo tháng hoặc ví đã được nối từ Ngân sách và Cá nhân. Phần biểu đồ vòng và cột nhóm còn chờ. [Báo cáo kiểm thử](../../testing-docs/test/TEST-009-report-summary.md)

## Bước 10. Hồi quy, nghiệm thu và bàn giao

1. Chạy `flutter analyze`, `flutter test` và kiểm thử tích hợp trên Android. Chạy kiểm thử PHP/MySQL cho hợp đồng HTTP, cách ly tài khoản, rollback, cạnh tranh cập nhật số dư, chống gửi lặp và biên kỳ ngân sách. Lưu kết quả theo nhóm use-case và ghi rõ ca dùng giả lập dữ liệu hay API thật.
2. So sánh giao diện với Figma ở khung tham chiếu và chạy trên điện thoại hoặc Android Emulator ở kích thước khác. Kiểm tra nhập liệu tiếng Việt, bàn phím, văn bản lớn, nút Back, thao tác xác nhận, lỗi mạng và trạng thái rỗng.
3. Tạo bản cài Android kiểm thử và kiểm tra khởi động, cấu hình API, đăng nhập, ghi giao dịch, chuyển tiền và báo cáo từ bản cài. Ghi môi trường, phiên bản SDK, cách chạy, cách tạo dữ liệu thử và các quyết định còn mở.

**Bàn giao** Mỗi bước ghi lại phạm vi đã hoàn thành, tệp hoặc chức năng liên quan, kết quả kiểm tra và vướng mắc còn lại. Dùng bảng sau để rà đủ phạm vi trước khi nghiệm thu toàn ứng dụng.

| Use-case | Bước xác nhận chính |
| --- | --- |
| UC1–UC5 | 04 · tài khoản và hồ sơ |
| UC6–UC9, UC11–UC14 | 05 · ví và danh mục, kiểm chứng bảo toàn lịch sử ở 07 |
| UC10 | 07 · chuyển nội bộ |
| UC15–UC17 | 06 · ghi thu/chi, lịch sử và bộ lọc |
| UC18–UC19 | 07 · sửa/xóa và hoàn tác số dư |
| UC20–UC21 | 08 · cấu hình và quản lý ngân sách |
| UC22 | 09 · báo cáo |
| UC23 | 06 và 07 · tạo, sửa, xóa, chuyển tiền và cập nhật số dư |
| UC24 | 08 · cảnh báo sau khi commit và tải lại ngân sách |

## Công việc bổ sung theo đề xuất mới

Thực hiện các mục dưới đây ngay trong bước tương ứng, trước khi chuyển sang bước phụ thuộc. Phần nền SQL/PHP của bước 03 đã có mã; các luồng nghiệp vụ tiếp tục theo từng bước.

| Bước | Công việc bổ sung | Nghiệm thu bổ sung |
| --- | --- | --- |
| 02 | Chốt mã Material Icons, ánh xạ cục bộ, bộ chọn/fallback và quyền dùng logo | Offline, mã lạ, logo thiếu và nhãn trợ năng |
| 03 | Schema 7 thực thể; ưu tiên ASC; thuộc tính xác thực users và queue tệp | Cài mới và chuyển bản cũ có backup, bảo toàn dữ liệu |
| 04 | OAuth Android/Web client; xác minh ID token, liên kết có xác minh, phiên nội bộ; email đăng ký/đăng nhập và xác minh địa chỉ | Token sai/hết hạn, email trùng, Google-only, debug/release SHA-1; khôi phục phiên không gửi mail |
| 05 | Thứ tự ví 0..N−1 và đổi mặc định trong giao tác; danh mục icon theo allowlist | Ví 0 được chọn, cập nhật đồng thời không tạo nhiều mặc định; đọc được icon cũ |
| 06 | Thu/chi/chuyển ví theo dấu và ví đích; queue sau commit | Không thêm thuộc tính nếu chưa được duyệt; chuyển ví không tính vào thu/chi |
| 07 | Email sửa/xóa thu chi, snapshot trước xóa; sự kiện phân biệt từng lần sửa | Rollback không gửi thư, hai lần sửa thật có hai sự kiện |
| 08–09 | Giữ nguồn tổng hợp ngân sách/báo cáo từ giao dịch đã commit | Gửi mail không làm thay đổi số liệu |
| 10 | Kiểm tra email xác minh, timeout sau gửi, worker dừng và hết lượt retry; Google với chứng chỉ release | Báo cáo riêng kết quả nghiệp vụ và chuyển phát; ghi giới hạn trùng thư của SMTP |

Dùng mailbox thử có kiểm soát khi nghiệm thu email. Đăng ký tự cấp phiên chỉ phát sự kiện đăng ký; với email chưa xác minh, gửi thư xác minh và chỉ phát thông báo chứa dữ liệu tài khoản/tài chính sau xác minh. Bộ kiểm thử mới chạy qua SQL 001–004; 34 kiểm tra cũ chỉ là nhóm kiểm tra baseline trong bộ mới.

## Ràng buộc dữ liệu hiện hành

Không có transactions_type: xét ví đích trước dấu tiền; chuyển ví không tính vào thu/chi hoặc ngân sách. Các đề xuất khóa chống lặp, xóa mềm hoặc thuộc tính ngoài Word phải được duyệt riêng. Queue ghi sau commit, không nguyên tử với CSDL. Xem [chuẩn hóa](../guides/GUIDES-002-SUPABASE-DEPLOYMENT.md).

## Đánh giá tiến độ ngày 26/11/2026

Đối chiếu từng bước với mã nguồn tại `src/mobile/` (Flutter project root sau khi bỏ thư mục con `ourbudget/`) và `src/backend/`. Chỉ đánh dấu **Hoàn thành** khi có mã nguồn và kiểm thử tương ứng; các phần mới có giao diện hoặc mô hình dữ liệu nhưng chưa nối API được tính là **Đang thực hiện**.

| Bước | Mục tiêu | Đã có | Còn thiếu | Trạng thái | Ước lượng | Bằng chứng |
| --- | --- | --- | --- | --- | --- | --- |
| 01 | Khởi tạo Flutter Android | Project root `src/mobile/`, `pubspec.yaml`, `lib/main.dart`, Gradle/manifest, chạy được trên Android | — | **Hoàn thành** | 100% | `flutter pub get` OK; `flutter analyze` → "No issues found!"; `flutter build apk --debug` tạo `app-debug.apk` (131 MB, `com.ourbudget.ourbudget`, minSdk 24, arm64, build lại ngày 28/11/2026) |
| 02 | Theme, điều hướng, Provider, lớp dữ liệu | `design_system/app_theme.dart`, `widgets/main_navigation_shell.dart`, `ChangeNotifierProvider` trong `app/ourbudget_app.dart`, repository + ViewModel, định dạng VND/ngày | Kiểm tra trực quan với Figma trên thiết bị thật | **Hoàn thành** | 100% | Test theme/nav/form/format: `widget_test.dart`, `finance_format_test.dart`, `income_expense_chart_test.dart`; 26/26 test pass |
| 03 | Backend, schema và hợp đồng HTTP | PHP API tại `src/backend/`, 4 migration Supabase, 7 thực thể, `/api/v1/health` trả `database: ok` | — (đã chuyển từ MySQL sang Supabase PostgreSQL, có ghi chú) | **Hoàn thành** | 100% | `src/backend/public/index.php` route table; `src/supabase/migrations/*.sql`; health check thực tế ngày 26/11/2026 |
| 04 | Tài khoản, hồ sơ, phiên · UC1–UC5 | Đăng ký/đăng nhập email, Google OAuth qua Supabase, quên/đặt lại mật khẩu, xác minh email, đăng xuất, cập nhật hồ sơ, liên kết Google, lưu phiên bằng secure storage | Chạy Google OAuth trên thiết bị thật; kiểm tra tài khoản A/B trên máy thật | **Hoàn thành** | 90% | `lib/features/auth/*`, `lib/features/profile/*`; `auth_controller_test.dart` (10 test), `auth_widget_flow_test.dart` (3 test); endpoint `/api/v1/auth/*`, `/api/v1/me` |
| 05 | Nguồn tiền và danh mục · UC6–UC9, UC11–UC14 | Danh sách, tạo, sửa (tên, loại ví, số dư đầu kỳ tự bù trừ vào số dư hiện tại), xóa/ngừng dùng ví, đổi ví mặc định và chuẩn hóa priority 0..N−1 trong giao tác; danh mục thu/chi xem, tạo, sửa, xóa danh mục tùy chỉnh; danh mục hệ thống ở chế độ chỉ đọc | Kiểm thử cô lập tài khoản trên API thật và kiểm thử tải đồng thời | **Hoàn thành** | 95% | `FinanceDirectory.php` có đầy đủ `create/update/deleteWallet`, `create/update/deleteCategory`, `normalizePriorities`; `public/index.php` hỗ trợ `GET/POST/PATCH/DELETE /wallets` và `/categories`; `finance_directory_page.dart` hỗ trợ sửa/xóa/đổi mặc định ví và sửa/xóa danh mục tùy chỉnh; `wallet-category-rules-test.php` pass |
| 06 | Ghi thu/chi, Trang chủ, Lịch sử · UC15–UC17, UC23 | Tạo giao dịch qua API với `Idempotency-Key`, cập nhật số dư trong cùng giao tác, chống ghi trùng khi gửi lại, Trang chủ + Lịch sử nhóm theo ngày, lọc ví/danh mục/khoảng ngày/từ khóa, phân trang và giữ bộ lọc khi đổi tab | Đối chiếu trực quan với Figma trên thiết bị thật; kiểm thử ghi đồng thời trên database thật | **Hoàn thành** | 95% | `quick_transaction_bottom_sheet.dart`, `history_page.dart`, `ledger_view_model.dart`, `transaction_repository.dart`; `transactions-test.php`; 28/28 Flutter test; chi tiết tại [Báo cáo kiểm thử Bước 6](../../testing-docs/report/REPORT-004-step06-tets.md) |
| 07 | Sửa, xóa giao dịch và chuyển tiền · UC10, UC18–UC19 | Mô hình `TransactionKind.transfer`, quy tắc không tính chuyển ví vào thu/chi/ngân sách, test toán học ví | API `PATCH/DELETE /transactions`; API `POST /transfers`; UI sửa/xóa/chuyển tiền; hoàn tác số dư; email sự kiện | **Chưa thực hiện** | 10% | `transaction_repository.dart`, `test/transfer_test.dart` chỉ chạy repository giả; route table backend không có endpoint sửa/xóa/chuyển |
| 08 | Ngân sách và cảnh báo · UC20–UC21, UC24 | Đọc ngân sách từ API, thẻ tiến trình; thêm ngân sách tháng (hạn mức, danh mục) và xóa ngân sách | Sửa ngân sách, chọn kỳ tuần/năm trên UI, cảnh báo sau commit | **Đang thực hiện** | 40% | `POST/DELETE /api/v1/budgets` trong `FinanceDirectory.php`; form thêm và nút xóa trong `budgets_page.dart`; `budget_write_test.dart`; ca HTTP trong `transactions-test.php` |
| 09 | Báo cáo thống kê · UC22 | Biểu đồ thu/chi trên Trang chủ (ngày/tháng/năm) tính từ giao dịch đã tải, loại chuyển ví, có test | API báo cáo, lọc kỳ/ví, biểu đồ danh mục, màn hình báo cáo và điều hướng từ Ngân sách/Cá nhân | **Đang thực hiện** | 30% | `income_expense_chart.dart`; `income_expense_chart_test.dart` (3 test); không có `reports/` trong `lib/` hay route backend |
| 10 | Hồi quy, nghiệm thu, bàn giao | `flutter analyze` sạch, 34/34 unit/widget test, APK debug build được, tài liệu build APK và script PowerShell | Cài và nghiệm thu trên thiết bị thật; integration test; kiểm thử PHP trên database `_test` cho toàn bộ route; đối chiếu Figma; báo cáo UC1–UC24 | **Đang thực hiện** | 30% | `src/docs/guides/GUIDES-006-ANDROID-DEBUG-BUILD.md`; `integration_test/*.dart` chưa chạy (không có thiết bị/máy ảo); `src/supabase/tests/verify*.php` chưa chạy trong lần đánh giá này |

**Tổng hợp:** khoảng **69%** khối lượng 10 bước (trung bình có trọng số bằng nhau). Ba bước nền (01–03), luồng tài khoản (04), nguồn tiền (05), ghi thu/chi (06) và phần thêm/xóa ngân sách (08) đã dùng được; phần còn thiếu chủ yếu là sửa/xóa/chuyển tiền, sửa ngân sách và báo cáo từ API.

### Cập nhật ngày 29/11/2026

- Ghi nhanh: hàng chọn nhanh danh mục còn 3 mục, mỗi mục chia đều chiều rộng bằng `Expanded` trong `Row` (bỏ cách tính cột cũ).
- Ngân sách: thêm `POST`/`DELETE /api/v1/budgets` (kiểm tra hạn mức, kỳ, ngày, quyền sở hữu danh mục), form "Thêm ngân sách" cho tháng hiện tại và nút xóa có xác nhận trên từng thẻ. `flutter analyze` sạch, `flutter test --concurrency=1` qua 34/34, `php -l` sạch cho ba tệp PHP đã sửa. Ca HTTP ngân sách mới thêm vào `transactions-test.php` chưa chạy được vì máy không có PostgreSQL `_test` trên localhost (script tự bỏ qua với mã 77).

### Cập nhật ngày 28/11/2026

- Bước 05: hoàn tất `PATCH/DELETE` cho ví và danh mục, chuẩn hóa priority trong giao tác, chặn sửa danh mục hệ thống; `wallet-category-rules-test.php` pass.
- Bước 06: Lịch sử nối bộ lọc khoảng ngày/danh mục/từ khóa và phân trang với API, bỏ phản hồi đến muộn, gửi lại cùng khóa khi mất phản hồi; Ghi nhanh giữ nội dung khi lỗi. `flutter analyze` sạch, `flutter test --concurrency=1` qua 28/28, `transactions-test.php` pass trên database `_test`, migration `20261128090000_finance_write_integrity.sql` đã áp dụng và `/api/v1/health` trả `database: ok`.
- Chi tiết từng ca và các ca chưa chạy được (thiết bị thật, Figma, ghi đồng thời) ở [Báo cáo kiểm thử Bước 6](../../testing-docs/report/REPORT-004-step06-tets.md).

### Công việc bổ sung theo bảng đề xuất

| Bước | Trạng thái | Ghi chú |
| --- | --- | --- |
| 02 | Hoàn thành | Logo/wordmark, font Inter, mapping Material Icons trong `ledger_cards.dart`; test branding và màn hình hẹp |
| 03 | Hoàn thành | Schema 7 thực thể, `wallets_priority`, queue email ngoài CSDL |
| 04 | Đang thực hiện | OAuth qua Supabase và liên kết Google có trong mã; chưa kiểm tra SHA-1 release và luồng trên thiết bị thật |
| 05 | Chưa thực hiện | Chưa có chuẩn hóa thứ tự ví 0..N−1 khi đổi mặc định, chưa có allowlist icon danh mục |
| 06 | Đang thực hiện | Backend đọc được giao dịch chuyển ví nhưng `POST /transactions` chưa tạo chuyển ví; client chưa gửi `destination_wallet_id` |
| 07 | Chưa thực hiện | Chưa có email sửa/xóa, snapshot trước xóa, sự kiện phân biệt từng lần sửa |
| 08–09 | Chưa thực hiện | Chưa có nguồn tổng hợp ngân sách/báo cáo từ giao dịch đã commit |
| 10 | Đang thực hiện | Chưa chạy kiểm thử email xác minh, timeout worker, Google với chứng chỉ release |

### Việc nên làm tiếp theo

1. Bổ sung `PATCH/DELETE` cho ví và danh mục, hoàn thiện bước 05 (ưu tiên vì bước 06–07 phụ thuộc).
2. Nối bộ lọc ngày/danh mục/tìm kiếm/phân trang của Lịch sử với các tham số API đã có; thêm test mất phản hồi và gửi lặp.
3. Làm API + UI sửa/xóa giao dịch và `POST /transfers`, hoàn tất bước 07.
4. Làm API + UI ngân sách (bước 08), sau đó API báo cáo và màn hình báo cáo (bước 09).
5. Cài APK trên thiết bị thật, chạy `integration_test`, kiểm thử backend trên database `_test`, rồi nghiệm thu UC1–UC24 (bước 10).

### Kết quả kiểm thử dùng cho đánh giá này

- `flutter pub get`: thành công trong `src/mobile/`.
- `flutter analyze`: "No issues found!" (26,7 giây).
- `flutter test --concurrency=1`: **26/26 test pass** (10 giây). Kiểm thử này dùng bộ fixture HTTP chung của PHP và Flutter.
- `flutter build apk --debug --target-platform android-arm64 --dart-define=API_BASE_URL=http://172.240.8.148:8080`: thành công; APK tại `src/mobile/build/app/outputs/flutter-apk/app-debug.apk`, 98 MB, package `com.ourbudget.ourbudget`, minSdk 24, targetSdk 36.
- Chưa chạy: `integration_test/`, kiểm thử trên thiết bị thật, `src/supabase/tests/verify.php`, `verify-report.php` (cần database `_test`).
