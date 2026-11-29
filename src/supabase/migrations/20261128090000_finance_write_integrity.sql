ALTER TABLE public.wallets
    DROP CONSTRAINT wallets_users_id_wallets_active_priority_key,
    ADD CONSTRAINT wallets_active_priority_unique
        UNIQUE (users_id, wallets_active_priority) DEFERRABLE INITIALLY IMMEDIATE;

ALTER TABLE public.income_categories ADD COLUMN is_active boolean NOT NULL DEFAULT true;
ALTER TABLE public.outcome_categories ADD COLUMN is_active boolean NOT NULL DEFAULT true;

ALTER TABLE public.transactions
    ADD COLUMN transactions_idempotency_key text,
    ADD COLUMN transactions_request_hash text,
    ADD COLUMN transactions_create_response jsonb,
    ADD CONSTRAINT transactions_user_idempotency_unique
        UNIQUE (users_id, transactions_idempotency_key);
