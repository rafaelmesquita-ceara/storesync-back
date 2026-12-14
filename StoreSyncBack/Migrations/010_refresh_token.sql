-- Migration 010: Refresh tokens para sessões longas do app mobile/web
-- Guarda apenas o hash SHA-256 do token. Datas em TIMESTAMPTZ (UTC): expiração de sessão
-- não depende do fuso da loja, e o Npgsql grava DateTime UTC direto nesse tipo.

CREATE TABLE IF NOT EXISTS refresh_token (
    refresh_token_id UUID         PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id          UUID         NOT NULL REFERENCES "user"(user_id) ON DELETE CASCADE,
    token_hash       VARCHAR(64)  NOT NULL UNIQUE,
    expires_at       TIMESTAMPTZ  NOT NULL,
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    revoked_at       TIMESTAMPTZ,
    replaced_by_id   UUID         REFERENCES refresh_token(refresh_token_id) ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS idx_refresh_token_user ON refresh_token(user_id);
