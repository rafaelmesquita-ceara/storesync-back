# CLAUDE.md

## Projeto

**StoreSync** — gestão para lojas de pequeno porte.

- Backend: `StoreSyncBack/` — ASP.NET Core 9 + PostgreSQL + Dapper (Controllers → Services → Repositories)
- Frontend: `StoreSyncFront/` — Avalonia UI 11 + MVVM
- App: `StoreSyncApp/` — Flutter (Android + Web; Windows para desenvolver), Riverpod + go_router (ver `StoreSyncApp/CLAUDE.md`)
- Modelos/interfaces/validators: `SharedModels/`
- Migrations SQL: `StoreSyncBack/Migrations/`

PKs: `Guid` · Datas: `BrazilDateTime.Now` (America/Sao_Paulo) · Senhas: BCrypt

## Comandos

```bash
dotnet build StoreSyncBack/StoreSyncBack.sln
dotnet run --project StoreSyncBack/StoreSyncBack.csproj   # http://localhost:5269
dotnet test StoreSyncBack.Tests/StoreSyncBack.Tests.csproj
dotnet run --project StoreSyncFront/StoreSyncFront.csproj
```

Swagger: `http://localhost:5269/swagger`

## Notas importantes

- Tabela `"user"` requer aspas duplas no PostgreSQL (palavra reservada)
- JWT contém claims `UserId` e `Role` (perfil do usuário); controllers nunca retornam `Password`
- Acesso: perfis `admin`/`gerente`/`vendedor` com Nada/Ver/Tudo por módulo. Controllers declaram `[Modulo(AccessModules.X)]` (GET = Ver, resto = Tudo) ou `[ApenasAdmin]`; o `PermissaoFilter` global confere no banco a cada requisição (ver `acesso.md`)
- Mensagens de log/validação em português
- Erros: services lançam `ArgumentException` (400), `KeyNotFoundException` (404), `InvalidOperationException` (409) ou `BusinessException(code, msg)` (`StoreSyncBack/Errors`) para regra com código estável. Controllers **não** têm `catch (Exception)`: o `ApiExceptionHandler` trata o resto (unique → 409 `duplicate`, FK → 409 `in_use`). Com `Accept: application/problem+json` (app mobile/web) a resposta é ProblemDetails com `code`; sem esse header (desktop) é texto puro
- CORS: origens em `Cors:AllowedOrigins`; vazio = qualquer origem só em Development
- Listas: filtros em `SharedModels/Models/Filtros.cs`, validados no service (`FiltroValidacao`) e expostos por `I*QueryService` (só backend; o desktop segue com `GetAll(limit, offset)`). SQL via `SqlFiltro` (parâmetros + `ss_norm` para busca sem acento)
- Commit: resumo objetivo em português

## Migrations

`StoreSyncBack/Migrations/{versão}_{desc}.sql` (ex: `002_desc.sql`). Aplicadas automaticamente via `MigrationService`. Histórico em `historico_versao`. Usar SQL idempotente (`IF NOT EXISTS`).

## TDD (obrigatório)

- Escrever teste ANTES da implementação — xUnit + Moq + FluentAssertions
- `dotnet test` antes de cada commit; cobertura mínima 80% dos services
- Testes em `StoreSyncBack.Tests/Unit/Services/`; nomenclatura: `[Metodo]_[Estado]_[ResultadoEsperado]`
- Fixtures em `StoreSyncBack.Tests/Fixtures/`; mockar repositórios com Moq

## Docs por módulo (ler só o relevante ao implementar)

| Módulo | Arquivo |
|---|---|
| Visão geral | `Planejamentos/Documentacao/visao-geral.md` |
| Retaguarda (frontend) | `Planejamentos/Documentacao/retaguarda.md` |
| Acesso / Auth | `Planejamentos/Documentacao/acesso.md` |
| Estoque / Produtos | `Planejamentos/Documentacao/estoque.md` |
| Financeiro | `Planejamentos/Documentacao/financeiro.md` |
| Funcionários | `Planejamentos/Documentacao/funcionarios.md` |
| Comissionamento | `Planejamentos/Documentacao/comissionamento.md` |
| PDV / Vendas | `Planejamentos/Documentacao/pdv.md` |
| Clientes | `Planejamentos/Documentacao/clientes.md` |
| Início / Dashboards | `Planejamentos/Documentacao/dashboards.md` |
