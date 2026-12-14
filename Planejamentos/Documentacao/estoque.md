# Estoque

## Entidades

**Category:** `CategoryId (Guid PK)`, `Name (único, sem diferenciar maiúsculas)`, `CreatedAt`, `ProductCount` (só nas listas)

**Product:** `ProductId (Guid PK)`, `Reference (EAN/código, único)`, `Name`, `CategoryId (FK)`, `Price (decimal ≥0)`, `CostPrice`, `StockQuantity (int ≥0)`

**StockMovement** (`stock_movement`): histórico de toda mudança de estoque, com `Quantity` (com sinal), `StockBefore`, `StockAfter`, `Reason`, `Note`, `SaleId`, `UserId`. Tipos: 1 entrada, 2 saída, 3 definir total, 4 venda, 5 cancelamento de venda, 6 estoque inicial, 7 edição do cadastro

## Endpoints

- Categorias: `GET/POST /api/categories` · `GET/PUT/DELETE /api/categories/{id}` · `GET /api/categories/exists?name=`
- Produtos: `GET/POST /api/products` · `GET/PUT/DELETE /api/products/{id}` · `GET /api/products/summary` (chips) · `GET /api/products/exists?reference=`
- Estoque: `POST /api/products/{id}/stock-adjustments` · `GET /api/products/{id}/stock-movements` · `GET /api/products/{id}/sales-summary?dias=30`
- Filtros da lista: `search`, `categoryId`, `estoque` (baixo|zerado), `sort` — ver `Planejamentos/Mobile/gap-backend.md`

## Regras

- Código/EAN e nome de categoria únicos → 409 `duplicate` com `conflictId` (link para o existente)
- Estoque nunca fica negativo: ajuste que passaria de zero → 409 `negative_stock`
- Ajuste rápido exige motivo; "definir" igual ao atual é recusado
- Toda mudança gera movimento: venda (ao finalizar), cancelamento de venda finalizada, ajuste, estoque inicial no cadastro e PUT com estoque diferente (desktop)
- O UPDATE do produto não grava estoque diretamente; a mudança passa pelo movimento, com a linha do produto travada
- Estoque baixo = 1 até o mínimo do produto (`MinStock`); sem mínimo próprio, usa o padrão da loja (`GET/PUT /api/settings` → `estoqueLimiteBaixo`; sem valor salvo, `Estoque:LimiteBaixo`, 3). `MinStock = 0` desliga o aviso; negativo → 400 `minStock`. Zerado = ≤ 0
- O desktop não edita o mínimo, só o preserva ao salvar
- Não deleta categoria com produtos vinculados (409 `category_in_use`)
