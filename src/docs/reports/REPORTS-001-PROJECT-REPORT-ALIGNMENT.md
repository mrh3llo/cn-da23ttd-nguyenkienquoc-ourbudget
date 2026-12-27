# Đối chiếu báo cáo đồ án và ứng dụng OurBudget

**Mốc đối chiếu** — mã nguồn trong thư mục làm việc ngày 01/12/2026, gồm các thay đổi chưa commit trên nền `11deb76`. Nhật ký kiểm thử dùng làm minh chứng có ngày 30/11/2026. **Bản đề xuất để chỉnh sửa** — báo cáo CSDL PostgreSQL. Số trang là số in trên PDF PostgreSQL gồm 56 trang, chưa tính việc dàn lại sau khi sửa. Dùng số mục để tìm đoạn tương ứng trong Word. Bản PDF 57 trang còn mô tả MySQL, được xem là tài liệu lịch sử trong lần đối chiếu này. [Word PostgreSQL](<../../../thesis/doc/2. Báo cáo đề tài.docx>) · [PDF PostgreSQL](<../../../thesis/pdf/2. Báo cáo đề tài.pdf>) · [PDF trước chuyển đổi](<../../../thesis/pdf/2. Báo cáo đề tài.pdf>)

Các nhận định về chức năng dựa trên đường chạy của Flutter, định tuyến PHP và lược đồ SQL. Kết quả kiểm thử dựa trên nhật ký cục bộ còn lưu. Mức ưu tiên **Nghiêm trọng (Critical)** áp dụng cho sai lệch về xác thực, dữ liệu, giao tác hoặc kết quả nghiệm thu. **Cao (High)** áp dụng cho mô tả sai phạm vi và giao diện. **Trung bình (Medium)** áp dụng cho công nghệ và phương pháp trình bày. **Thấp (Low)** áp dụng cho biên tập, đánh số hoặc dẫn chiếu.

## Tóm tắt sai lệch và thứ tự sửa

- [ ] **Nghiêm trọng.** Chốt Supabase Auth là cơ chế xác thực của Flutter. Tách các điểm cuối PHP tương thích và sửa bảng API (R05, R08).
- [ ] **Nghiêm trọng.** Thay ERD, mô hình vật lý và Bảng 3.1–3.7 dựa trên `schema.sql` (R07).
- [ ] **Nghiêm trọng.** Viết lại luồng ghi thu/chi/chuyển ví, điều kiện số dư và chống ghi lặp (R06, R09).
- [ ] **Nghiêm trọng.** Hoàn thiện Chương 4 với kết quả có bằng chứng, ca chưa kiểm chứng và điều kiện phát hành (R12, R13).
- [ ] **Cao.** Cập nhật mục tiêu, yêu cầu, sơ đồ Use-case, nghiệp vụ ngân sách và phạm vi báo cáo (R01, R03–R04, R10).
- [ ] **Cao.** Mô tả đường chạy Flutter hiện hành, bộ nhớ đệm và thông báo. Phân biệt nguyên mẫu Figma với ảnh bản chạy (R04, R11).
- [ ] **Trung bình.** Sửa mô tả công nghệ và phân biệt mô hình PowerDesigner với lược đồ thực thi (R02).
- [ ] **Thấp.** Hoàn thiện kết luận, rà thuật ngữ, mục lục và danh mục hình bảng (R14).

## R01. Mục tiêu và phạm vi sản phẩm — Cao

**Vị trí** — Tóm tắt đồ án, mục 2 và 4, tr. 12–14. Chương 1, mục 1.1–1.4, tr. 15–17.

**Hiện trạng và vấn đề.** Báo cáo nêu lợi ích giám sát chi tiêu cho phụ huynh và mô tả kết quả phần mềm ở thì dự kiến. Phiên bản hiện tại có một vai trò người dùng cá nhân, không có luồng chia sẻ hồ sơ hoặc vai trò phụ huynh. Flutter có khả năng đa nền tảng, còn bản đồ án có cấu hình Android.

**Đề xuất.** Thay phần phạm vi trong 1.4 và dùng đoạn kết quả dưới đây để cập nhật mục 4 của Tóm tắt. Giữ phần lý do chọn đề tài. Chỉnh câu về phụ huynh thành nhu cầu tự quản của sinh viên.

> Đề tài xây dựng ứng dụng OurBudget trên Android nhằm hỗ trợ sinh viên và người dùng cá nhân ghi chép, theo dõi và phân tích tình hình tài chính. Phiên bản thực hiện gồm xác thực tài khoản và quản lý hồ sơ, thiết lập ví thủ công, quản lý danh mục thu chi, ghi khoản thu/chi và chuyển ví, tra cứu lịch sử, lập ngân sách tháng, xem báo cáo và xem thông báo giao dịch trong ứng dụng. Dữ liệu nghiệp vụ được xử lý tại API PHP và lưu tập trung trong PostgreSQL. Ứng dụng sử dụng một phần dữ liệu lưu trên thiết bị để giảm thời gian chờ khi hiển thị.
>
> Phạm vi hiện tại giới hạn ở việc quản lý tài chính của từng tài khoản độc lập. Ví tiền mặt, tài khoản ngân hàng và ví điện tử là các nguồn tiền do người dùng khai báo. Kết nối ngân hàng tự động, chia sẻ dữ liệu cho người giám sát và đính kèm ảnh hóa đơn thuộc phạm vi mở rộng.

**Minh chứng và hình bảng.** Dùng bảng yêu cầu của R03. [Điều hướng chính](../../mobile/lib/widgets/main_navigation_shell.dart) · [Cấu hình Android](../../mobile/android/app/build.gradle.kts)

## R02. Nền tảng và công cụ — Trung bình

**Vị trí** — Chương 1, mục 1.3.2, tr. 16–17. Chương 2, mục 2.2.3–2.5, tr. 23–27.

**Hiện trạng và vấn đề.** Tên PostgreSQL và Supabase đã xuất hiện trong bản 2.2, nhưng vai trò của Supabase Auth chưa được tách rõ khỏi vai trò lưu trữ. Phần phương pháp chưa phân biệt PowerDesigner với SQL thực thi. Các quy tắc 50/30/20 và sáu chiếc lọ ở mục 2.1.2 là cơ sở lý thuyết, còn biểu mẫu ngân sách hiện nhận hạn mức nhập tay.

**Đề xuất.** Giữ phần cơ sở lý thuyết và thêm đoạn liên hệ với đồ án ở cuối mục 2.4.3. Dùng tên `PostgreSQL` thống nhất trong toàn văn.

> Ứng dụng Android được phát triển bằng Flutter và Dart. Provider điều phối trạng thái, `supabase_flutter` cung cấp các chức năng xác thực, `flutter_secure_storage` lưu phiên và một số dữ liệu hỗ trợ hiển thị, còn `timezone` hỗ trợ quy đổi thời gian nghiệp vụ. API sử dụng PHP 8.2 trở lên theo cấu hình Composer, với PDO và trình điều khiển PostgreSQL. Trên nền tảng Supabase, dịch vụ Auth quản lý định danh và cơ sở dữ liệu PostgreSQL lưu hồ sơ cùng dữ liệu tài chính. Figma được dùng để mô tả nguyên mẫu giao diện. PowerDesigner lưu các mô hình phân tích, còn lược đồ SQL trong kho xác định cấu trúc của môi trường PostgreSQL thực thi.
>
> Các mô hình phân bổ tài chính được nghiên cứu để làm cơ sở thiết kế. Trong phiên bản hiện thực, người dùng tự nhập hạn mức phù hợp với mục tiêu của mình và theo dõi mức sử dụng theo kỳ, danh mục hoặc tổng chi tiêu.

**Minh chứng và hình bảng.** Dùng sơ đồ A ở mục 3.5.1. [Flutter pubspec](../../mobile/pubspec.yaml) · [PHP Composer](../../backend/composer.json) · [Nguyên mẫu Figma trong kho](../diagrams/DIAGRAMS-003-FIGMA-WIREFRAMES.md) · [Lược đồ thực thi](../../supabase/schema.sql)

## R03. Yêu cầu chức năng và phi chức năng — Cao

**Vị trí** — Chương 3, mục 3.1.1–3.1.3, tr. 28–31, trọng tâm tr. 30–31.

**Hiện trạng và vấn đề.** Mục 3.1.2 ghi có sửa/xóa giao dịch và gộp mọi hình thức lập ngân sách định kỳ. API giao dịch chỉ có GET/POST, còn màn Ngân sách tạo tháng hiện tại. Mục 3.1.3 dùng các nhận định về hiệu năng như kết quả đã đo.

**Đề xuất.** Thay mục 3.1.2 và bổ sung đoạn tiêu chí ở 3.1.3 dưới đây. Chèn bảng yêu cầu ngay dưới đoạn đầu. Mô tả nhận xét về ứng dụng tham khảo trong 3.1.1 như cơ sở thiết kế, không dùng để suy ra kết quả đo của OurBudget.

> Các yêu cầu chức năng được tổ chức theo nhóm tài khoản, ví, danh mục, giao dịch, ngân sách, báo cáo và hỗ trợ. Luồng giao dịch bao gồm tạo khoản thu, khoản chi và chuyển tiền nội bộ. Lịch sử cho phép tìm kiếm và lọc theo tiêu chí. Chức năng ngân sách cho phép thêm hạn mức tháng hiện tại, xem mức sử dụng và xóa hạn mức. Báo cáo hỗ trợ theo dõi tổng thu chi, chi tiêu theo danh mục và số liệu từng tuần trong tháng đã chọn.
>
> Về yêu cầu phi chức năng, ứng dụng ưu tiên bố cục nhất quán, phản hồi rõ khi chờ hoặc lỗi, và sự toàn vẹn của số dư khi ghi đồng thời. Kiểm tra đầu vào và quyền sở hữu được thực hiện ở phía máy chủ. Bộ nhớ đệm giúp hiển thị sớm dữ liệu đã đọc. Tốc độ phản hồi và khả năng sử dụng trên thiết bị thật cần được đánh giá bằng các ca đo có cấu hình và dữ liệu xác định.

**Minh chứng và hình bảng.** Thêm [bảng yêu cầu chức năng](REPORTS-002-PROJECT-REPORT-TABLES.md#yêu-cầu-chức-năng--mục-312). [Định tuyến PHP](../../backend/public/index.php) · [Ngân sách Flutter](../../mobile/lib/features/budgets/presentation/budgets_page.dart) · [Báo cáo Flutter](../../mobile/lib/features/reports/presentation/reports_page.dart)

## R04. Use-case và nguyên mẫu thiết kế — Cao

**Vị trí** — Chương 3, mục 3.2.1 và Hình 3.1, tr. 31–33. Mục 3.4.1–3.4.2, Bảng 3.8–3.9 và Hình 3.6–3.8, tr. 41–46.

**Hiện trạng và vấn đề.** Hình 3.1 gộp sửa/xóa giao dịch vào phạm vi thực hiện và nối thêm giao dịch trực tiếp với kiểm tra hạn mức. Hình 3.6–3.8 thể hiện quy chuẩn và nguyên mẫu cũ. Nội dung kèm hình ghi đăng ký có số điện thoại và mô tả hộp thoại cảnh báo bật tự động. Giá trị màu chữ phụ trong Bảng 3.8 là `#64748B`, còn theme ứng dụng đặt `#475569`.

**Đề xuất.** Thay Hình 3.1 bằng sơ đồ B. Giữ Hình 3.6–3.8 với chú thích *nguyên mẫu thiết kế* hoặc xuất ảnh Figma mới sau khi xác nhận phiên bản. Dùng ảnh APK từ Chương 4 minh họa kết quả. Trong Bảng 3.8, thay màu chữ phụ bằng `#475569` khi bảng mô tả theme đang chạy. Trong Bảng 3.9 ghi phông Inter, cỡ chữ bằng điểm ảnh logic. Các cấp chữ ở Figma là thông số thiết kế, còn phần hiện thực dùng ThemeData và cấu hình riêng của từng thành phần.

> Tác nhân chính của hệ thống là người dùng cá nhân. Supabase Auth tham gia với vai trò dịch vụ hỗ trợ xác thực. Trong phạm vi đã triển khai, ghi khoản thu/chi và chuyển ví bao hàm cập nhật số dư nguồn tiền. Lọc và tìm kiếm mở rộng thao tác xem lịch sử. Trạng thái hạn mức xuất hiện trong luồng xem ngân sách. Use-case sửa và xóa giao dịch được giữ trong tài liệu đặc tả ban đầu với trạng thái chưa hiện thực.
>
> Hệ thống thiết kế sử dụng Material 3, phông Inter, màu chủ đạo #1E6F5C, nền #F8FAFC, viền #E2E8F0, chữ chính #0F172A và chữ phụ #475569. Khoảng cách cơ sở là 16 điểm ảnh logic, bán kính thẻ là 16 và bán kính cửa sổ nhập nhanh là 24. Số tiền được định dạng theo VND. Nguyên mẫu Figma dùng để trình bày ý tưởng và hướng tương tác. Kết quả lập trình được minh họa bằng ảnh chụp từ bản Android có phiên bản xác định.

**Minh chứng và hình bảng.** [Sơ đồ Use-case cập nhật](../diagrams/DIAGRAMS-004-PROJECT-REPORT-DIAGRAMS.md#b-use-case-phiên-bản-triển-khai--hình-31) · [Theme](../../mobile/lib/design_system/app_theme.dart) · [Biểu mẫu xác thực](../../mobile/lib/features/auth/presentation/auth_page.dart)

## R05. Kịch bản đăng nhập, cập nhật hồ sơ và đổi mật khẩu — Nghiêm trọng

**Vị trí** — Chương 3, mục 3.2.1, kịch bản số 3, tr. 33. Mục 3.5.2, tr. 48–49 và 3.6.3, tr. 52.

**Hiện trạng và vấn đề.** Kịch bản Google và email mô tả Flutter gửi ID token tới PHP, còn mục 3.5.2 mô tả đúng hướng Supabase OAuth. Phần 3.6.3 ghi hồ sơ được đọc qua GET `/me`. Flutter hiện đọc hồ sơ phiên từ SDK và sửa thuộc tính người dùng qua SDK. Báo cáo thiếu màn đổi mật khẩu và ô xác nhận khi đăng ký.

**Đề xuất.** Thay kịch bản số 3 và phần mô tả xác thực Flutter bằng nội dung sau, giữ phần PHP tương thích ở R08. Bổ sung sơ đồ E và ảnh xác thực/đổi mật khẩu.

> Người dùng đăng ký bằng họ tên, địa chỉ email và mật khẩu. Biểu mẫu kiểm tra mục xác nhận mật khẩu trước khi gửi yêu cầu đăng ký đến Supabase Auth. Người dùng đăng nhập bằng email và mật khẩu hoặc qua Google OAuth với PKCE. Luồng Google và liên kết trong trình duyệt sử dụng URI quay về `com.ourbudget.ourbudget://auth-callback`. Thư xác minh và khôi phục mật khẩu được yêu cầu qua SDK. Khi nhận phiên khôi phục, ứng dụng mở biểu mẫu đặt lại mật khẩu.
>
> Màn hình Thông tin tài khoản được mở từ phân hệ Cá nhân. Việc cập nhật tên, số điện thoại, URL ảnh đại diện và email được gửi qua Supabase SDK. Tài khoản hỗ trợ phương thức email có thể đổi mật khẩu trong một màn hình riêng. Ứng dụng kiểm tra ba trường nhập, xác minh mật khẩu hiện tại bằng Supabase và đối chiếu định danh trước khi cập nhật. Tất cả trường mật khẩu ẩn mặc định và có nút hiện/ẩn riêng. Đăng xuất từ ứng dụng dùng phạm vi phiên cục bộ của SDK.

**Minh chứng và hình bảng.** [AuthRepository](../../mobile/lib/features/auth/data/auth_repository.dart) · [AuthController](../../mobile/lib/features/auth/presentation/auth_controller.dart) · [Màn đổi mật khẩu](../../mobile/lib/features/profile/presentation/change_password_page.dart) · [Sequence xác thực](../diagrams/DIAGRAMS-004-PROJECT-REPORT-DIAGRAMS.md#e-sequence-đăng-nhập-và-gọi-api--bổ-sung-mục-352)

## R06. Kịch bản và sơ đồ hoạt động — Nghiêm trọng

**Vị trí** — Chương 3, mục 3.2.1, kịch bản số 1–2, tr. 32–33. Mục 3.2.2 và Hình 3.2–3.3, tr. 33–35.

**Hiện trạng và vấn đề.** Kịch bản ghi giao dịch nêu HTTP 200, mâu thuẫn với 201 ở trang 34. Mô tả ngân sách gọi `checkBudgetStatus(category_id, amount)` sau khi ghi khoản chi, có hộp thoại ghi đè và cảnh báo nổi. API hiện định tuyến GET/POST/DELETE cho ngân sách, tổng hợp số đã chi khi đọc và không có đường ghi đè chuyên biệt.

**Đề xuất.** Thay hai kịch bản và hai hình bằng sơ đồ C, D kèm đoạn mô tả sau.

> Người dùng có phiên hợp lệ chọn loại giao dịch, ví và số tiền. Khoản thu hoặc chi yêu cầu danh mục tương ứng, còn chuyển tiền yêu cầu ví đích khác ví nguồn. Flutter kiểm tra dữ liệu biểu mẫu và gửi yêu cầu POST kèm khóa chống ghi lặp. API kiểm tra dữ liệu và số dư trong giao tác, trả 201 cùng số dư xác nhận khi thành công. Khi kết quả ghi chưa xác định do lỗi mạng hoặc lỗi máy chủ, ứng dụng giữ bản nháp để có thể thử lại cùng khóa. Khi thiếu số dư, hệ thống trả lỗi nghiệp vụ và không ghi giao dịch.
>
> Người dùng thiết lập hạn mức từ màn hình Ngân sách bằng cách nhập số tiền và chọn danh mục chi hoặc Tất cả chi tiêu. Màn hình tạo hạn mức cho tháng hiện tại. Khi xem danh sách, hệ thống đọc hạn mức và số đã chi rồi biểu diễn mức sử dụng trên thẻ. Sau khi ghi giao dịch, ứng dụng làm mới các dữ liệu hiển thị theo luồng của từng màn hình. Quy tắc cảnh báo trình bày ở mục 3.5.4.

**Minh chứng và hình bảng.** [Sơ đồ C và D](../diagrams/DIAGRAMS-004-PROJECT-REPORT-DIAGRAMS.md#c-luồng-hoạt-động-ghi-khoản-thu-chi-và-chuyển-ví--hình-32) · [Biểu mẫu giao dịch](../../mobile/lib/features/transactions/presentation/quick_transaction_bottom_sheet.dart) · [ViewModel](../../mobile/lib/features/transactions/presentation/ledger_view_model.dart)

## R07. ERD và mô hình dữ liệu vật lý — Nghiêm trọng

**Vị trí** — Chương 3, mục 3.3.1–3.3.2, Hình 3.4–3.5 và Bảng 3.1–3.7, tr. 35–40.

**Hiện trạng và vấn đề.** Bản mô tả nêu mọi giao dịch có một danh mục và mọi khóa chính là BIGINT. Bảng 3.6 dùng `wal_wallets_id` còn SQL hiện dùng `destination_wallet_id`. Bảng 3.1 thiếu UUID Supabase. Bảng 3.4–3.5 thiếu quyền sở hữu và trạng thái hoạt động của danh mục. Bảng giao dịch thiếu ba cột chống ghi lặp. Bảng 3.7 ghi sai chính tả `NUMBERIC` và diễn giải quan hệ danh mục thu như tính năng đã có. Tệp PDM native khai báo DBMS đích SAP SQL Anywhere 17. Bản sao PDB còn chứa tên cột ví đích cũ.

**Đề xuất.** Thay Hình 3.4–3.5 và toàn bộ Bảng 3.1–3.7. Ghi rõ tên kiểu, cột bắt buộc và phạm vi áp dụng của các khóa. Giữ mô hình PowerDesigner cũ như sản phẩm trung gian nếu hội đồng yêu cầu, dùng SQL làm nguồn kiểm chứng kiểu và ràng buộc.

> Mô hình nghiệp vụ gồm bảy bảng trong lược đồ `public`. Bảng `users` chứa hồ sơ ứng dụng, liên hệ với định danh trong `auth.users` qua UUID duy nhất và trigger đồng bộ. Một người dùng có nhiều ví, giao dịch và ngân sách. Mỗi ví thuộc một loại ví. Danh mục thu và chi dùng chung khi cột chủ sở hữu rỗng và trở thành danh mục riêng khi cột này tham chiếu tài khoản. Giao dịch thu và chi dùng một danh mục phù hợp. Chuyển tiền có ví nguồn và ví đích khác nhau, cùng chủ tài khoản, với hai trường danh mục để trống.
>
> Các khóa chính của `users`, `wallets`, `transactions` và `budgets` dùng kiểu `integer` sinh bằng identity. Khóa danh mục và loại ví dùng `bigint`. Tiền giao dịch và số dư dùng `bigint`, hạn mức ngân sách dùng `numeric(19,0)`. Hai khóa ngoại ghép của giao dịch bảo toàn quan hệ cùng chủ giữa giao dịch và từng ví. Ràng buộc hình dạng giao dịch phân biệt thu, chi và chuyển tiền, ràng buộc duy nhất theo tài khoản và khóa chống ghi lặp bảo toàn tính nhất quán khi gửi lại. Môi trường PostgreSQL mới được khởi tạo từ `src/supabase/schema.sql`, môi trường đang vận hành được nâng cấp theo lịch sử migration tương ứng.

**Minh chứng và hình bảng.** [ERD và mô hình vật lý](../diagrams/DIAGRAMS-004-PROJECT-REPORT-DIAGRAMS.md#g-erd-postgresql--thay-hình-34) · [Từ điển dữ liệu đầy đủ](REPORTS-002-PROJECT-REPORT-TABLES.md#từ-điển-dữ-liệu--bảng-31-đến-37) · [Lược đồ PostgreSQL](../../supabase/schema.sql) · [PDM](../../dgr/database-dgr/PDM_OurBudget.pdm)

## R08. Kiến trúc, hợp đồng HTTP và kiểm soát truy cập — Nghiêm trọng

**Vị trí** — Chương 3, mục 3.5.1–3.5.2, Bảng 3.10, tr. 46–49.

**Hiện trạng và vấn đề.** Bảng 3.10 đánh dấu nhiều API đã chạy là bước sau, dự kiến đường dẫn theo `/{id}` và PUT/DELETE cho giao dịch, ghi PUT cho ngân sách. Phần bảo mật trộn `BINARY(32)` từ MySQL với PostgreSQL `bytea` và trộn thời hạn phiên nội bộ với Supabase. Tài liệu kỹ thuật cũ trong kho cũng giữ một số mô tả của phương án trước.

**Đề xuất.** Thay Bảng 3.10, bổ sung sơ đồ A và dùng đoạn mô tả sau. Dùng HTTP cục bộ chỉ trong phần kiểm thử, cấu hình URL HTTPS cho bản release.

> Hệ thống gồm tầng giao diện Android, API nghiệp vụ PHP và cơ sở dữ liệu PostgreSQL. Dịch vụ Supabase Auth đảm nhiệm xác thực định danh. Flutter gửi access token trong tiêu đề Bearer khi gọi API. PHP xác minh token qua Supabase Auth, kiểm tra email đã xác minh và ánh xạ định danh sang `users_id` của hồ sơ đang hoạt động. Các thao tác dữ liệu cá nhân sử dụng định danh do máy chủ xác lập. Lược đồ bật RLS và thu hồi quyền truy cập trực tiếp đến các bảng nghiệp vụ từ các vai trò ứng dụng công khai. Máy chủ đọc và ghi qua PDO với truy vấn tham số hóa.
>
> API trả JSON qua tiền tố `/api/v1`, gắn mã theo dõi yêu cầu và báo lỗi theo mã HTTP. Các điểm cuối xác thực PHP được duy trì cho chế độ tương thích, sử dụng token phiên hex được lưu dưới dạng băm trong cột `bytea`. Thư của cơ chế tương thích được xử lý bằng hàng đợi tệp và thành phần gửi SMTP. Luồng xác thực Flutter sử dụng cấu hình và phiên của Supabase. Ở môi trường phân phối, ứng dụng kết nối tới địa chỉ HTTPS của API PHP.

**Minh chứng và hình bảng.** [Bảng API thay thế](REPORTS-002-PROJECT-REPORT-TABLES.md#đặc-tả-api--bảng-310) · [Router](../../backend/public/index.php) · [Xác minh token Supabase](../../backend/src/SupabaseIdentity.php) · [AuthService](../../backend/src/AuthService.php) · [Định dạng phản hồi](../../backend/src/Http.php)

## R09. Giao tác và bảo toàn số dư — Nghiêm trọng

**Vị trí** — Chương 3, mục 3.5.3, tr. 49–50.

**Hiện trạng và vấn đề.** Phần này diễn giải hoàn tác khi sửa/xóa giao dịch như chức năng thực tế. Nó chưa trình bày ràng buộc thiếu số dư, vị trí lưu khóa chống ghi lặp và sự khác nhau giữa số dư đang hiển thị với số dư đang được kiểm tra trong CSDL.

**Đề xuất.** Thay mục 3.5.3 bằng ba đoạn dưới đây. Dùng sơ đồ C và ca kiểm thử đồng thời làm minh họa.

> Khi tạo ví, số dư hiện tại được khởi tạo bằng số dư đầu kỳ. Khi điều chỉnh số dư đầu kỳ, số dư hiện tại được điều chỉnh theo phần chênh lệch. Ví mặc định được chọn trong tập ví hoạt động theo thứ tự ưu tiên và mã ví. Ví hoặc danh mục còn tham chiếu có thể chuyển sang trạng thái ngừng hoạt động để giữ lịch sử.
>
> Khi ghi giao dịch, API xác nhận chủ sở hữu và khóa các hàng ví theo thứ tự ID tăng dần. Khoản thu cộng vào ví, khoản chi trừ từ ví và chuyển tiền đồng thời trừ ví nguồn, cộng ví đích. Điều kiện cập nhật ở PostgreSQL từ chối khoản chi hoặc chuyển làm số dư ví nguồn âm. Bản ghi giao dịch và số dư được commit chung, hoặc hoàn tác chung khi có lỗi. Số dư lưu trên thiết bị chỉ phục vụ hiển thị, phía máy chủ luôn dùng số dư trong cơ sở dữ liệu để quyết định ghi giao dịch.
>
> Ứng dụng gửi khóa chống ghi lặp cho thao tác ghi mới. API lưu khóa, dấu vết nội dung và dữ liệu phản hồi trên bản ghi giao dịch. Phát lại cùng nội dung trả giao dịch đã ghi và số dư được đọc lại. Khóa đã dùng với nội dung khác trả lỗi 409. Sau khi nhận xác nhận ghi, ứng dụng cập nhật dữ liệu hiển thị và yêu cầu đồng bộ cache ví.

**Minh chứng và hình bảng.** [Tạo và phát lại giao dịch](../../backend/src/FinanceDirectory.php) · [Repository Flutter](../../mobile/lib/features/transactions/data/transaction_repository.dart) · [Kiểm thử giao dịch](../../backend/tests/transactions-test.php)

## R10. Tổng hợp ngân sách và báo cáo — Cao

**Vị trí** — Chương 3, mục 3.5.4, tr. 50, và tiêu chí liên quan ở mục 3.7.2, tr. 53.

**Hiện trạng và vấn đề.** Mục 3.5.4 ghi chức năng dự kiến, trạng thái vượt mức có bất đẳng thức `R ≤ 100%`, và mô tả bước kiểm tra ngân sách bắt buộc sau COMMIT. SQL hiện tính tổng chi lúc đọc danh sách. Flutter tách mức chạm đúng hạn mức và vượt hạn mức. Màn báo cáo hiện dùng thẻ tổng và danh sách theo tuần/danh mục.

**Đề xuất.** Thay mục 3.5.4 và tiêu chí ngưỡng ở 3.7.2 bằng nội dung dưới đây. Dùng ảnh màn ngân sách và báo cáo thay ảnh biểu đồ tròn nếu ảnh đó đang được dùng để chứng minh kết quả chạy.

> Số đã chi của ngân sách là tổng độ lớn các khoản chi trong kỳ. Ngân sách theo danh mục áp dụng thêm điều kiện lọc theo danh mục chi. Ngân sách tổng dùng toàn bộ khoản chi của tài khoản. Kỳ tính được quy đổi theo giờ Việt Nam, từ đầu ngày bắt đầu đến trước đầu ngày kế tiếp sau ngày kết thúc. Giao dịch chuyển ví được loại khỏi tổng hợp thu, chi và ngân sách.
>
> Tỷ lệ sử dụng được xác định bằng số đã chi chia cho hạn mức và nhân 100%. Thẻ ngân sách hiển thị bốn trạng thái gồm An toàn dưới 80%, Cảnh báo từ 80% đến dưới 100%, Chạm hạn mức khi bằng 100% và Vượt hạn mức khi lớn hơn 100%. Trạng thái hiển thị được tính khi đọc dữ liệu ngân sách. Báo cáo thống kê cho phép chọn tháng và nguồn tiền, trình bày tổng thu/chi, chi theo danh mục và số liệu theo tuần. Trang chủ có biểu đồ cột so sánh thu và chi theo ngày, tháng hoặc năm.

**Minh chứng và hình bảng.** [Truy vấn tổng hợp](../../backend/src/FinanceDirectory.php) · [Thẻ ngân sách](../../mobile/lib/widgets/ledger_cards.dart) · [Báo cáo](../../mobile/lib/features/reports/presentation/reports_page.dart) · [Biểu đồ Trang chủ](../../mobile/lib/features/home/presentation/income_expense_chart.dart)

## R11. Kiến trúc Flutter, màn hình và bộ nhớ đệm — Cao

**Vị trí** — Chương 3, mục 3.6.1–3.6.3 và Hình 3.9, tr. 50–52.

**Hiện trạng và vấn đề.** Bản cũ chỉ dẫn `src/mobile/ourbudget/`, ghi tầng mạng dùng gói `http` và giao dịch lưu vào Repository mô phỏng. Mục Cá nhân còn ghi nút trợ giúp/phản hồi báo chưa khả dụng. Báo cáo chưa có cache danh mục/ví, đồng bộ số dư, chuông thông báo và thời gian tương đối.

**Đề xuất.** Dùng các đoạn sau để thay phần hiện thực hóa, thay Hình 3.9 bằng sơ đồ A và bổ sung sơ đồ F. Phân biệt mã demo với đường khởi chạy chính khi thuyết trình.

> Dự án Flutter nằm tại `src/mobile/`. Tệp `lib/main.dart` nạp màn hình khởi động và khởi tạo Supabase SDK. Giao diện chính thiết lập cổng khôi phục phiên, sau đó mở màn hình xác thực hoặc khung điều hướng phù hợp. Mã nguồn tổ chức theo tính năng trong `features/`, sử dụng `AuthController` và `LedgerViewModel` để điều phối trạng thái với Provider. Tầng mạng hiện dùng `HttpClient` của `dart:io` để gọi API. Đường chạy chính sử dụng `HttpTransactionRepository` cho giao dịch, ngân sách, lịch sử và dữ liệu Trang chủ. Repository mô phỏng tồn tại để phục vụ luồng demo và kiểm thử.
>
> Khung điều hướng gồm Trang chủ, Lịch sử, Ngân sách và Cá nhân, cùng nút ghi giao dịch ở giữa. Biểu mẫu có ba loại Thu nhập, Chi tiêu và Chuyển ví, các lựa chọn danh mục nhanh lấy từ danh sách thực tế. Quản lý ví trình bày tên, loại và số tiền ở các dòng riêng. Ở màn Cá nhân, người dùng chỉnh sửa qua Thông tin tài khoản. Màn Trợ giúp và phản hồi hiển thị mục Trợ giúp và mở biểu mẫu phản hồi trong trình duyệt. Màn Giới thiệu ứng dụng trình bày biểu trưng, mô tả và thông tin sinh viên thực hiện.
>
> Danh mục thu, danh mục chi, ví và loại ví sử dụng ảnh chụp dữ liệu lưu qua Flutter Secure Storage. Khóa bộ nhớ đệm phân theo địa chỉ API, tài khoản và loại dữ liệu. Ứng dụng hiển thị dữ liệu đang có trước, sau đó đối chiếu số lượng và phiên bản qua `sync=summary`. Ảnh chụp mới được tải qua `sync=snapshot` khi hai bên có sai khác hoặc chưa có cache. Phiên bản được tính từ nội dung dữ liệu nên có thể phát hiện việc đổi tên hay đổi số dư dù số phần tử giữ nguyên. Lượt đọc danh mục và loại ví có thể dùng kết quả vừa kiểm tra trong 30 giây, còn danh sách ví đối chiếu lại số dư khi mở. Các lần đọc đồng thời của cùng tài nguyên dùng chung lượt đồng bộ. Khi có lỗi mạng, ứng dụng giữ dữ liệu lần đọc thành công trước. Cache ví và loại ví được xóa khi đăng xuất. Thao tác tài chính vẫn phải gửi tới máy chủ.
>
> Màn hình chuông thông báo đọc trang đầu của lịch sử theo thời điểm ghi nhận giao dịch. Ứng dụng lưu bản sao riêng theo tài khoản và dùng `created_at` để hiển thị thời gian tương đối, với thời điểm phát sinh làm dự phòng nếu thiếu dữ liệu. Trong vòng đời màn hình và khi ứng dụng đang hoạt động, bộ định thời 30 giây tính lại nhãn thời gian trên thiết bị. Mở màn hình và thao tác làm mới có thể gọi API. Phiên bản hiện tại trình bày thông báo trong ứng dụng từ dữ liệu giao dịch.

**Minh chứng và hình bảng.** [Điểm khởi chạy](../../mobile/lib/main.dart) · [Ứng dụng chính](../../mobile/lib/app/ourbudget_app.dart) · [ApiClient](../../mobile/lib/core/network/api_client.dart) · [CategoryCache](../../mobile/lib/features/categories/data/category_cache.dart) · [Trang thông báo](../../mobile/lib/features/profile/presentation/transaction_notifications_page.dart) · [Trang hỗ trợ và giới thiệu](../../mobile/lib/features/profile/presentation/profile_info_pages.dart)

## R12. Phương pháp và kết quả kiểm thử — Nghiêm trọng

**Vị trí** — Chương 3, mục 3.7.1–3.7.2, tr. 53.

**Hiện trạng và vấn đề.** Báo cáo trình bày ca Supabase trực tuyến, Android và luồng xác thực như đã nghiệm thu. Không có biên bản cùng phiên bản đủ để xác minh toàn bộ các tuyên bố đó. Tiêu chí một phiên duy nhất cũng đang áp dụng chung cho hai cơ chế khác nhau. Kịch bản tích hợp sức khỏe Android vẫn có chữ MySQL trong tên, dù phép kiểm tra gọi `/health` và đối chiếu phản hồi API. Kịch bản tích hợp đăng nhập Android dùng `FakeAuth`.

**Đề xuất.** Giữ mục 3.7 cho phương pháp và tiêu chí, chuyển bảng chứng cứ sang Chương 4. Điền kết quả thực nghiệm sau khi nhận log hoặc biên bản có thể truy vết.

> Quá trình kiểm thử gồm phân tích tĩnh Flutter, kiểm thử đơn vị và thành phần, kiểm thử tích hợp API trên PostgreSQL cục bộ và đóng gói Android. Ở phía Flutter, các ca tập trung vào định dạng dữ liệu, xác thực, điều hướng, phản hồi biểu mẫu, cập nhật bộ nhớ đệm và hành vi khi mất kết nối. Ở phía API, các ca kiểm tra quyền sở hữu, tính nhất quán của số dư, hoàn tác khi có lỗi, gửi lại yêu cầu, hai thao tác đồng thời và số liệu ngân sách, báo cáo. Kết quả được đối chiếu với kỳ vọng và gắn với môi trường đã sử dụng.
>
> Tiêu chí kiểm thử đầu cuối bao gồm đăng nhập Google, gửi và nhận thư, khôi phục mật khẩu, thao tác trên điện thoại Android thật và kết nối tới bản API được dùng để nghiệm thu. Kết quả của các ca này được lập biên bản riêng, kèm phiên bản APK và môi trường. Hiệu năng được báo cáo khi có phép đo và thông tin cấu hình có thể lặp lại.

**Minh chứng và hình bảng.** [Bảng kết quả và giới hạn kiểm chứng](REPORTS-002-PROJECT-REPORT-TABLES.md#kết-quả-kiểm-thử--mục-37-và-chương-4) · [Bộ kiểm thử Flutter](../../mobile/test/) · [Bộ kiểm thử PHP](../../backend/tests/) · [Kịch bản tích hợp Android](../../mobile/integration_test/)

## R13. Kết quả nghiên cứu và phân phối APK — Nghiêm trọng

**Vị trí** — Chương 4, tr. 54.

**Hiện trạng và vấn đề.** Chương 4 chỉ có hướng dẫn mẫu viết kết quả. Báo cáo thiếu ảnh bản chạy, bảng nghiệm thu và thông tin APK. Mã Gradle hiện lấy cấu hình ký debug cho build type release. Vì vậy build ra tệp release chưa đủ chứng minh phát hành chính thức.

**Đề xuất.** Thay toàn bộ nội dung mẫu bằng các mục 4.1–4.3 sau. Chèn ảnh theo danh sách và bảng kiểm thử đã chuẩn bị.

> **4.1. Kết quả hiện thực hóa.** Đồ án xây dựng ứng dụng OurBudget trên Android và API quản lý tài chính cá nhân. Các chức năng hiện thực gồm xác thực, quản lý hồ sơ, ví và danh mục, ghi thu/chi/chuyển ví, tra cứu lịch sử, quản lý ngân sách tháng và xem báo cáo thống kê. Ứng dụng bổ sung thông báo giao dịch trong giao diện, hỗ trợ phản hồi và lưu cục bộ một phần dữ liệu để hiển thị khi mạng gián đoạn.
>
> **4.2. Kết quả kiểm thử.** Nhật ký kiểm thử ghi nhận Flutter phân tích tĩnh đạt và 45 ca kiểm thử tự động đạt. Kiểm thử tích hợp API trên PostgreSQL cục bộ có 26 nhận định đạt. Trong ca hai yêu cầu ghi cùng ví, cả hai cùng chờ khóa, sau đó chỉ một yêu cầu thành công khi số dư chỉ đủ cho một khoản chi. Kết quả này đánh giá luồng đã kiểm thử trong môi trường cục bộ. Việc nghiệm thu trên thiết bị thật và với Supabase trực tuyến cần có minh chứng của bản bàn giao.
>
> **4.3. Đóng gói và cài đặt.** Gradle đã tạo `app-debug.apk` cho kiểm thử Android. Bản kiểm thử qua mạng cục bộ cấu hình địa chỉ API bằng `API_BASE_URL`. Bản release yêu cầu địa chỉ HTTPS của API PHP và cấu hình Supabase tương ứng. Quá trình phát hành chính thức cần cấu hình khóa ký phù hợp và kiểm tra cài đặt trên thiết bị đích trước khi phân phối.

**Minh chứng và hình bảng.** [Kết quả kiểm thử](REPORTS-002-PROJECT-REPORT-TABLES.md#kết-quả-kiểm-thử--mục-37-và-chương-4) · [Danh sách ảnh cần chụp](REPORTS-002-PROJECT-REPORT-TABLES.md#danh-sách-ảnh-cần-chụp-cho-chương-4) · [Hướng dẫn build debug](../guides/GUIDES-006-ANDROID-DEBUG-BUILD.md) · [Cài APK](../guides/GUIDES-006-ANDROID-DEBUG-BUILD.md) · [Cấu hình ký và kiểm tra URL Android](../../mobile/android/app/build.gradle.kts)

## R14. Kết luận, hướng phát triển và biên tập — Thấp

**Vị trí** — Chương 5, tr. 55, Mục lục tr. 7–9, danh mục bảng và hình tr. 10–11.

**Hiện trạng và vấn đề.** Chương 5 còn chỉ dẫn mẫu. Một số mục có sai khác thuật ngữ Postgre/PostgreSQL, kết quả dự kiến/đã thực hiện, và lỗi tiêu đề “Xử lý trạng ngân sách”. Hình thay thế sẽ làm đổi số trang và thứ tự dẫn chiếu.

**Đề xuất.** Thay Chương 5 bằng nội dung sau. Đổi tên mục 3.5.4 thành “Xử lý trạng thái ngân sách và tổng hợp số liệu báo cáo”. Sau khi chèn bảng và hình, cập nhật mục lục, danh mục hình bảng, chú thích và số trang trong Word rồi xuất lại PDF.

> **5.1. Kết luận.** Đồ án đã xây dựng ứng dụng OurBudget để ghi chép và theo dõi tài chính cá nhân trên Android. Kết quả kết hợp Flutter, PHP, Supabase Auth và PostgreSQL trong một hệ thống có quản lý tài khoản, ví, danh mục, giao dịch, ngân sách và báo cáo. Giao tác PostgreSQL bảo toàn số dư khi ghi, còn bộ nhớ đệm trên thiết bị hỗ trợ hiển thị dữ liệu đã đọc.
>
> **5.2. Hướng phát triển.** Có thể mở rộng chức năng quản lý giao dịch bằng cơ chế sửa và xóa có kiểm soát, hỗ trợ các kỳ ngân sách linh hoạt trong giao diện và hoàn thiện nội dung trợ giúp. Trước khi phân phối chính thức, cần bổ sung kết quả nghiệm thu đầu cuối trên thiết bị Android, đánh giá hiệu năng có số liệu và kiểm tra cấu hình phát hành.

**Minh chứng và hình bảng.** Chương này dẫn lại kết quả Chương 4 và các giới hạn trong bảng mức hiện thực. [Bảng yêu cầu](REPORTS-002-PROJECT-REPORT-TABLES.md#yêu-cầu-chức-năng--mục-312) · [Bảng kiểm chứng](REPORTS-002-PROJECT-REPORT-TABLES.md#kết-quả-kiểm-thử--mục-37-và-chương-4)

## Các điểm cần xác nhận để chốt bản nộp

- Xác nhận bản Word 2.2 PostgreSQL là bản chính thức và cho biết yêu cầu của giảng viên về việc nộp kèm bản MySQL, tệp PowerDesigner hoặc thay đổi mẫu Chương 4–5.
- Chốt commit hoặc phiên bản dùng khi bảo vệ, APK tương ứng và địa chỉ API HTTPS công khai nếu có. Cung cấp xác nhận cấu hình khóa ký phát hành khi có bản phân phối chính thức.
- Cung cấp biên bản hoặc log kiểm thử Android thật và Supabase trực tuyến, đặc biệt Google OAuth, gửi thư, đặt lại/đổi mật khẩu, liên kết tài khoản và đăng xuất. Ghi rõ ca nào dùng trình giả lập hoặc dữ liệu giả lập.
- Xác nhận ảnh bản chạy nào được phép dùng. Chốt phiên bản Figma nếu muốn giữ hình thiết kế và đối chiếu trực tiếp với bản Android. Tài liệu kỹ thuật hiện chỉ cung cấp dấu vết nguyên mẫu trong kho.
- Xác nhận cách đặt mã cho các use-case bổ sung nếu trường yêu cầu đăng ký ID chính thức. Bản đề xuất hiện giữ mã của đặc tả gốc và chỉ thêm tên cho luồng mới.
- Bổ sung phép đo có cấu hình và dữ liệu cụ thể nếu báo cáo cần nhận định định lượng về tốc độ tải, số lần gọi API hoặc khả năng chịu tải. Chưa có dữ liệu định lượng đủ để đưa những tuyên bố này vào kết quả.
