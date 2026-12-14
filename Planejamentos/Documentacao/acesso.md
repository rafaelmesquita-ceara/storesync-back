# Controle de Acesso

Auth via JWT. Rotas públicas: login, refresh e logout. Todas as demais exigem `Authorization: Bearer <token>`.

## Entidades

**User:** `UserId (Guid PK)`, `Login (único)`, `Password (BCrypt)`, `EmployeeId? (FK, opcional; no máximo um usuário por funcionário)`, `ProfileId (perfil de acesso)`, `Active`

**AccessProfile** (`015_acesso_perfis.sql`): `admin` (Dono, fixo, tudo), `gerente`, `vendedor`. Permissão por módulo em `access_profile_permission`: 0 Nada, 1 Ver, 2 Tudo.

| Módulo | Chave | Gerente (padrão) | Vendedor (padrão) |
|---|---|---|---|
| Vendas e PDV | `vendas` | Tudo | Tudo |
| Caixa | `caixa` | Tudo | Ver |
| Financeiro | `financeiro` | Tudo | Nada |
| Cadastros (produtos, categorias, clientes, funcionários, formas de pagamento) | `cadastros` | Tudo | Ver |
| Comissões | `comissoes` | Tudo | Nada |
| Dashboards | `dashboards` | Tudo | Nada |
| Usuários e perfis | `usuarios` | Nada | Nada |

O papel do **funcionário** (`employee.role`) é só a função na loja; não dá acesso. Na migration 015, usuários cujo funcionário tinha papel `admin` viraram Dono e os demais viraram Gerente (o acesso que tinham antes).

**RefreshToken** (`010_refresh_token.sql`): `RefreshTokenId`, `UserId (FK, cascade)`, `TokenHash (SHA-256, único)`, `ExpiresAt`, `CreatedAt`, `RevokedAt?`, `ReplacedById?`. Datas em `timestamptz` (UTC). O valor puro do token só existe no aparelho.

## Endpoints

| Método | Rota | Acesso |
|---|---|---|
| POST | `/api/users/login` | Público |
| POST | `/api/users/refresh` — `{ refreshToken }` | Público |
| POST | `/api/users/logout` — `{ refreshToken }` | Público |
| GET | `/api/users/me` — com `profileId`, `profileName`, `active`, `permissions` | Autenticado |
| POST | `/api/users/change-password` | Autenticado |
| GET | `/api/users?search=&profile=&active=` · `/api/users/{id}` · `/api/users/exists` | Usuários: Ver |
| POST / PUT / DELETE | `/api/users...` | Dono |
| POST | `/api/users/{id}/reset-password` — `{ newPassword }` | Dono |
| GET | `/api/profiles` | Usuários: Ver |
| PUT | `/api/profiles/{id}` — `{ permissions: { modulo: nivel } }` | Dono |
| GET | `/api/settings` — `{ metaDiariaLoja, estoqueLimiteBaixo }` | Autenticado |
| PUT | `/api/settings` — meta nula ou 0 = sem meta; limite de 0 a 100.000 | Dono |

Os demais controllers declaram o módulo com `[Modulo(...)]`: GET/HEAD exigem **Ver**, os outros métodos **Tudo**. Exceção: `GET /api/caixa/aberto` pede só Vendas (o PDV precisa saber). A busca global omite produtos/clientes sem Cadastros e vendas sem Vendas.

## Aplicação (`StoreSyncBack/Auth/PermissaoFilter.cs`)

Filtro global, a cada requisição autenticada:
1. Usuário removido ou inativo → **401 `user_inactive`** (vale também para tokens já emitidos).
2. `[ApenasAdmin]` e perfil diferente de Dono → **403 `admin_only`**.
3. Nível do perfil abaixo do exigido → **403 `forbidden`** com `module`, `required`, `level`, `profile` e `allowedProfiles` (nomes de quem pode). Mensagem: "Seu perfil (Vendedor) pode ver Caixa, mas não alterar. Peça a quem tem perfil Dono · admin ou Gerente."

O acesso é lido do banco com cache de 30 s, limpo na hora quando o usuário ou um perfil muda.

## Sessão

- Login e refresh devolvem o `User` com `token` (JWT, `Jwt:ExpiresMinutes`), `refreshToken` e `refreshTokenExpiresAt` (`Jwt:RefreshTokenDays`, padrão 30).
- Refresh **rotaciona**: o token usado é revogado e um novo par é emitido.
- Reutilizar um refresh token já revogado revoga **todas** as sessões do usuário (indica vazamento).
- Refresh inválido, expirado, de usuário excluído ou inativo → 401 "Sessão expirada. Entre novamente."
- Login de usuário inativo (com a senha certa) → 403 `user_inactive`; com senha errada continua 401.
- Desativar o usuário, redefinir ou alterar a senha dele pelo PUT derruba as sessões (refresh tokens).
- O desktop ignora o refresh token e continua usando só o JWT.

## Regras

- Senha nunca retornada; login duplicado → 409
- Senha (criação, PUT, redefinição e troca): **8 ou mais caracteres, com letras e números** (`SenhaPolitica`). Na troca, também diferente da atual. Erros com `field`: `password`, `newPassword`, `oldPassword`, `confirmPassword`
- Criação sem `profileId` → Gerente; sem `active` → ativo. Na edição, `profileId`/`active` ausentes mantêm o valor (o desktop não envia). `employeeId` ausente/nulo na edição = sem vínculo
- Funcionário que já tem usuário → 409 `employee_has_user` (`userId`, `userLogin`)
- Não é possível rebaixar, desativar ou excluir o último Dono ativo → 409 `last_admin`; excluir o próprio usuário → 409 `user_self`
- Perfil Dono é fixo → 409 `profile_fixed`. Para Gerente/Vendedor, "Usuários e perfis" vai no máximo até Ver
- JWT contém: `sub` (UserId), `unique_name` (login), `Role` (perfil do usuário), expiração. Ler o id com `User.GetUserId()`. A permissão vale pelo banco, não pelo token
- `change-password` sempre altera a senha do **usuário do token** (o `UserId` do corpo é ignorado) e exige a senha atual
