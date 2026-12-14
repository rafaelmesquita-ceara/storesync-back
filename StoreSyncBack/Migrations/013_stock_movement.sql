-- Migration 013: Histórico de estoque (ajuste rápido, estoque inicial, vendas e cancelamentos)
-- type: 1 entrada, 2 saída, 3 definir total, 4 venda, 5 cancelamento de venda, 6 estoque inicial, 7 edição do cadastro
-- quantity tem sinal (+ entrou, − saiu). stock_before/after ficam nulos só nas vendas antigas importadas abaixo.

CREATE TABLE IF NOT EXISTS stock_movement (
    movement_id   UUID PRIMARY KEY,
    product_id    UUID NOT NULL REFERENCES product(product_id) ON DELETE CASCADE,
    type          SMALLINT NOT NULL,
    quantity      INT NOT NULL,
    stock_before  INT,
    stock_after   INT,
    reason        VARCHAR(100),
    note          TEXT,
    sale_id       UUID REFERENCES sale(sale_id) ON DELETE SET NULL,
    user_id       UUID REFERENCES "user"(user_id) ON DELETE SET NULL,
    created_at    TIMESTAMP NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_stock_movement_product ON stock_movement(product_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_stock_movement_sale ON stock_movement(sale_id);

-- Vendas finalizadas antes do histórico existir
INSERT INTO stock_movement (movement_id, product_id, type, quantity, reason, sale_id, created_at)
SELECT gen_random_uuid(), si.product_id, 4, -si.quantity, 'Venda', s.sale_id, s.sale_date
FROM sale s
JOIN sale_item si ON si.sale_id = s.sale_id
WHERE s.status = 2
  AND NOT EXISTS (SELECT 1 FROM stock_movement m WHERE m.sale_id = s.sale_id);
