-- 014_commission_reference.sql
-- Referência sequencial da comissão (CM1): quando o app não informa, o INSERT usa
-- LPAD(nextval('commission_reference_seq'), 5, '0') → "00034", como na venda.
-- A sequence começa depois da maior referência só com números já cadastrada, para não repetir.

CREATE SEQUENCE IF NOT EXISTS commission_reference_seq START WITH 1 INCREMENT BY 1;

SELECT setval('commission_reference_seq',
              GREATEST((SELECT last_value FROM commission_reference_seq),
                       COALESCE((SELECT MAX(reference::BIGINT) FROM commission WHERE reference ~ '^[0-9]{1,15}$'), 0), 1),
              EXISTS (SELECT 1 FROM commission WHERE reference ~ '^[0-9]{1,15}$'));
