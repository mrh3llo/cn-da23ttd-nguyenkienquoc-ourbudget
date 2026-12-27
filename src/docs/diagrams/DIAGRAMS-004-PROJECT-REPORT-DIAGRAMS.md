# Sơ đồ đối chiếu báo cáo OurBudget

Sử dụng kèm [hồ sơ sửa báo cáo](../reports/REPORTS-001-PROJECT-REPORT-ALIGNMENT.md). Các sơ đồ mô tả bản hiện thực đã đọc trong kho. Mã UC giữ theo [đặc tả gốc](DIAGRAMS-001-USE-CASES.md).

## A. Kiến trúc triển khai — mục 3.5.1 và Hình 3.9

```mermaid
flowchart LR
    U["Người dùng Android"] --> UI["Flutter · giao diện Material 3"]
    UI --> VM["Provider · AuthController và LedgerViewModel"]
    VM --> AR["AuthRepository"]
    VM --> LR["HttpTransactionRepository"]
    LR --> HTTP["ApiClient"]
    UI --> HTTP
    AR --> AUTH["Supabase Auth"]
    VM --> CACHE["Cache ví, loại ví và danh mục"]
    UI --> NC["Cache danh sách thông báo giao dịch"]
    CACHE --> HTTP
    CACHE --> STORE["Flutter Secure Storage"]
    NC --> HTTP
    NC --> STORE
    AR --> STORE
    HTTP -->|"JSON và Bearer token"| API["API PHP · /api/v1"]
    API -->|"Xác minh token Supabase"| AUTH
    API -->|"PDO PostgreSQL"| DB[("Supabase PostgreSQL · schema public")]
    AUTH -->|"Trigger hồ sơ khi ghi auth.users"| DB
```

**Chú thích đề xuất.** Ứng dụng Android quản lý phiên và thông tin định danh qua Supabase Auth. API PHP xử lý yêu cầu nghiệp vụ và truy cập PostgreSQL qua PDO. Dữ liệu lưu trên thiết bị phục vụ khôi phục phiên và hiển thị.

## B. Use-case phiên bản triển khai — Hình 3.1

```mermaid
flowchart LR
    U["Người dùng cá nhân"]
    S["Supabase Auth"]
    subgraph APP["Ứng dụng OurBudget"]
        UC1(["UC1 · Đăng ký và xác minh email"])
        UC2(["UC2 · Đăng nhập email hoặc Google"])
        UC3(["UC3 · Khôi phục mật khẩu"])
        UC4(["UC4 · Hồ sơ và đăng xuất"])
        UC6(["UC6 · Thêm ví"])
        UC7(["UC7 · Xem ví"])
        UC8(["UC8 · Sửa ví hoặc đặt mặc định"])
        UC9(["UC9 · Xóa hoặc ngừng dùng ví"])
        UC10(["UC10 · Ghi chuyển tiền nội bộ"])
        UC11(["UC11 · Thêm danh mục"])
        UC12(["UC12 · Xem danh mục"])
        UC13(["UC13 · Sửa danh mục riêng"])
        UC14(["UC14 · Xóa hoặc ngừng dùng danh mục riêng"])
        UC15(["UC15 · Ghi khoản thu hoặc chi"])
        UC16(["UC16 · Xem lịch sử"])
        UC17(["UC17 · Lọc và tìm kiếm"])
        UC20(["UC20 · Thêm ngân sách tháng"])
        UC21(["UC21 · Xem và xóa ngân sách"])
        UC22(["UC22 · Xem thống kê"])
        UC23(["UC23 · Cập nhật số dư"])
        UC24(["UC24 · Hiển thị trạng thái hạn mức"])
        PW(["Đổi mật khẩu"])
        N(["Xem thông báo giao dịch"])
    end
    U --> UC1 & UC2 & UC3 & UC4 & PW
    U --> UC6 & UC7 & UC8 & UC9 & UC10
    U --> UC11 & UC12 & UC13 & UC14
    U --> UC15 & UC16 & UC20 & UC21 & UC22 & N
    UC17 -. "«extend»" .-> UC16
    UC10 -. "«include»" .-> UC23
    UC15 -. "«include»" .-> UC23
    UC21 -. "«include»" .-> UC24
    S --- UC1 & UC2 & UC3 & PW
```

**Chú thích đề xuất.** Ngân sách hỗ trợ xem trạng thái khi đọc danh sách. UC18 và UC19, tương ứng sửa và xóa giao dịch, thuộc đặc tả ban đầu. Các chức năng bổ sung chưa có mã UC chính thức được ghi theo tên.

## C. Luồng hoạt động ghi khoản thu, chi và chuyển ví — Hình 3.2

```mermaid
flowchart TD
    A["Chọn loại và nhập giao dịch"] --> B{"Biểu mẫu hợp lệ?"}
    B -- "Chưa" --> C["Hiện lỗi, giữ dữ liệu"]
    C --> A
    B -- "Có" --> D["POST transactions hoặc transfers với khóa chống ghi lặp"]
    D --> E{"Phiên và dữ liệu được chấp nhận?"}
    E -- "Chưa" --> H["Trả lỗi theo hợp đồng API"]
    E -- "Có" --> F["Mở giao tác và đối chiếu khóa chống ghi lặp"]
    F --> I{"Khóa đã dùng?"}
    I -- "Cùng nội dung" --> K["201 · trả giao dịch cũ và số dư hiện tại"]
    I -- "Khác nội dung" --> J["409 · xung đột"]
    I -- "Khóa mới" --> L["Khóa ví theo ID và kiểm tra dữ liệu nghiệp vụ"]
    L --> M{"Có thể ghi và cập nhật số dư?"}
    M -- "Không" --> N["ROLLBACK, ví thiếu số dư trả 422"]
    M -- "Có" --> O["Ghi giao dịch và số dư, COMMIT"]
    O --> P["201 · dữ liệu và số dư xác nhận"]
    K --> Q["Cập nhật giao diện, đồng bộ cache ví"]
    P --> Q
    D -. "Mạng hoặc lỗi máy chủ làm kết quả chưa rõ" .-> R["Giữ bản nháp, thử lại cùng nội dung và khóa"]
    R --> D
```

## D. Luồng hoạt động đọc ngân sách — Hình 3.3

```mermaid
flowchart TD
    A["Mở hoặc làm mới màn hình Ngân sách"] --> B["GET budgets"]
    B --> C["PHP truy vấn ngân sách của tài khoản"]
    C --> D["Tổng hợp khoản chi trong kỳ, lọc theo danh mục nếu có"]
    D --> E["Trả hạn mức, số đã chi và thông tin kỳ"]
    E --> F{"So sánh số đã chi với hạn mức"}
    F -- "Dưới 80%" --> G["An toàn"]
    F -- "Từ 80% đến dưới 100%" --> H["Cảnh báo"]
    F -- "Bằng 100%" --> I["Chạm hạn mức"]
    F -- "Trên 100%" --> J["Vượt hạn mức"]
```

## E. Sequence đăng nhập và gọi API — bổ sung mục 3.5.2

```mermaid
sequenceDiagram
    actor U as Người dùng
    participant F as Flutter
    participant S as Supabase Auth
    participant P as API PHP
    participant D as PostgreSQL
    U->>F: Đăng nhập bằng mật khẩu hoặc Google
    F->>S: Gọi SDK theo phương thức đã chọn
    S-->>F: Kết quả xác thực hoặc phiên
    F->>P: Yêu cầu nghiệp vụ với Bearer token
    P->>S: Xác minh access token
    S-->>P: Thông tin định danh và xác minh email
    P->>D: Tra users_supabase_uid và kiểm tra tài khoản
    alt Có hồ sơ hợp lệ
        P->>D: Xử lý dữ liệu theo users_id
        P-->>F: Phản hồi JSON
    else Phiên hoặc hồ sơ chưa đáp ứng yêu cầu
        P-->>F: Lỗi xác thực hoặc quyền truy cập
    end
```

## F. Sequence cache danh mục, ví và loại ví — bổ sung mục 3.6.3

```mermaid
sequenceDiagram
    participant UI as Flutter
    participant C as CategoryCache
    participant L as Flutter Secure Storage
    participant A as API PHP
    UI->>C: Mở danh sách theo tài khoản và loại
    C->>L: Đọc ảnh chụp nếu chưa có trong bộ nhớ
    alt Chưa có cache
        C->>A: GET sync=snapshot
    else Có cache
        C-->>UI: Hiển thị danh sách cục bộ
        opt Đến lúc đối chiếu
            C->>A: GET sync=summary
            A-->>C: count và version hoặc lỗi
            opt Số lượng hoặc phiên bản thay đổi
                C->>A: GET sync=snapshot
            end
        end
    end
    opt Nhận được snapshot hợp lệ trong phiên hiện tại
        A-->>C: count, version và items
        C->>L: Lưu ảnh chụp
        C-->>UI: Hiển thị dữ liệu mới
    end
```

**Chú thích đề xuất.** Một lượt đồng bộ có thể phục vụ nhiều yêu cầu đọc cùng dữ liệu. Lỗi mạng giữ lại dữ liệu hợp lệ đã có. Phiên đăng xuất xóa cache ví và loại ví. Trình đếm 30 giây của màn hình thông báo chỉ vẽ lại thời gian tương đối và là một cơ chế riêng.

## G. ERD PostgreSQL — thay Hình 3.4

```mermaid
erDiagram
    AUTH_USERS o|..o| USERS : "liên kết định danh logic"
    USERS ||--o{ WALLETS : "sở hữu"
    WALLET_CATEGORIES ||--o{ WALLETS : "phân loại"
    USERS o|--o{ INCOME_CATEGORIES : "sở hữu tùy chọn"
    USERS o|--o{ OUTCOME_CATEGORIES : "sở hữu tùy chọn"
    USERS ||--o{ TRANSACTIONS : "ghi"
    WALLETS ||--o{ TRANSACTIONS : "ví nguồn"
    WALLETS o|--o{ TRANSACTIONS : "ví đích"
    INCOME_CATEGORIES o|--o{ TRANSACTIONS : "phân loại thu"
    OUTCOME_CATEGORIES o|--o{ TRANSACTIONS : "phân loại chi"
    USERS ||--o{ BUDGETS : "thiết lập"
    OUTCOME_CATEGORIES o|--o{ BUDGETS : "áp hạn mức chi"
    INCOME_CATEGORIES o|--o{ BUDGETS : "FK có trong lược đồ"
```

**Chú thích đề xuất.** `AUTH_USERS` là `auth.users` do Supabase Auth quản lý. Liên kết đến `public.users` được thể hiện theo UUID logic và trigger đồng bộ hồ sơ. Hai liên kết ví của giao dịch dùng khóa ngoại ghép với chủ tài khoản. Quan hệ từ danh mục thu đến ngân sách tồn tại trong lược đồ, còn API hiện hành tạo ngân sách tổng hoặc theo danh mục chi.

## H. Mô hình vật lý rút gọn — thay Hình 3.5

```mermaid
erDiagram
    USERS {
        integer users_id PK
        uuid users_supabase_uid UK
        varchar users_email UK
        smallint users_is_active
    }
    WALLET_CATEGORIES {
        bigint walletcates_id PK
        varchar walletcates_name UK
    }
    WALLETS {
        integer wallets_id PK
        integer users_id FK
        bigint walletcates_id FK
        bigint wallets_opening_balance
        bigint wallets_current_balance
        smallint wallets_active_priority
    }
    INCOME_CATEGORIES {
        bigint income_id PK
        integer users_id FK
        boolean is_active
    }
    OUTCOME_CATEGORIES {
        bigint outcome_id PK
        integer users_id FK
        boolean is_active
    }
    TRANSACTIONS {
        integer transactions_id PK
        integer users_id FK
        integer wallets_id FK
        integer destination_wallet_id FK
        bigint income_id FK
        bigint outcome_id FK
        bigint transactions_amount
        text transactions_idempotency_key
    }
    BUDGETS {
        integer budgets_id PK
        integer users_id FK
        bigint outcome_id FK
        bigint income_id FK
        numeric budgets_amount_limit
        varchar budgets_period
    }
    USERS ||--o{ WALLETS : "sở hữu"
    WALLET_CATEGORIES ||--o{ WALLETS : "phân loại"
    USERS o|--o{ INCOME_CATEGORIES : "tùy chọn"
    USERS o|--o{ OUTCOME_CATEGORIES : "tùy chọn"
    USERS ||--o{ TRANSACTIONS : "ghi"
    WALLETS ||--o{ TRANSACTIONS : "nguồn"
    WALLETS o|--o{ TRANSACTIONS : "đích"
    INCOME_CATEGORIES o|--o{ TRANSACTIONS : "thu"
    OUTCOME_CATEGORIES o|--o{ TRANSACTIONS : "chi"
    USERS ||--o{ BUDGETS : "thiết lập"
    OUTCOME_CATEGORIES o|--o{ BUDGETS : "chi"
    INCOME_CATEGORIES o|--o{ BUDGETS : "FK tùy chọn"
```

Kiểu dữ liệu đầy đủ, khóa ghép, quy tắc kiểm tra và mô tả thuộc tính được trình bày trong [các bảng thay thế](../reports/REPORTS-002-PROJECT-REPORT-TABLES.md#từ-điển-dữ-liệu--bảng-31-đến-37).
