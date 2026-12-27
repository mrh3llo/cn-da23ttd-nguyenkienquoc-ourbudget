BEGIN;

ALTER TABLE public.budgets
    ADD COLUMN period_type text NOT NULL DEFAULT 'custom',
    ADD COLUMN start_date date GENERATED ALWAYS AS (budgets_start) STORED NOT NULL,
    ADD COLUMN end_date date GENERATED ALWAYS AS (budgets_end) STORED NOT NULL,
    ADD CONSTRAINT ck_budgets_period_type CHECK (period_type IN ('daily', 'weekly', 'monthly', 'custom'));

-- Giữ nguyên hai mốc ngày lịch sử. Kỳ năm cũ được hiển thị dưới dạng tùy chọn.
UPDATE public.budgets SET period_type = CASE budgets_period
    WHEN 'WEEK' THEN 'weekly'
    WHEN 'MONTH' THEN 'monthly'
    ELSE 'custom'
END;

COMMIT;
