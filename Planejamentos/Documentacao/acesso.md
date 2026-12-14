# Controle de Acesso

Auth via JWT. Rotas públicas: login, refresh e logout. Todas as demais exigem `Authorization: Bearer <token>`.

## Entidades

**User:** `UserId (Guid PK)`, `Login (único)`, `Password (BCrypt)`, `EmployeeId (FK)`

**Role** (definida no Employee): `admin` = acesso total (comparação sem diferenciar maiúsculas)

**RefreshToken** (`010_refresh_token.sql`): `RefreshTokenId`, `UserId (FK, cascade)`, `TokenHash (SHA-256, único)`, `ExpiresAt`, `CreatedAt`, `RevokedAt?`, `ReplacedById?`. Datas em `timestamptz` (UTC). O valor puro do token só existe no aparelho.

## Endpoints

| Método | Rota | Auth |
|---|---|---|
| POST | `/api/users/login` | Público |
| POST | `/api/users/refresh` — `{ refreshToken }` | Público |
| POST | `/api/users/logout` — `{ refreshToken }` | Público |
| GET | `/api/users/me` | Autenticado |
| POST | `/api/users` | Admin |
| GET | `/api/users` | Autenticado |
| GET | `/api/users/{id}` | Autenticado |
| PUT | `/api/users/{id}` | Admin |
| DELETE | `/api/users/{id}` | Admin |
| POST | `/api/users/change-password` | Autenticado |
| POST/PUT/DELETE | `/api/employees...` | Admin |

Admin = policy `Policies.Admin` (`StoreSyncBack/Auth`). Sem permissão → 403 com mensagem.

## Sessão

- Login e refresh devolvem o `User` com `token` (JWT, `Jwt:ExpiresMinutes`), `refreshToken` e `refreshTokenExpiresAt` (`Jwt:RefreshTokenDays`, padrão 30).
- Refresh **rotaciona**: o token usado é revogado e um novo par é emitido.
- Reutilizar um refresh token já revogado revoga **todas** as sessões do usuário (indica vazamento).
- Refresh inválido, expirado ou de usuário excluído → 401 "Sessão expirada. Entre novamente."
- O desktop ignora o refresh token e continua usando só o JWT.

## Regras

- Senha nunca retornada; login duplicado → 409
- JWT contém: `sub` (UserId), `unique_name` (login), `Role` (do funcionário), expiração. Ler o id com `User.GetUserId()`.
- `change-password` sempre altera a senha do **usuário do token** (o `UserId` do corpo é ignorado) e exige a senha atual
