# Financeiro — Contas a Pagar/Receber

## Entidade: Finance

`FinanceId (Guid PK)`, `Reference`, `Description`, `Amount (>0)`, `DueDate`, `Status (1=Aberto 2=Liquidado 3=LiquidadoParcialmente)`, `Type (1=Pagar 2=Receber)`, `TitleType (1=Original 2=Residual)`, `SettledAmount?`, `SettledAt?`, `SettledNote?`, `ParentId? (FK título original)`, `ClientId? (só a receber)`, `ClientName` (leitura), `CreatedAt`

## Endpoints

| Método | Rota |
|---|---|
| GET | `/api/Finance` — filtros: `type`, `status` (pode repetir), `from`/`to` (vencimento), `search` (referência/descrição), `clientId`, `prazo` (vencidos\|hoje\|proximos7), `limit`, `offset` |
| GET | `/api/Finance/summary?type=` — cards: vencidos, vence hoje, próximos 7 dias, em aberto |
| GET | `/api/Finance/{id}` |
| GET | `/api/Finance/{id}/chain` — original + residuais, em ordem de criação |
| GET | `/api/Finance/{id}/settle-preview?amount=` — status resultante, residual, referência e texto de confirmação |
| POST | `/api/Finance` |
| PUT | `/api/Finance/{id}` — só Status=Aberto |
| DELETE | `/api/Finance/{id}` — só Status=Aberto |
| POST | `/api/Finance/{id}/settle` — `{ settledAmount, note }`, só Status=Aberto |
| DELETE | `/api/Finance/{id}/settle` — cancela liquidação |
| GET | `/api/Finance/export/preview` — `{ count, total }` com os filtros da lista |
| GET | `/api/Finance/export?format=csv\|pdf` — mesmos filtros da lista |

## Regras

- Editar, excluir e liquidar: só títulos Abertos → senão 409 `finance_not_open`
- `0 < SettledAmount <= Amount`, senão 400 no campo `settledAmount`
- `SettledAmount == Amount` → Status 2 (Liquidado)
- `SettledAmount < Amount` → Status 3 + gera Residual (`{ref do original}-R{n}`: NF 8790 → NF 8790-R1 → NF 8790-R2; base cortada para caber em 100 caracteres) com o valor restante, o mesmo vencimento e o mesmo cliente. Residuais antigos mantêm o texto `Residual de …`
- Cliente: opcional e só em conta a receber (a pagar com cliente → 400 `clientId`); cliente inexistente → 400 `clientId`; `Guid.Empty` = sem cliente. Cliente com contas não é excluído (409 `in_use`)
- Cancelar liquidação: título Aberto → 409 `finance_not_settled`; com Residual vinculado → 409 `finance_has_residual` (`residualId`, `residualReference`): exclua ou desfaça o residual antes
- Exportação: até 10.000 títulos (acima → 409 `export_too_large`). CSV em UTF-8 com BOM, separador `;`, coluna Cliente após Descrição, números e datas pt-BR, células iniciadas por `= + - @` prefixadas com `'`. PDF em A4 paisagem com filtros e totais no cabeçalho. Nome: `Financeiro_{aaaaMMdd_HHmm}`

## Frontend

Telas "Contas a Pagar" e "Contas a Receber" compartilham `FinancesView`/`FinancesViewModel` parametrizados por `FinanceType`. Botão **Ações** expande dropdown com Liquidar/Cancelar Liquidação. Paginação: 50/página com `CurrentPage`, `TotalPages`, `CanPreviousPage`, `CanNextPage`.
