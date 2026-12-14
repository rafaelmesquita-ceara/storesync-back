-- Migration 012: Normalização para busca nas listas (sem diferenciar maiúsculas nem acentos)
-- Usada como: ss_norm(coluna) LIKE ss_norm(@Busca). Não depende da extensão unaccent.

CREATE OR REPLACE FUNCTION ss_norm(t TEXT) RETURNS TEXT
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
    SELECT translate(
        lower(COALESCE(t, '')),
        'áàâãäåéèêëíìîïóòôõöúùûüçñý',
        'aaaaaaeeeeiiiiooooouuuucny'
    );
$$;

-- Filtros mais usados nas listas
CREATE INDEX IF NOT EXISTS idx_sale_sale_date ON sale(sale_date);
CREATE INDEX IF NOT EXISTS idx_sale_status ON sale(status);
CREATE INDEX IF NOT EXISTS idx_finance_type_status_due ON finance(type, status, due_date);
CREATE INDEX IF NOT EXISTS idx_caixa_data_abertura ON caixa(data_abertura);
