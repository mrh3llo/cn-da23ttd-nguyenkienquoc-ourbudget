# Thư mục `backend`

API PHP của OurBudget. Yêu cầu HTTP vào `public/index.php`, đi qua lớp xác thực rồi đến dịch vụ nghiệp vụ sử dụng PostgreSQL. Flutter dùng Supabase Auth cho phiên hiện hành. Backend còn duy trì một luồng xác thực PHP tương thích và tiến trình gửi thư riêng.

Tài liệu phản ánh cây thư mục đang có trên máy tại thời điểm rà soát. Tổng cộng có 127 mục tệp và 97 mục thư mục, gồm cả hai thư mục gốc và các mục mô tả theo nhóm. Phần backend có 30 tệp trong 21 mục thư mục. Phần mobile có 97 tệp trong 76 mục thư mục. Các tệp riêng lẻ dưới thư mục thư viện cài đặt, cache, đầu ra build, log và dữ liệu chạy riêng của máy nằm ngoài số đếm tệp.

**`.env`**: Cấu hình riêng của máy. Chứa các biến kết nối PostgreSQL và Supabase. `bootstrap.php` đọc tệp rồi dùng các khóa được `Environment.php` ánh xạ. Các giá trị chỉ dùng trong môi trường backend.

**`.env.example`**: Mẫu tên biến và giá trị mẫu để chuẩn bị `.env`, gồm kết nối PostgreSQL, chế độ TLS và cấu hình Supabase. Trình nạp chỉ ánh xạ các biến nằm trong quy tắc của `Environment.php`.

**`.htaccess`**: Cấu hình Apache từ chối truy cập mặc định vào gốc backend, hỗ trợ giữ mã nguồn và cấu hình ngoài điểm vào công khai `public/`.

**`composer.json`**: Khai báo dự án PHP và các phụ thuộc. Cấu hình yêu cầu nhánh PHP 8 từ 8.2, PDO với PostgreSQL, Firebase PHP-JWT và PHPMailer.

**`composer.lock`**: Tệp khóa do Composer tạo. Ghi phiên bản đã phân giải, nguồn tải, các ràng buộc nền tảng và metadata của hai thư viện để tái tạo `vendor/`.

**`router.php`**: Điểm vào cho máy chủ PHP tích hợp khi phát triển. Chuyển yêu cầu cho `public/index.php` thay vì để máy chủ phục vụ trực tiếp tệp trong thư mục dự án.

## Thư mục `bin`

**`mail-worker.php`**: Công cụ dòng lệnh tải cấu hình và mở kết nối PDO, lấy từng mục đến hạn từ `MailQueue` rồi gửi qua `deliverMail`. Chạy một lô giới hạn hoặc một mục với `--once` để tích hợp tác vụ định kỳ.

**`smtp-test.php`**: Công cụ chẩn đoán SMTP. Nhận địa chỉ người nhận trên dòng lệnh, gửi một thư thử qua `Mailer.php` và trả kết quả theo nhóm lỗi kết nối, xác thực hoặc gửi thư.

## Thư mục `config`

**`example.php`**: Cấu hình mặc định của ứng dụng, gồm đường dẫn dữ liệu vận hành, PostgreSQL, Supabase, Google và phương thức gửi thư. `config()` trong `bootstrap.php` tải tệp này trước các lớp ghi đè.

**`local.php`**: Cấu hình riêng của bản cài hiện tại, ghi đè phương thức gửi thư, địa chỉ gửi và các tham số SMTP mặc định. `bootstrap.php` chỉ nạp khi tệp có mặt.

## Thư mục `public`

**`.htaccess`**: Cấu hình Apache cho phép truy cập điểm vào công khai và chuyển các URL không trỏ đến tệp hiện có vào `index.php`, giữ tham số truy vấn.

**`index.php`**: Bộ điều phối HTTP cho `/api/v1`. Kiểm tra đường dẫn, phương thức, giới hạn kích thước và định dạng JSON, kết nối PostgreSQL, giới hạn tần suất và phiên người dùng. Gọi `AuthService` hoặc `FinanceDirectory` để xử lý hồ sơ, ví, danh mục, giao dịch, ngân sách và báo cáo. `Http` chuẩn hóa phản hồi thành công và lỗi.

## Thư mục `src`

**`ApiError.php`**: Lớp ngoại lệ nghiệp vụ mang mã HTTP, mã lỗi, thông báo và lỗi theo trường nhập. Bộ định tuyến chuyển các thuộc tính này thành phản hồi JSON.

**`AuthService.php`**: Xử lý xác thực và hồ sơ phía PHP. Luồng tương thích quản lý phiên nội bộ, xác minh email, khôi phục mật khẩu, liên kết Google và sự kiện email. Với access token Supabase, lớp gọi `SupabaseIdentity`, kiểm tra trạng thái xác minh email rồi ánh xạ UUID sang `users_id`. Bộ giới hạn tần suất của lớp khóa bản ghi tệp khi cập nhật bộ đếm.

**`bootstrap.php`**: Nạp autoloader và các lớp nền, khởi tạo múi giờ, hợp nhất cấu hình và tạo PDO PostgreSQL với chế độ TLS đã cấu hình. Hàm ghi log đưa thông tin chẩn đoán backend vào thư mục log của dự án khi khả dụng.

**`Environment.php`**: Phân tích tệp biến môi trường dạng văn bản, kiểm tra dòng sai và khóa trùng. Hàm ánh xạ cấu hình ưu tiên biến tiến trình trước giá trị tệp, sau đó dùng mặc định đã nạp.

**`FinanceDirectory.php`**: Lớp nghiệp vụ dữ liệu tài chính theo tài khoản. Quản lý ví và thứ tự mặc định, danh mục thu/chi, danh sách và phiên bản đồng bộ, lịch sử có lọc, tổng hợp báo cáo và ngân sách. Các lệnh ghi giao dịch khóa ví, kiểm tra số dư, cập nhật PostgreSQL trong một giao tác và xử lý phát lại qua khóa chống ghi lặp.

**`GoogleIdentity.php`**: Bộ xác minh ID token Google cho các điểm cuối PHP tương thích. Dùng Firebase PHP-JWT, bộ khóa xác minh và các trường như đối tượng nhận, đơn vị phát hành, định danh và thời hạn. Có thể truyền bộ chứng thư thử cho kiểm thử.

**`Http.php`**: Tạo dữ liệu phản hồi thành công hoặc lỗi và gửi JSON qua HTTP. Đặt mã trạng thái, mã truy vết và chính sách không lưu phản hồi vào cache HTTP.

**`Mailer.php`**: Chuyển một mục hàng đợi thành thư PHPMailer. Chọn nội dung theo sự kiện và xây dựng mã thư từ định danh sự kiện. Tùy cấu hình, gửi qua SMTP hoặc tạo tệp thư `.eml` cục bộ.

**`MailQueue.php`**: Hàng đợi thư dạng tệp JSON. Kiểm tra người nhận và hiệu lực của sự kiện trước khi gửi, khóa tệp khi ghi hoặc xử lý và cập nhật trạng thái, thời điểm thử lại. Được gọi từ dịch vụ nghiệp vụ và worker dòng lệnh.

**`SupabaseIdentity.php`**: Gọi điểm cuối người dùng của Supabase Auth qua HTTPS với access token và khóa công khai đã cấu hình. Kiểm tra và chuyển kết quả thành định danh cho `AuthService`, đồng thời ánh xạ lỗi của nhà cung cấp sang lỗi API.

## Thư mục `storage`

Dữ liệu cục bộ của backend được mô tả theo nhóm. Các thư, bản sao và bản ghi chạy có thể chứa dữ liệu riêng của môi trường.

### Thư mục `backups`

Chứa tệp SQL lưu cục bộ. Chưa xác định được lệnh tạo từng bản sao từ mã trong hai thư mục được rà soát. Lược đồ ứng dụng được quản lý riêng tại `src/supabase/`.

### Thư mục `mail`

Chứa tệp thư `.eml` của phương thức gửi qua tệp trong `Mailer.php`.

### Thư mục `runtime`

#### Thư mục `idempotency`

Vị trí tương thích cho dữ liệu chống ghi lặp dạng tệp. Dịch vụ giao dịch có nhánh đọc lại dữ liệu cũ tại đây, trong khi khóa và phản hồi của giao dịch mới được lưu trong PostgreSQL.

#### Thư mục `limits`

Dữ liệu đếm giới hạn tần suất do `AuthService` ghi và khóa khi kiểm tra yêu cầu.

#### Thư mục `queue`

Các mục hàng đợi dạng tệp do `MailQueue` duy trì, cùng trạng thái và lịch thử gửi lại.

### Thư mục `runtime-auth7final-test`

Ảnh chụp dữ liệu chạy có các nhánh `limits/` và `queue/`. Cấu trúc phù hợp với việc tách riêng cấu hình khi kiểm thử xác thực. Chưa truy vết được lệnh tạo đúng thư mục này.

### Thư mục `runtime-queue7-test`

Dữ liệu chạy có nhánh `queue/` cùng định dạng hàng đợi của backend. Chưa truy vết được lệnh tạo thư mục.

### Thư mục `runtime-report-test`

Dữ liệu chạy có nhánh `limits/` và `queue/`, cùng cấu trúc thư mục vận hành có thể đổi qua cấu hình. Chưa truy vết được lệnh tạo thư mục.

### Thư mục `standard-auth`

Dữ liệu chạy cục bộ có `limits/` và `queue/`, cùng cấu trúc đầu ra của backend. Chưa xác định được kịch bản tạo đúng bản sao này.

### Thư mục `standard-http`

Dữ liệu chạy cục bộ có `limits/` và `queue/`. Chưa xác định được kịch bản tạo đúng bản sao này.

### Thư mục `standard-queue`

Dữ liệu chạy cục bộ có `queue/`. Chưa xác định được kịch bản tạo đúng bản sao này.

## Thư mục `tests`

**`auth-http.php`**: Kiểm thử tích hợp HTTP của xác thực PHP với CSDL thử. Gửi yêu cầu đăng ký, xác thực, đọc hồ sơ và xử lý mã qua hàng đợi thử để kiểm tra trạng thái HTTP và cách ly người dùng.

**`auth.php`**: Kiểm thử xác thực PHP và bộ xác minh Google với dữ liệu thử. Bao phủ băm mật khẩu/phiên, xác minh email, đổi hồ sơ, đặt lại mật khẩu, đăng xuất, liên kết Google và giới hạn tần suất.

**`budget-spending-test.php`**: Kiểm thử tích hợp truy vấn ngân sách trên PostgreSQL thử. Kiểm tra số đã chi theo kỳ và danh mục, phân trang, thứ tự, bỏ chuyển ví khỏi tổng chi và tách dữ liệu theo tài khoản.

**`environment.php`**: Kiểm thử đọc biến môi trường, ưu tiên ghi đè, giữ nguyên ký tự trong giá trị và từ chối tệp hoặc cấu hình kết nối sai định dạng.

**`http.php`**: Kiểm thử giao thức của backend. Gọi điểm cuối, kiểm tra phản hồi JSON, mã truy vết, chính sách cache và lỗi kết nối đã được rút gọn. So sánh kết quả tuần tự hóa với fixture dùng chung.

**`transactions-test.php`**: Kiểm thử API tài chính trên PostgreSQL thử và HTTP cục bộ. Bao phủ danh sách ví, đồng bộ, giao dịch thu/chi/chuyển, tài khoản riêng biệt, thiếu số dư, phát lại, hoàn tác, ngân sách và báo cáo. Có ca đồng thời khi khai báo thêm máy chủ thử thứ hai.

**`wallet-category-rules-test.php`**: Kiểm tra danh sách phương thức quản lý ví/danh mục và hai phép tính mô phỏng về điều chỉnh số dư đầu kỳ và chuẩn hóa ưu tiên ví. Ca này kiểm tra quy tắc bằng dữ liệu mẫu, còn các thao tác thật nằm trong bài tích hợp.

### Thư mục `fixtures`

**`http-fixtures.json`**: Dữ liệu kiểm thử dùng chung giữa PHP và Flutter. Cung cấp mẫu phản hồi và dữ liệu biên về mã lỗi, số tiền và thời gian để phát hiện sai lệch hợp đồng hai phía.

## Thư mục `vendor`

Thư viện bên thứ ba do Composer cài theo `composer.lock`. Nhóm này được tham chiếu bằng `vendor/autoload.php` khi backend khởi động. Thư mục có metadata và bộ nạp Composer, thư viện JWT trong `firebase/`, PHPMailer trong `phpmailer/` và trình khởi chạy phụ thuộc trong `bin/`. Các bản sao thư viện được phân loại theo gói.

# Thư mục `mobile`

Dự án Flutter cho Android. Android mở Activity, Flutter khởi tạo Supabase và khôi phục phiên. Khi đã đăng nhập, các màn hình nghiệp vụ dùng Provider, repository và API PHP để tải hoặc ghi dữ liệu.

**`.flutter-plugins-dependencies`**: Metadata do Flutter tạo từ phụ thuộc đã phân giải. Chứa đồ thị plugin và các triển khai theo nền tảng để công cụ build sắp xếp plugin cần đăng ký.

**`.gitignore`**: Quy tắc loại tệp IDE, cache, kết quả build, log và dữ liệu ký hiệu gỡ lỗi ra khỏi Git.

**`.metadata`**: Metadata Flutter ghi loại dự án, kênh SDK và thông tin di trú của gốc dự án/Android. Cấu hình đánh dấu `lib/main.dart` là tệp cần giữ ngoài việc ghi đè của công cụ di trú.

**`analysis_options.yaml`**: Cấu hình bộ phân tích Dart. Kế thừa `flutter_lints` và bỏ qua đầu ra build và cây Android khi phân tích Dart.

**`ourbudget.iml`**: Metadata mô-đun do Android Studio/IntelliJ quản lý, mô tả thư mục nguồn và các tùy chọn chỉ mục trong IDE.

**`pubspec.lock`**: Tệp khóa do Pub tạo. Chốt các phiên bản, nguồn và kiểm tra toàn vẹn của phụ thuộc trực tiếp và gián tiếp.

**`pubspec.yaml`**: Khai báo tên ứng dụng, phiên bản, Dart SDK, thư viện chạy/kiểm thử, wordmark và phông Inter được đóng gói. Widget truy cập tài nguyên qua đường dẫn đã khai báo ở đây.

## Thư mục `.dart_tool`

Cache và metadata do Dart/Flutter tạo khi phân giải gói, chạy hook và biên dịch. Chứa cấu hình đường dẫn gói, đầu ra tạm và dấu trạng thái dùng cho các lượt build tiếp theo.

## Thư mục `.idea`

Cấu hình cục bộ của Android Studio/IntelliJ. Các tệp bên dưới phục vụ IDE.

**`.gitignore`**: Các mục loại trừ riêng của IDE, gồm vùng làm việc và nơi lưu thay đổi tạm.

**`modules.xml`**: Danh sách mô-đun dự án IDE, liên kết đến tệp `.iml`.

**`workspace.xml`**: Trạng thái vùng làm việc cục bộ như danh sách thay đổi, trình soạn thảo, cách hiển thị cây dự án và tác vụ.

### Thư mục `caches`

**`deviceStreaming.xml`**: XML của thành phần Device Streaming do IDE quản lý. Vai trò đã xác định ở mức metadata, chưa xác minh cách IDE sử dụng từng trường.

### Thư mục `libraries`

**`Dart_SDK.xml`**: Mô tả thư viện Dart SDK để IDE nhận diện và lập chỉ mục nguồn SDK.

**`KotlinJavaRuntime.xml`**: Mô tả thư viện runtime Kotlin/JVM được IDE gắn với cấu hình dự án.

### Thư mục `runConfigurations`

**`main_dart.xml`**: Cấu hình Run của IDE cho điểm vào `main.dart`.

## Thư mục `android`

**`.gitignore`**: Quy tắc Git cho phần Android, loại cache, tệp do Flutter sinh, cấu hình SDK trên máy và vật liệu ký ứng dụng khỏi kho.

**`build.gradle.kts`**: Cấu hình Gradle ở cấp dự án. Dùng kho Google và Maven Central, chuyển đầu ra build về `mobile/build/`, thiết lập phụ thuộc cấu hình mô-đun và khai báo tác vụ dọn dẹp.

**`gradle.properties`**: Tùy chọn Gradle và Kotlin, gồm giới hạn bộ nhớ JVM, số worker, AndroidX và chiến lược biên dịch Kotlin trong tiến trình Gradle.

**`gradlew`**: Script Gradle Wrapper cho hệ điều hành có shell tương thích. Tìm Java, xử lý tùy chọn JVM và gọi lớp `GradleWrapperMain` từ JAR đi kèm.

**`gradlew.bat`**: Script Wrapper dành cho Windows. Chọn Java qua biến môi trường hoặc đường dẫn hệ thống và chuyển đối số build đến cùng mô-đun Wrapper.

**`local.properties`**: Cấu hình của máy build. Ghi đường dẫn Android SDK và Flutter SDK cùng một số thông số Flutter của lần build hiện tại. `settings.gradle.kts` đọc mục Flutter SDK ở đây.

**`ourbudget_android.iml`**: Metadata Android Studio/IntelliJ cho mô-đun Android và cấu hình facet. Phục vụ IDE, còn cấu hình build thực nằm trong Gradle.

**`settings.gradle.kts`**: Nạp công cụ Gradle từ Flutter SDK, khai báo kho plugin và phiên bản plugin, đăng ký mô-đun `:app`.

### Thư mục `.gradle`

Cache theo dự án do Gradle tạo, gồm lịch sử tác vụ, trạng thái đầu ra và tệp khóa. Gradle quản lý nội dung ở các lần build.

### Thư mục `.kotlin`

Dữ liệu phiên công cụ Kotlin. Nhánh `sessions/` đang có trong cây cục bộ và không có tệp ở thời điểm kiểm tra.

### Thư mục `app`

**`build.gradle.kts`**: Cấu hình mô-đun APK. Khai báo định danh ứng dụng, SDK và phiên bản lấy từ Flutter, mức tương thích Java/JVM và cấu hình ký. Tác vụ kiểm tra bản release yêu cầu URL HTTPS của backend PHP và kiểm tra các tham số Supabase truyền lúc build. Build type release đang dùng cấu hình ký debug trong tệp này.

**`local.properties`**: Tệp cục bộ chứa chỉ dẫn đường dẫn Android SDK. Chưa thấy đoạn Gradle trong kho đọc riêng bản đặt ở `app/`; điểm đọc rõ ràng là `android/local.properties`.

#### Thư mục `src`

##### Thư mục `debug`

**`AndroidManifest.xml`**: Manifest bổ sung cho bản debug, khai báo Internet và tham chiếu cấu hình mạng debug bên dưới.

###### Thư mục `res`

- **Thư mục `xml`**

  **`network_security_config.xml`**: Tài nguyên chỉ thuộc source set debug. Cho phép kết nối HTTP không mã hóa khi thử nghiệm với máy chủ cục bộ hoặc qua LAN.

##### Thư mục `main`

**`AndroidManifest.xml`**: Manifest Android chính. Khai báo quyền Internet/trạng thái mạng, biểu tượng, `MainActivity`, theme lúc vào ứng dụng, theme sau khởi động và bộ lọc intent nhận liên kết quay về từ Supabase Auth. Flutter embedding và plugin xử lý vòng đời giao diện và liên kết.

###### Thư mục `java`

- **Thư mục `com`**
  - **Thư mục `ourbudget`**
    - **Thư mục `ourbudget`**

      **`MainActivity.java`**: Activity Android chính, kế thừa `FlutterActivity`. Mở Flutter engine theo cấu hình manifest và dùng hành vi mặc định của Flutter embedding.

- **Thư mục `io`**
  - **Thư mục `flutter`**
    - **Thư mục `plugins`**

      **`GeneratedPluginRegistrant.java`**: Mã Flutter sinh tự động để đăng ký plugin Android với engine. Bản hiện có đăng ký các plugin như app links, lưu trữ bảo mật, kiểm thử tích hợp và mở URL.

###### Thư mục `res`

- **Thư mục `drawable`**

  **`launch_background.xml`**: Tài nguyên nền cửa sổ khởi động mặc định. Lớp đang hoạt động là màu trắng. Bitmap minh họa vị trí logo hiện nằm trong phần chú thích.

- **Thư mục `drawable-v21`**

  **`launch_background.xml`**: Biến thể cho Android API 21 trở lên. Lấy nền từ thuộc tính màu của theme Android đang áp dụng. Mục bitmap logo nằm trong phần chú thích.

- **Thư mục `drawable-xxxhdpi`**

  **`ic_launcher_foreground.png`**: Tài nguyên 432 × 432 px do script thương hiệu xuất. Đóng vai trò lớp trước của adaptive icon, được XML trong `mipmap-anydpi-v26/` tham chiếu.

- **Thư mục `mipmap-anydpi-v26`**

  **`ic_launcher.xml`**: Adaptive icon trên Android API 26 trở lên, ghép nền trắng và lớp trước từ `ic_launcher_foreground`. Manifest tham chiếu tên tài nguyên này cho launcher.

- **Thư mục `mipmap-hdpi`**

  **`ic_launcher.png`**: Biểu tượng launcher raster 72 × 72 px cho mật độ hdpi.

- **Thư mục `mipmap-mdpi`**

  **`ic_launcher.png`**: Biểu tượng launcher raster 48 × 48 px cho mật độ mdpi.

- **Thư mục `mipmap-xhdpi`**

  **`ic_launcher.png`**: Biểu tượng launcher raster 96 × 96 px cho mật độ xhdpi.

- **Thư mục `mipmap-xxhdpi`**

  **`ic_launcher.png`**: Biểu tượng launcher raster 144 × 144 px cho mật độ xxhdpi.

- **Thư mục `mipmap-xxxhdpi`**

  **`ic_launcher.png`**: Biểu tượng launcher raster 192 × 192 px cho mật độ xxxhdpi.

- **Thư mục `values`**

  **`styles.xml`**: Định nghĩa `LaunchTheme` và `NormalTheme` Android ở chế độ sáng. Theme lúc mở Activity dùng `launch_background`, còn theme tiếp theo dùng nền mặc định của Android.

- **Thư mục `values-night`**

  **`styles.xml`**: Biến thể Android chế độ tối. Dùng họ theme `Theme.Black.NoTitleBar` cho cả hai giai đoạn và liên kết nền khởi động với `launch_background`.

##### Thư mục `profile`

**`AndroidManifest.xml`**: Manifest bổ sung cho chế độ profile. Khai báo quyền Internet để công cụ Flutter có thể trao đổi khi đo hoặc kiểm thử.

### Thư mục `gradle`

#### Thư mục `wrapper`

**`gradle-wrapper.jar`**: Thành phần nhị phân của Gradle Wrapper. Chứa điểm vào `GradleWrapperMain` do hai script Wrapper gọi để khởi động Gradle.

**`gradle-wrapper.properties`**: Chỉ định bản phân phối Gradle và vị trí cache lưu bản tải xuống của Wrapper.

## Thư mục `assets`

### Thư mục `fonts`

**`Inter.ttf`**: Tài nguyên phông Inter dạng TrueType biến thiên, được `pubspec.yaml` đóng gói và `app_theme.dart` đặt làm phông của ứng dụng.

**`OFL.txt`**: Văn bản giấy phép SIL Open Font License 1.1 đi kèm phông Inter.

### Thư mục `icons`

**`our-budget-icon.png`**: Ảnh vuông 1024 × 1024 px của dấu hiệu thương hiệu. Là tệp xuất độ phân giải cao từ công cụ thương hiệu. Các tài nguyên launcher Android được xuất riêng theo mật độ.

**`our-budget-icon.svg`**: Bản vector của dấu hiệu thương hiệu, tạo từ các vòng tròn của script xuất ảnh.

**`our-budget-wordmark.png`**: Ảnh wordmark 204 × 48 px dùng trong màn xác thực, splash Flutter và màn giới thiệu.

**`our-budget-wordmark.svg`**: Tài nguyên vector đầu vào cho chữ và biểu tượng OurBudget. Công cụ thương hiệu raster hóa tệp này thành PNG để Flutter dùng.

#### Thư mục `4.0x`

**`our-budget-wordmark.png`**: Biến thể 816 × 192 px của wordmark. Hệ thống tài nguyên Flutter chọn tệp tương ứng theo mật độ thiết bị.

## Thư mục `build`

Đầu ra Flutter và Gradle có thể tạo lại, gồm APK, nội dung đóng gói, file trung gian Android, cache kiểm thử và sản phẩm biên dịch của plugin. Tài liệu ghi vai trò của thư mục, không kiểm kê từng tệp do build sinh.

## Thư mục `integration_test`

**`auth_flow_test.dart`**: Ca tích hợp Flutter cho cổng đăng nhập. Bơm `OurBudgetApp` với `FakeAuth` rồi kiểm tra chuyển sang khu vực có phiên. Dùng đối tượng xác thực giả ngay cả khi chạy trên Android.

**`backend_connection_test.dart`**: Ca tích hợp gọi `/api/v1/health` từ địa chỉ API đã cấu hình và kiểm tra kết nối, cấu trúc phản hồi và ánh xạ lỗi. Tên ca còn từ MySQL, trong khi phép kiểm thử đọc phản hồi health hiện hành của PHP.

## Thư mục `lib`

**`main.dart`**: Điểm khởi chạy Flutter. Khởi tạo binding và Supabase Auth theo PKCE, gắn bộ lưu phiên bảo mật và hiển thị `LaunchSplash` trong lúc nạp. Khi sẵn sàng, chuyển sang `OurBudgetApp`; khi khởi tạo lỗi, đưa ra thao tác thử lại.

### Thư mục `app`

**`demo_app.dart`**: Ứng dụng demo có công tắc phiên và repository tài chính mô phỏng. Tạo `LedgerViewModel` riêng khi mở phiên demo, lắp ghép các trang chính để thử giao diện và phục vụ kiểm thử.

**`launch_splash.dart`**: Splash ở tầng Flutter. Hiển thị wordmark giữa nền `Scaffold` của theme (`#F8FAFC`), với hiệu ứng xuất hiện và nổi nhẹ. Có nhãn hỗ trợ trình đọc màn hình và xử lý tùy chọn giảm chuyển động. Cửa sổ trước khung Flutter đầu tiên do manifest, `LaunchTheme` và hai tệp `launch_background.xml` của Android quyết định. Nhánh Android ban đêm dùng theme nền đen, là vị trí liên quan khi kiểm tra hiện tượng khung đen xuất hiện trước wordmark.

**`ourbudget_app.dart`**: Ghép theme, Provider và cổng phiên. Điều hướng giữa đang khôi phục, xác thực, lỗi phiên và vùng đã đăng nhập. Vùng đã đăng nhập tạo `LedgerViewModel` với `HttpTransactionRepository` và khung điều hướng. Chế độ demo dùng nhánh riêng.

### Thư mục `core`

#### Thư mục `config`

**`api_config.dart`**: Đọc địa chỉ gốc của backend từ cấu hình build, kiểm tra dạng URI HTTP(S) và ghép đường dẫn `/api/v1` với tài nguyên cần gọi.

#### Thư mục `format`

**`finance_format.dart`**: Chuyển chuỗi tiền VND thành `BigInt`, định dạng dấu và hàng nghìn, giải mã ISO 8601 có độ lệch múi giờ và chuyển thời điểm về `Asia/Ho_Chi_Minh`. Cung cấp hàm hiển thị và mã hóa ngày giờ cho giao diện/API.

#### Thư mục `network`

**`api_client.dart`**: Gửi HTTP bất đồng bộ bằng `HttpClient` và giải mã JSON. Đính kèm Bearer token, gửi tiêu đề bổ sung khi cần, đọc phản hồi theo đối tượng, danh sách hoặc trang và chuyển lỗi thành `ApiException`. Thông báo phiên hết hạn qua callback ở lớp xác thực.

**`api_failure.dart`**: Enum ánh xạ các mã HTTP phổ biến sang thông báo tiếng Việt cho phiên hết hạn, thiếu tài nguyên, xung đột hoặc dữ liệu sai. Các mã còn lại dùng thông báo lỗi chung.

### Thư mục `design_system`

**`app_theme.dart`**: Khai báo màu, khoảng cách, bo góc và định dạng chữ số dùng chung. Ghép chúng cùng phông Inter vào theme Material 3 cho màn hình, thẻ, thanh tiêu đề và biểu mẫu.

### Thư mục `features`

#### Thư mục `auth`

##### Thư mục `data`

**`auth_repository.dart`**: Định nghĩa giao diện `AuthGateway`, ánh xạ sự kiện và hồ sơ từ Supabase Auth, thực hiện đăng ký, đăng nhập, OAuth Google, xác minh, cập nhật hồ sơ và mật khẩu. Lớp lưu trữ cùng tệp đọc và ghi phiên qua Flutter Secure Storage.

##### Thư mục `presentation`

**`auth_controller.dart`**: Quản lý phiên, trạng thái bận, lỗi và thông báo bằng `ChangeNotifier`. Kết nối repository với UI, cung cấp access token cho API, lắng nghe hết hạn/khôi phục và gắn cache theo phiên người dùng.

**`auth_page.dart`**: Giao diện đăng nhập, đăng ký, quên và đặt lại mật khẩu. Dùng `PasswordInput` cho trường mật khẩu, kiểm tra xác nhận đăng ký và gọi `AuthController` khi gửi biểu mẫu.

#### Thư mục `budgets`

##### Thư mục `presentation`

**`budgets_page.dart`**: Hiển thị danh sách và mức sử dụng ngân sách từ `LedgerViewModel`. Hỗ trợ làm mới, thêm hạn mức tháng hiện tại theo danh mục chi hoặc tổng chi và xác nhận xóa. Biểu mẫu dùng danh sách danh mục chi từ repository.

#### Thư mục `categories`

##### Thư mục `data`

**`category_cache.dart`**: Lưu ảnh chụp danh mục thu/chi, danh sách ví và loại ví theo bộ khóa địa chỉ API, tài khoản và loại dữ liệu. Hiển thị bản sẵn có, đối chiếu số lượng và phiên bản rồi tải lại khi cần. Gom lượt đồng bộ trùng, giữ bản hợp lệ khi mất mạng và xóa cache ví/loại ví khi đăng xuất.

#### Thư mục `finance`

##### Thư mục `presentation`

**`finance_directory_page.dart`**: Giao diện quản lý ví và danh mục, đồng thời có chế độ chọn danh mục để trả về biểu mẫu giao dịch. Dùng cache khi đọc và API PHP khi thêm, sửa, xóa/ngừng dùng hoặc đặt ví mặc định. Màn ví tách tên, loại và số tiền thành các dòng riêng.

#### Thư mục `home`

##### Thư mục `presentation`

**`home_page.dart`**: Hiển thị số dư tổng, ngân sách nổi bật khi có, biểu đồ và giao dịch gần đây. Đọc `LedgerViewModel`, hỗ trợ kéo để làm mới và chuyển đến Lịch sử hoặc Ngân sách.

**`income_expense_chart.dart`**: Gom khoản thu và chi từ ledger theo ngày, tháng hoặc năm theo giờ Việt Nam. Loại giao dịch chuyển ví khỏi tổng thu chi và dựng cột từ cùng đường đáy để so sánh.

#### Thư mục `profile`

##### Thư mục `presentation`

**`change_password_page.dart`**: Biểu mẫu đổi mật khẩu với ba trường, xác nhận khớp, lỗi chung và đánh dấu trường sai. Gọi lớp xác thực để kiểm mật khẩu hiện tại trước khi cập nhật và chặn gửi trùng khi đang xử lý.

**`profile_info_pages.dart`**: Màn Trợ giúp và phản hồi cùng màn Giới thiệu. Mục phản hồi mở biểu mẫu qua trình duyệt, xử lý khi mở thất bại. Màn giới thiệu hiển thị wordmark và nội dung tĩnh.

**`profile_page.dart`**: Màn Cá nhân, ảnh đại diện, xác minh email, thao tác trên thanh tiêu đề và điều hướng tới quản lý ví, danh mục, báo cáo, trợ giúp và giới thiệu. Gồm màn Thông tin tài khoản để cập nhật hồ sơ, liên kết Google hoặc mở luồng đổi mật khẩu qua `AuthController`.

**`transaction_notifications_page.dart`**: Hiển thị các giao dịch mới ghi từ trang đầu của API lịch sử. Lưu bản xem cục bộ theo tài khoản, bỏ ghi chú khỏi bản lưu và dùng thời điểm ghi để hiển thị thời gian tương đối. Bộ định thời chỉ làm mới nhãn thời gian, được tạm dừng theo vòng đời ứng dụng.

#### Thư mục `reports`

##### Thư mục `presentation`

**`reports_page.dart`**: Giao diện báo cáo theo tháng và ví với tổng thu/chi, chi theo danh mục và dữ liệu theo tuần. Gọi API báo cáo, bỏ phản hồi bộ lọc cũ và phân biệt kết quả trống, đang tải hoặc lỗi.

#### Thư mục `transactions`

##### Thư mục `data`

**`transaction_repository.dart`**: Định nghĩa mô hình giao dịch, ví, ngân sách, ledger và hợp đồng repository. Bản HTTP gọi API và tích hợp cache danh mục, chuyển số tiền qua chuỗi VND, dùng phản hồi xác nhận để cập nhật giao dịch/số dư và đồng bộ cache ví. Bản mô phỏng cấp dữ liệu cho demo và kiểm thử.

##### Thư mục `presentation`

**`history_page.dart`**: Trang Lịch sử có tìm kiếm, bộ lọc, phân trang và làm mới. Bỏ kết quả trả muộn khi bộ lọc đã đổi và gộp giao dịch theo ID khi tải thêm.

**`ledger_list.dart`**: Dựng danh sách giao dịch theo nhóm ngày từ dữ liệu đã tải, dùng định dạng tiền/ngày giờ và thành phần dòng giao dịch chung.

**`ledger_view_model.dart`**: `ChangeNotifier` điều phối tải ledger, lưu giao dịch, làm mới ngân sách và chuyển yêu cầu lịch sử tới repository. Giữ trạng thái tải/lỗi để các màn hình dùng chung và xử lý hoàn tất bất đồng bộ theo vòng đời.

**`quick_transaction_bottom_sheet.dart`**: Biểu mẫu thu, chi và chuyển ví. Kiểm tra số tiền, danh mục hoặc ví đích, cho chọn ngày giờ và ghi chú. Kiểm soát trạng thái gửi và giữ bản nháp cùng khóa yêu cầu khi kết quả ghi chưa xác định.

### Thư mục `widgets`

**`ledger_cards.dart`**: Các thành phần tài chính tái sử dụng, gồm thẻ số dư, thông báo lỗi tải ngân sách, thanh tiến trình với bốn mức và dòng giao dịch có ký hiệu thu/chi hoặc hướng chuyển.

**`main_navigation_shell.dart`**: Khung các tab Trang chủ, Lịch sử, Ngân sách và Cá nhân với nút ghi giao dịch ở giữa. Chọn cách mở biểu mẫu hoặc màn quản lý ví theo trạng thái dữ liệu, và làm mới các phần liên quan sau khi ghi.

**`password_input.dart`**: Trường mật khẩu dùng chung. Ẩn nội dung mặc định, cho bật/tắt riêng từng trường và chuyển validator, sự kiện thay đổi và gợi ý autofill do màn hình cha cấu hình.

## Thư mục `src`

### Thư mục `logs`

Chứa các tệp log cục bộ dưới gốc Flutter. Nhóm này được kiểm kê theo loại tệp. Chưa truy vết được tiến trình tạo từng log từ cấu hình nguồn đang có.

## Thư mục `storage`

### Thư mục `secret`

Chứa dữ liệu cấu hình riêng dạng JSON, được loại khỏi Git ở cấp kho. Tài liệu chỉ xác định sự hiện diện và tính chất cục bộ của thư mục. Chưa xác nhận trình sử dụng từng tệp.

## Thư mục `test`

**`auth_branding_test.dart`**: Kiểm thử widget giữ vị trí wordmark giữa các chế độ xác thực trên màn hình hẹp.

**`auth_controller_test.dart`**: Kiểm thử trạng thái xác thực với `FakeAuth` và xác minh luồng đổi mật khẩu qua máy chủ HTTP thử. Bao phủ khôi phục phiên, đăng nhập, đăng ký, callback Google, đặt lại mật khẩu và đăng xuất. Một số bài khác tái sử dụng `FakeAuth`.

**`auth_widget_flow_test.dart`**: Kiểm thử splash, cổng phiên, lỗi biểu mẫu và xác nhận mật khẩu, điều hướng sau đăng xuất, cùng khả năng hiển thị ví trên màn hình hẹp và quản lý danh mục theo loại.

**`budget_read_test.dart`**: Kiểm thử chỉ báo làm mới, trạng thái sử dụng ngân sách ở các mốc và hành vi tải lại khi bước đọc ngân sách lỗi sau khi đã ghi giao dịch.

**`budget_write_test.dart`**: Kiểm thử widget thêm hạn mức tháng hiện tại qua biểu mẫu rồi xóa qua thao tác xác nhận.

**`category_cache_test.dart`**: Kiểm thử lớp cache với API và bộ lưu bảo mật giả. Kiểm tra đọc cache trước, gộp đồng bộ, phát hiện đổi dữ liệu, giữ nội dung ngoại tuyến và xóa phần ví/loại ví.

**`finance_format_test.dart`**: Kiểm thử giải mã số nguyên lớn, múi giờ ở ranh giới ngày, ghép đường dẫn API và phân loại lỗi mạng.

**`http_contract_test.dart`**: Đọc fixture JSON dùng chung từ backend để kiểm tra số tiền, thời điểm và ánh xạ lỗi phía Flutter.

**`income_expense_chart_test.dart`**: Kiểm thử gom số liệu ngày, tháng và năm, ranh giới năm, loại chuyển ví và khả năng dựng biểu đồ trên màn hình hẹp.

**`profile_enhancements_test.dart`**: Kiểm thử mốc thời gian tương đối, bộ định thời và cache thông báo, ràng buộc đổi mật khẩu, điều hướng giới thiệu và gọi trình duyệt phản hồi qua kênh plugin giả.

**`report_filters_test.dart`**: Kiểm thử lọc báo cáo, bỏ phản hồi cũ và phân biệt lỗi với kỳ thực sự trống.

**`transfer_test.dart`**: Kiểm thử nghiệp vụ trong repository mô phỏng. Chuyển ví đổi số dư hai bên và giữ nguyên tổng thu, chi và ngân sách.

**`widget_test.dart`**: Bộ kiểm thử widget luồng chung ở chế độ demo, gồm ghi chuyển ví, thử lại với khóa cũ, phân trang và lọc lịch sử, lỗi tải, đổi phiên và biểu mẫu trên màn hình hẹp.

## Thư mục `tool`

**`generate_brand_assets.py`**: Công cụ xuất tài nguyên nhận diện. Raster hóa wordmark SVG, tạo biểu tượng thương hiệu và xuất PNG launcher theo mật độ cùng cấu hình adaptive icon Android.

**`requirements-brand.txt`**: Khóa phiên bản `resvg-py` và Pillow cho công cụ xuất tài nguyên. Các gói phục vụ script Python; APK sử dụng các tệp ảnh đầu ra.
