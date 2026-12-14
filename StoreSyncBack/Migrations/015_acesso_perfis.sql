-- 015_acesso_perfis.sql
-- Perfis de acesso no usuário (design "Usuários e perfis"): Dono/admin (fixo), Gerente e Vendedor,
-- com permissão por módulo: 0 Nada, 1 Ver, 2 Tudo. Usuário ativo/inativo e usuário sem funcionário.

CREATE TABLE IF NOT EXISTS access_profile (
    profile_id  VARCHAR(20) PRIMARY KEY,
    name        VARCHAR(50) NOT NULL,
    description TEXT,
    is_fixed    BOOLEAN NOT NULL DEFAULT FALSE,
    sort_order  INT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS access_profile_permission (
    profile_id VARCHAR(20) NOT NULL REFERENCES access_profile(profile_id) ON DELETE CASCADE,
    module     VARCHAR(30) NOT NULL,
    level      SMALLINT NOT NULL CHECK (level BETWEEN 0 AND 2),
    PRIMARY KEY (profile_id, module)
);

INSERT INTO access_profile (profile_id, name, description, is_fixed, sort_order) VALUES
    ('admin',    'Dono · admin', 'O dono tem acesso a tudo e é o único que gerencia usuários. Este perfil não pode ser alterado.', TRUE, 1),
    ('gerente',  'Gerente',      'Toca a loja no dia a dia. Não mexe em usuários e perfis.', FALSE, 2),
    ('vendedor', 'Vendedor',     'Vende, consulta estoque e clientes. Abre e fecha o caixa só se tiver “Tudo” em Caixa.', FALSE, 3)
ON CONFLICT (profile_id) DO NOTHING;

-- Padrões do design (admin não precisa: é sempre Tudo)
INSERT INTO access_profile_permission (profile_id, module, level) VALUES
    ('gerente', 'vendas', 2), ('gerente', 'caixa', 2), ('gerente', 'financeiro', 2), ('gerente', 'cadastros', 2),
    ('gerente', 'comissoes', 2), ('gerente', 'dashboards', 2), ('gerente', 'usuarios', 0),
    ('vendedor', 'vendas', 2), ('vendedor', 'caixa', 1), ('vendedor', 'financeiro', 0), ('vendedor', 'cadastros', 1),
    ('vendedor', 'comissoes', 0), ('vendedor', 'dashboards', 0), ('vendedor', 'usuarios', 0)
ON CONFLICT (profile_id, module) DO NOTHING;

ALTER TABLE "user" ADD COLUMN IF NOT EXISTS profile_id VARCHAR(20) REFERENCES access_profile(profile_id);
ALTER TABLE "user" ADD COLUMN IF NOT EXISTS active BOOLEAN NOT NULL DEFAULT TRUE;

-- Quem já existe: funcionário com papel "admin" vira Dono; os demais viram Gerente, que é o acesso
-- que tinham até aqui (tudo, menos gerenciar usuários).
UPDATE "user" u
SET profile_id = CASE WHEN lower(e.role) = 'admin' THEN 'admin' ELSE 'gerente' END
FROM employee e
WHERE e.employee_id = u.employee_id AND u.profile_id IS NULL;

UPDATE "user" SET profile_id = 'gerente' WHERE profile_id IS NULL;

ALTER TABLE "user" ALTER COLUMN profile_id SET DEFAULT 'gerente';
ALTER TABLE "user" ALTER COLUMN profile_id SET NOT NULL;

-- Usuário pode existir sem funcionário
ALTER TABLE "user" ALTER COLUMN employee_id DROP NOT NULL;

-- Um funcionário tem no máximo um usuário (só cria o índice se os dados já respeitam isso)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT employee_id FROM "user" WHERE employee_id IS NOT NULL GROUP BY employee_id HAVING COUNT(*) > 1
    ) THEN
        CREATE UNIQUE INDEX IF NOT EXISTS ux_user_employee ON "user"(employee_id) WHERE employee_id IS NOT NULL;
    END IF;
END
$$;
