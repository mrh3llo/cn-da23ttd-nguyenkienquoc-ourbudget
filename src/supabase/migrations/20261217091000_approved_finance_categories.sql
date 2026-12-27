BEGIN;

-- Danh mục hệ thống chuẩn. Giữ bản ghi cũ để bảo toàn khóa ngoại và lịch sử.
LOCK TABLE public.income_categories, public.outcome_categories IN SHARE ROW EXCLUSIVE MODE;

WITH approved(name, icon) AS (
    VALUES ('Lương', 'payments'), ('Thưởng & Hỗ trợ', 'emoji_events'),
           ('Thu nhập phụ', 'laptop'), ('Khác', 'more_horiz')
), selected AS (
    SELECT a.name, a.icon, min(c.income_id) AS id
    FROM approved a LEFT JOIN public.income_categories c
        ON c.users_id IS NULL AND c.income_name = a.name
    GROUP BY a.name, a.icon
), updated AS (
    UPDATE public.income_categories c
    SET is_active = EXISTS (SELECT 1 FROM selected s WHERE s.id = c.income_id),
        income_icon = COALESCE((SELECT s.icon FROM selected s WHERE s.id = c.income_id), c.income_icon)
    WHERE c.users_id IS NULL
)
INSERT INTO public.income_categories (income_name, income_icon)
SELECT name, icon FROM selected WHERE id IS NULL;

WITH approved(name, icon) AS (
    VALUES ('Ăn uống', 'restaurant'), ('Đi lại', 'directions_bus'),
           ('Nhà ở & Hóa đơn', 'receipt_long'), ('Mua sắm', 'shopping_bag'),
           ('Học tập & Công việc', 'school'), ('Sức khỏe', 'medical_services'),
           ('Giải trí & Xã hội', 'movie'), ('Khác', 'more_horiz')
), selected AS (
    SELECT a.name, a.icon, min(c.outcome_id) AS id
    FROM approved a LEFT JOIN public.outcome_categories c
        ON c.users_id IS NULL AND c.outcome_name = a.name
    GROUP BY a.name, a.icon
), updated AS (
    UPDATE public.outcome_categories c
    SET is_active = EXISTS (SELECT 1 FROM selected s WHERE s.id = c.outcome_id),
        outcome_icon = COALESCE((SELECT s.icon FROM selected s WHERE s.id = c.outcome_id), c.outcome_icon)
    WHERE c.users_id IS NULL
)
INSERT INTO public.outcome_categories (outcome_name, outcome_icon)
SELECT name, icon FROM selected WHERE id IS NULL;

COMMIT;
