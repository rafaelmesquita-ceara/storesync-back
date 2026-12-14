-- 016_decisoes_produto.sql
-- Decisões de produto do app mobile:
--  * conta a receber pode ter cliente (card do cliente soma o "a receber"; filtro no financeiro);
--  * meta diária por vendedor (cadastro do funcionário);
--  * estoque mínimo por produto (vazio = padrão da loja);
--  * configurações da loja (meta diária da loja, limite padrão de estoque baixo).

ALTER TABLE finance ADD COLUMN IF NOT EXISTS client_id UUID NULL REFERENCES client(client_id);
CREATE INDEX IF NOT EXISTS ix_finance_client ON finance (client_id) WHERE client_id IS NOT NULL;

ALTER TABLE employee ADD COLUMN IF NOT EXISTS daily_goal NUMERIC(12,2) NULL;
ALTER TABLE product  ADD COLUMN IF NOT EXISTS min_stock INT NULL;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_employee_daily_goal') THEN
        ALTER TABLE employee ADD CONSTRAINT ck_employee_daily_goal CHECK (daily_goal IS NULL OR daily_goal >= 0);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'ck_product_min_stock') THEN
        ALTER TABLE product ADD CONSTRAINT ck_product_min_stock CHECK (min_stock IS NULL OR min_stock >= 0);
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS app_setting (
    key        VARCHAR(50) PRIMARY KEY,
    value      TEXT NOT NULL,
    updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);
