-- Migration 011: Observação no fechamento do caixa e ordem das formas de pagamento no PDV

ALTER TABLE caixa ADD COLUMN IF NOT EXISTS observacao_fechamento TEXT;

ALTER TABLE payment_method ADD COLUMN IF NOT EXISTS sort_order INT NOT NULL DEFAULT 0;

-- Formas já cadastradas: mantém a ordem atual do PDV (por nome)
UPDATE payment_method pm
SET sort_order = ordenado.pos
FROM (
    SELECT payment_method_id, ROW_NUMBER() OVER (ORDER BY name) AS pos
    FROM payment_method
) ordenado
WHERE pm.payment_method_id = ordenado.payment_method_id
  AND pm.sort_order = 0;

CREATE INDEX IF NOT EXISTS idx_payment_method_sort_order ON payment_method(sort_order);
