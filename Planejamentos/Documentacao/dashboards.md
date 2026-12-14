# Início e Dashboards

Só leitura; agregações em `DashboardRepository` (SQL), montagem e textos em `DashboardService`.

## Endpoints

| Método | Rota | Acesso |
|---|---|---|
| GET | `/api/dashboard/inicio` | Autenticado (conteúdo depende do perfil) |
| GET | `/api/dashboard/{geral\|vendas\|estoque\|financeiro}?periodo=hoje\|7d\|mes\|ano` (padrão `mes`) | Dashboards: Ver; a aba financeiro exige também Financeiro: Ver |

## Período e comparação

O período vai do início até **agora** e é comparado com o mesmo trecho do período anterior:

| Período | Atual | Anterior | `comparisonLabel` | Gráfico |
|---|---|---|---|---|
| hoje | 00:00 → agora | ontem 00:00 → ontem no mesmo horário | vs. ontem | por hora |
| 7d | 6 dias atrás 00:00 → agora | 7 dias antes, mesmo trecho | vs. 7 dias antes | por dia (7 barras) |
| mes | dia 1 → agora | dia 1 do mês anterior → mesmo dia/hora (sem passar do fim do mês) | vs. novembro | por semana (S1 = dias 1–7…) |
| ano | 1º/jan → agora | mesmo trecho do ano anterior | vs. 2025 | por mês |

`deltaPercent` tem 1 casa e é nulo quando o anterior é zero. `goodWhen` diz se subir (`up`) ou cair (`down`) é bom. Valores vêm crus (`value`) e formatados em pt-BR (`valueText`).

## Abas (4 indicadores, 1 gráfico, 1 lista)

| Aba | Indicadores | Gráfico | Lista |
|---|---|---|---|
| geral | faturamento, vendas, ticketMedio, saldoPrevisto7d (abertos a receber − a pagar com vencimento nos próximos 7 dias; só com Financeiro) | Faturamento por período | Destaques: mais vendido, quem mais vendeu, forma mais usada (% do recebido) |
| vendas | vendas, itens, cancelamentos (cair é bom), descontos (venda + itens) | Vendas por dia da semana (Seg…Dom, quantidade) | Produtos mais vendidos |
| estoque | produtos (em N categorias), semEstoque, estoqueBaixo (mínimo do produto ou padrão da loja), valorEmEstoque (a preço de venda) — retrato de agora | Unidades vendidas por categoria (top 5 + Outras) | Repor primeiro: zerados e baixos, mais vendidos no período primeiro |
| financeiro | recebido, pago, emAtraso (abertos vencidos, os dois tipos), saldo (recebido − pago) | Saldo (recebido − pago) por período; em "hoje" uma barra, pois a liquidação guarda só a data | Próximos vencimentos (abertos a partir de hoje) |

Vendas contam só as **finalizadas**, pela `sale_date`; cancelamentos, pelas canceladas no período. O financeiro conta pela data de liquidação (`settled_at`).

## Início

- `tipo: "loja"` para quem tem Financeiro e Vendas (Ver): vendas de hoje × ontem no mesmo horário, nº de vendas, ticket médio, itens, a receber hoje (valor e títulos), a pagar vencido (valor, títulos e dias do mais antigo) e as 5 últimas vendas.
- Bloco `vendedor` para quem tem funcionário vinculado: minhas vendas hoje, total do mês, prévia da comissão (mês × taxa do funcionário), minhas vendas abertas e, com Cadastros: Ver, os produtos acabando.
- Metas (iguais todos os dias): `loja.meta` = `metaDiariaLoja` de `/api/settings` (só o Dono altera); `vendedor.meta` = `DailyGoal` do funcionário. Nula = sem meta.
- Aba estoque: `estoqueBaixo` conta pelo mínimo de cada produto ou pelo padrão da loja; a legenda é "no mínimo ou abaixo" quando algum produto tem mínimo próprio, senão "{n} un. ou menos".
