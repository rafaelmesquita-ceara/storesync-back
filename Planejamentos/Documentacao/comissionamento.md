# Comissionamento

## Entidade: Commission

`CommissionId (Guid PK)`, `EmployeeId (FK)`, `Reference (ex: 00034; gerada se vier vazia)`, `StartDate`, `EndDate`, `CommissionRate (snapshot)`, `TotalSales`, `CommissionValue`, `Observation?`, `CreatedAt`

## Endpoints

| Método | Rota |
|---|---|
| GET | `/api/commissions` — filtros: `employeeId`, `search` (referência/funcionário), `from`/`to` |
| GET | `/api/commissions/{id}` |
| GET | `/api/commissions/calculate?employeeId=&startDate=&endDate=` |
| POST | `/api/commissions` — sem `reference` → gerada em sequência e devolvida no 201 |
| DELETE | `/api/commissions/{id}` |

## Cálculo

`CommissionValue = TotalSales × (CommissionRate / 100)` — considera vendas com status ≠ Cancelada.

## Regras

1. Sem sobreposição de período por funcionário → 409 `commission_overlap` (`conflictId`, `conflictReference`)
2. `StartDate` ≤ `EndDate`
3. Sem vendas no período → 409 `commission_no_sales`
4. Sem edição após criação; só visualizar ou excluir
5. Referência: opcional (máx. 50). Vazia → `LPAD(nextval('commission_reference_seq'), 5, '0')` (migration 014)

## Integração Financeiro

Ao confirmar, oferece gerar conta a pagar: ref `COM{Reference}`, valor = `CommissionValue`, status Aberto, tipo Pagar. Em seguida, oferece liquidação imediata.

## Frontend

Menu: `Movimentações → Comissões`. Grid: Referência, Funcionário, Período, Total Vendas, Taxa, Comissão. Ações: visualizar + excluir. Fluxo: preencher → Calcular (preview) → Confirmar.
