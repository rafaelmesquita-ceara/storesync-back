# Gap backend × protótipo mobile (handoff Claude Design)

Análise de 2026-12-13: `design/storesync-handoff/docs/HANDOFF.md` comparado com
`StoreSyncBack/` (controllers, services, repositories, migrations 000–009).

**Veredito:** viável. O domínio todo já existe (vendas, itens, pagamentos, caixa,
financeiro com residual, comissões, clientes, formas de pagamento). Falta a camada de
consulta que o mobile exige (busca/filtros no servidor, agregações), algumas regras que
o design assume e o controle de acesso. Não é reescrita: são correções + endpoints novos.

Legenda: 🔴 bloqueia ou é risco · 🟠 necessário para a tela funcionar como desenhada ·
🟢 melhoria / decisão simples

---

## 1. Transversais

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| T1 🔴 | **Permissão de admin não é aplicada** | Nenhum `[Authorize(Roles=...)]`. Qualquer usuário logado cria/edita/exclui usuários (inclusive troca a senha de outro via PUT) | Policies por papel/permissão em todos os controllers sensíveis |
| T2 🔴 | **CORS** | Não configurado. Flutter Web não consegue chamar a API | `AddCors` com origens configuráveis |
| T3 🔴 | **Sessão longa no celular** | JWT de 60 min, sem refresh token | Refresh token (tabela + `POST /api/users/refresh`) ou token longo + revogação |
| T4 🟠 | **Busca, filtros e ordenação no servidor** | Todas as listas só aceitam `limit/offset`; a busca do desktop é client-side | Parâmetros `search`, filtros por módulo (ver seções) e `sort` |
| T5 🟠 | **Erros padronizados** | Texto puro; duplicidade e FK viram 500 "Erro interno" | `ProblemDetails` com `code` (ex.: `duplicate`, `blocked`), `field` e `conflictId` (o design mostra link para o registro existente) |
| T6 🟠 | **Busca global** | Não existe | `GET /api/search?q=&types=` (produtos, clientes, vendas) |
| T7 🟢 | Endpoint "eu" | Login devolve o usuário; não há `GET /api/users/me` | Criar, com permissões efetivas, para o app montar menu e barra |

## 2. Vendas / PDV

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| V1 🔴 | **Editar item não valida nada** | `UpdateSaleItemAsync` não confere estoque nem venda Aberta e grava o `TotalPrice` que o cliente manda | Revalidar estoque e status e recalcular o total no servidor (o − / + do carrinho usa esse endpoint o tempo todo) |
| V2 🟠 | **Troco só com dinheiro** | Qualquer pagamento a mais vira troco | Bloquear excedente sem pagamento em dinheiro; troco ≤ valor pago em dinheiro |
| V3 🟠 | Filtros da lista | Não há | `?from=&to=&status=&employeeId=&clientId=&search=` + totais do filtro sem canceladas |
| V4 🟠 | Cliente bloqueado | Venda aceita qualquer cliente | Rejeitar cliente Bloqueado (e Inativo, se for essa a decisão) |
| V5 🟠 | Retentativa após erro de rede | Se o finalize der certo e a resposta se perder, a nova tentativa volta com erro "não está aberta" | Finalize idempotente (se já Finalizada, responder 200 com a venda) |
| V6 🟢 | Formas no PDV | `GET /api/paymentmethods` só traz as ativas, ordenadas por nome | Ver F1–F2 |
| V7 🟢 | Comprovante | Não há | `GET /api/sales/{id}/receipt` (PDF/imagem) ou gerar no app |

## 3. Caixa

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| C1 🔴 | **Dinheiro esperado está errado** | Esperado = abertura + **todas** as vendas + suprimentos − sangrias (inclui Pix/cartão e não desconta troco) | Esperado = abertura + pagamentos em dinheiro − troco + suprimentos − sangrias |
| C2 🟠 | Resumo do caixa atual | Não há endpoint com esperado ao vivo e totais por forma de pagamento | `GET /api/caixa/aberto/resumo` |
| C3 🟠 | Sangria acima do dinheiro na gaveta | Permitida | Bloquear |
| C4 🟠 | Descrição da movimentação | Opcional | Obrigatória |
| C5 🟠 | Observação no fechamento | Não existe | Coluna `observacao` + campo no request |
| C6 🟢 | Filtros da lista | Não há | `?status=&comDiferenca=true` |
| C7 🟢 | Valor sugerido na abertura | — | Dá para tirar do último caixa fechado (`GET /api/caixa?limit=1`) |

Decisão do design "um caixa aberto por vez" = **já é assim** no back.

## 4. Financeiro

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| FN1 🟠 | Filtros e resumo | Só filtra por `type` | `?status=&from=&to=&search=` + `GET /api/finance/resumo?type=` (vencidos, hoje, 7 dias, em aberto) |
| FN2 🟠 | Exportar relatório | Não existe | `GET /api/finance/export?format=pdf|csv&...` (já existe QuestPDF para caixa/vendas) |
| FN3 🟠 | Editar título liquidado | `Update` não bloqueia | Só permitir edição de Abertos |
| FN4 🟢 | Referência do residual | Gera `"Residual de {ref}"` | Decidir: o design propõe `{ref}-R1` |
| FN5 🟢 | Erros como 500 | `KeyNotFoundException`/`InvalidOperationException`: conferir mapeamento para 404/409 | Revisar com T5 |

## 5. Cadastros

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| K1 🔴 | **Excluir categoria com produtos** | FK `ON DELETE SET NULL`: exclui e **deixa os produtos sem categoria** | Bloquear com 409 + quantidade de produtos |
| K2 🟠 | Excluir funcionário com vendas | Erro de FK vira 500 | 409 com explicação |
| K3 🟠 | **Ajuste de estoque** | Estoque é campo livre no PUT do produto; sem motivo nem histórico | `POST /api/products/{id}/stock-adjustments` (entrada/saída/definir + motivo), tabela `stock_movement`; PUT deixa de alterar estoque |
| K4 🟠 | EAN / CPF-CNPJ / e-mail / login duplicados | Viram 500 | 409 com o id do registro existente (T5); opcional `GET .../exists?` para checar enquanto digita |
| K5 🟠 | Detalhe do cliente | Sem total comprado, nº de compras nem histórico | `GET /api/clients/{id}/resumo` + vendas por cliente (V3) |
| K6 🟠 | "A receber" do cliente | `finance` não tem `client_id` | Adicionar `client_id` opcional em `finance` ou tirar o card do design |
| K7 🟠 | Formas de pagamento: listar inativas | `GET` só traz ativas; o "delete" já é soft (status 0) | `?includeInactive=true`, PATCH de status, exclusão física quando nunca usada |
| K8 🟢 | Ordem das formas no PDV | Não existe | Coluna `sort_order` + endpoint de reordenação |
| K9 🟢 | Funcionários sem usuário | Não há filtro | `GET /api/employees?semUsuario=true` |
| K10 🟢 | Estoque baixo | Limite fixo ≤ 3 no design | Filtro `?estoque=baixo|zerado`; limite global ou por produto |
| K11 🟢 | Validação de CPF | Só obrigatório; doc fala em 11 dígitos | Validar 11 dígitos (+ dígito verificador, se quiser) |

## 6. Comissões

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| CM1 🟢 | Referência sequencial | O cliente informa `Reference` | Gerar por sequence (`00034`), como venda/cliente |
| CM2 🟢 | Gerar conta a pagar | O app faz com `POST /api/finance` | Pode continuar no app ou virar um endpoint transacional (`POST /api/commissions/{id}/payable`) |

O resto (prévia, conflito de período com referência, bloqueio sem vendas, sem edição)
**já existe**.

## 7. Acesso

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| A1 🔴 | Perfis e permissões (Nada/Ver/Tudo por módulo) | Só existe `employee.role` texto (`admin`/`user`) | Tabelas `role` + `role_permission`; claim ou `GET /me` com permissões; policies (T1) |
| A2 🟠 | Usuário ativo/inativo | Não existe | Coluna `active`; login recusa inativo |
| A3 🟠 | Perfil no usuário | O papel fica no funcionário | Decidir: papel no usuário (design) ou no funcionário (hoje) |
| A4 🟠 | Política de senha | Mínimo 6 | ≥ 8, letras e números, diferente da atual |
| A5 🟠 | Trocar senha de outro | `change-password` recebe `UserId` no corpo e não confere com o token | Usar o `sub` do token; redefinição por admin num endpoint próprio |
| A6 🟢 | Usuário sem funcionário | `employee_id NOT NULL` | Design permite sem vínculo: decidir |

## 8. Início e Dashboards

| # | Item | Situação atual | O que fazer |
|---|---|---|---|
| D1 🟠 | KPIs do Início (dono e vendedor) | Não há agregação; o desktop calcula no cliente | `GET /api/dashboard/inicio` (por perfil) |
| D2 🟠 | 4 abas de dashboard | Idem | `GET /api/dashboard/{geral|vendas|estoque|financeiro}?periodo=` com comparação ao período anterior |
| D3 🟠 | **Metas** (loja e vendedor) | Não existem | Tabela de metas + tela de configuração (não desenhada) ou tirar a barra de meta |

---

## Ordem sugerida (acompanha a ordem de implementação do HANDOFF §8)

1. ✅ **Base** (branch `feature/mobile-etapa1-backend`, 2026-12-14): T2, T3, T5, T7, A5; T1 parcial
   (admin em usuários e funcionários; o resto vem com A1). Correções de risco: V1, C1 (inclusive o
   PDF do caixa), K1. Extra: o papel nunca chegava ao JWT (o funcionário era carregado depois do
   token), e o desktop deslogava no 403
   - Validado contra a API real (`docker compose up`, Postgres 16, banco zerado): 11 migrations
     aplicadas e 33 checagens de ponta a ponta OK (sessão, formato de erro, CORS, categoria,
     duplicidade, caixa com Pix × dinheiro × troco, PDF, permissões, FK)
2. ✅ **Caixa + PDV** (mesma branch, 2026-12-14): C2–C5, V2, V4, V5, K7, K8 (migration 011)
   - C2: em vez de `/resumo`, `GET /api/caixa/aberto` e `/{id}` já trazem `saldoEsperado`,
     `totalDinheiroLiquido` e `totaisPorFormaPagamento` (forma, tipo, total, quantidade; na ordem do PDV)
   - C3: sangria acima do esperado em dinheiro → 409 `insufficient_cash` (extensão `available`)
   - C4: descrição obrigatória → 400 no campo `descricao`. C5: `observacao` no fechamento (opcional; o desktop segue sem)
   - V2: Pix/cartão acima do restante → 409 `change_without_cash`; troco maior que o pago em dinheiro também
   - V4: cliente Bloqueado → 409 `client_blocked`; Inativo continua permitido (confirmado na etapa 9: só some da busca)
   - V5: finalizar venda já finalizada responde sucesso
   - K7: `GET /api/PaymentMethods?includeInactive=true`; exclusão física, 409 `payment_method_in_use`
     se já usada (aí desativa); forma inativa recusada no pagamento (`payment_method_inactive`)
   - K8: `sort_order` + `PUT /api/PaymentMethods/order` (todos os ids, na ordem)
   - Correções achadas no caminho: acréscimo da forma não somava no total da venda; mensagens de
     `ArgumentException` vinham com o sufixo "(Parameter 'x')" e sem `field` (os controllers
     interceptavam antes do handler global); valores formatados sem cultura pt-BR no container
   - Validado na API real: 26 checagens da etapa 2 + as 33 da etapa 1 OK
3. ✅ **Listas** (mesma branch, 2026-12-14): T4 em todos os módulos, V3, FN1, K9, K10, C6, T6 (migration 012)
   - Todas as listas aceitam filtros na query string (`limit`/`offset` continuam iguais; o desktop não muda).
     Busca sem diferenciar maiúsculas nem acentos (`ss_norm`); termo só com números também casa CPF/telefone
   - Vendas: `search` (referência/cliente), `from`, `to`, `status`, `employeeId`, `clientId`, `caixaId`,
     `sort` (date|-date|total|-total); itens trazem `client`. `GET /api/sales/summary`: count, total,
     ticketMedio (sem canceladas) e canceladas
   - Financeiro: `type`, `status` (repetível), `from`/`to` (vencimento), `search`, `prazo`
     (vencidos|hoje|proximos7); só em aberto → ordem de vencimento crescente.
     `GET /api/finance/summary?type=`: vencidos, hoje, próximos 7 dias, em aberto
   - Produtos: `search` (nome/código), `categoryId`, `estoque` (baixo|zerado), `sort`.
     `GET /api/products/summary`: total, baixo, zerado, limiteBaixo (`Estoque:LimiteBaixo`, padrão 3)
   - Clientes: `search` (nome, código, CPF/CNPJ, telefone, e-mail), `status`, `sort`.
     Funcionários: `search`, `semUsuario=true`. Categorias: `search` + `productCount` em cada item.
     Comissões: `employeeId`, `search`, `from`/`to`. Usuários: `search` (login/funcionário) + `employee`
   - Caixa: `status`, `comDiferenca=true`, `from`/`to`; o caixa aberto traz `totalVendas` ao vivo
     (antes vinha 0 até fechar). `GET /api/caixa/summary`: count, totalVendas, diferencas
   - `GET /api/search?q=&types=products,clients,sales&limit=5` (mín. 2 caracteres; máx. 20 por tipo)
   - Filtro inválido → 400 com `field` (`sort`, `status`, `from`, `prazo`, `estoque`, `types`...)
   - Validado na API real: 41 checagens da etapa 3 + etapas 1 e 2 OK
4. ✅ **Cadastros** (mesma branch, 2026-12-14): K2, K3, K4, K5 (migration 013). K6 decidido na etapa 9; K7/K8 saíram na etapa 2
   - K3: tabela `stock_movement` (histórico com estoque antes/depois). `POST /api/products/{id}/stock-adjustments`
     (`tipo` entrada|saida|definir, `quantidade`, `motivo` obrigatório, `observacao`) → 409 `negative_stock`
     (extensão `available`) se ficaria negativo; aplica travando a linha do produto.
     `GET .../stock-movements` (vendas com a referência, cancelamentos, ajustes com o usuário, estoque inicial)
     e `GET .../sales-summary?dias=30`. Vendas antigas foram importadas para o histórico pela migration
   - Desktop: o PUT do produto continua mudando o estoque, mas agora vira o movimento "Edição do cadastro"; o
     UPDATE do produto não grava mais `stock_quantity` (não apaga baixa de venda concorrente)
   - K4: código/EAN, nome de categoria (sem diferenciar maiúsculas), CPF/CNPJ (só dígitos), e-mail de cliente,
     CPF de funcionário e login → 409 `duplicate` com `field`, `conflictId`, `conflictName`, `conflictReference`
     ("Este CPF já é de Ana Souza · CLI00012."). `GET .../exists` em products (reference), categories (name),
     clients (cpfCnpj ou email), employees (cpf), users (login), todos com `excludeId`
   - K2: funcionário com vendas → 409 `employee_has_sales` (ou `employee_has_commissions`) com `salesCount`,
     `userId` e `userLogin` para o app oferecer tirar o acesso
   - K5: `GET /api/clients/{id}/summary` (totalComprado, compras, ticketMedio, ultimaCompra; `aReceber`, nulo
     até K6). A lista de vendas passou a trazer `itemsCount` e `paymentMethodsLabel` ("Pix + Dinheiro")
   - Validado na API real: 35 checagens da etapa 4 + etapas 1–3 OK
5. ✅ **Financeiro** (mesma branch, 2026-12-14): FN2, FN3, FN5 — FN4 decidido na etapa 9
   - FN3: editar, excluir ou liquidar título que não está Aberto → 409 `finance_not_open` (com `status`).
     Antes era possível liquidar duas vezes o mesmo título (bug). Cancelar liquidação de título aberto →
     409 `finance_not_settled`; com residual vinculado → 409 `finance_has_residual` com `residualId` e
     `residualReference`. Valor maior que o título → 400 no campo `settledAmount`
   - Prévia da liquidação para a tela de confirmação: `GET /api/finance/{id}/settle-preview?amount=`
     (status resultante, residual, referência e o texto "Liquidar R$ 1.500,00 e gerar residual de R$ 500,00")
   - Cadeia do título: `GET /api/finance/{id}/chain` (original + residuais, a partir de qualquer elo)
   - FN2: `GET /api/finance/export/preview` (count/total com os filtros da lista) e
     `GET /api/finance/export?format=csv|pdf` (mesmos filtros; CSV com BOM e `;` para o Excel pt-BR,
     proteção contra fórmula; PDF A4 paisagem). Acima de 10.000 títulos → 409 `export_too_large`
   - FN5: controllers do financeiro sem try/catch; o desktop passa a receber 409 (antes 400) nessas regras
   - FN4: decidido na etapa 9 (`{ref}-R1`)
   - Validado na API real: 24 checagens da etapa 5 + etapas 1–4 OK
6. ✅ **Comissões** (mesma branch, 2026-12-14): CM1 (migration 014)
   - Sem `reference` no POST, o banco gera em sequência (`00001`, `00002`…) e devolve no corpo do 201.
     A sequence começa depois da maior referência só com números já existente. O desktop continua
     informando a sua (usa `COM{ref}` na conta a pagar antes de criar a comissão); até 50 caracteres
   - Códigos estáveis: período sobreposto → 409 `commission_overlap` com `conflictId` e
     `conflictReference`; sem vendas → 409 `commission_no_sales` (antes 422 sem código)
   - CM2 segue no app (`POST /api/finance`); vira endpoint transacional se o app precisar
   - Validado na API real: 12 checagens da etapa 6 + etapas 1–5 OK
7. ✅ **Acesso** (mesma branch, 2026-12-14): A1–A4, A6 e o restante de T1 (migration 015)
   - Decisão (A3/A6, conforme o design): o perfil fica no **usuário**; o usuário pode existir sem funcionário.
     `employee.role` vira só a função na loja. Migração: quem tinha funcionário `admin` virou Dono, os demais Gerente
   - A1: perfis Dono (fixo), Gerente e Vendedor com Nada/Ver/Tudo por módulo (`GET/PUT /api/profiles`).
     Filtro global confere a cada requisição: 403 `forbidden` com `module`, `required`, `level` e
     `allowedProfiles` (o app mostra o cadeado e "quem pode"); `[ApenasAdmin]` → 403 `admin_only`.
     `/me` traz `profileId`, `profileName`, `active` e `permissions`. Busca global respeita o perfil.
     Mudança de perfil vale na hora (cache de 30 s limpo ao salvar)
   - A2: `active`; inativo não entra (403 `user_inactive`), token já emitido para de valer (401) e as
     sessões caem. Último Dono ativo não pode ser rebaixado/desativado/excluído (409 `last_admin`)
   - A4: ≥ 8, letras e números, diferente da atual; erros com `field`. Redefinição pelo Dono:
     `POST /api/users/{id}/reset-password` (derruba as sessões)
   - A6: `employee_id` opcional, um usuário por funcionário (409 `employee_has_user`)
   - Desktop: funcionários passam a ser editáveis por quem tem Tudo em Cadastros (antes só admin); a
     opção "admin" do papel do funcionário não dá mais acesso; criar usuário pelo desktop gera Gerente
   - Validado na API real: 48 checagens da etapa 7 + etapas 1–6 OK
8. ✅ **Dashboards** (mesma branch, 2026-12-14): D1, D2 — D3 (metas) decidido na etapa 9
   - D1: `GET /api/dashboard/inicio`: bloco da loja só para quem vê o Financeiro (vendas de hoje × ontem
     no mesmo horário, ticket, itens, a receber hoje, a pagar vencido com dias, últimas vendas) e bloco do
     vendedor para quem tem funcionário (minhas vendas, prévia da comissão do mês, vendas abertas, acabando)
   - D2: `GET /api/dashboard/{geral|vendas|estoque|financeiro}?periodo=hoje|7d|mes|ano`: 4 indicadores
     (valor cru + texto pt-BR + variação vs. o mesmo trecho do período anterior + `goodWhen`), 1 gráfico e
     1 lista, como no design. Exige Dashboards: Ver; a aba financeiro e o "saldo previsto" exigem Financeiro
   - D3: resolvido na etapa 9
   - Achado: a fixture de testes gerava senha aleatória que às vezes não passava na política da etapa 7
     (teste intermitente); corrigida
   - Validado na API real: 31 checagens da etapa 8 + etapas 1–7 OK

9. ✅ **Decisões de produto** (mesma branch, 2026-12-14): FN4, V4, K6, D3, K10 (migration 016)
   - FN4: residual = `{ref do original}-R{n}` (NF 8790-R1, depois -R2); residuais antigos mantêm o texto
   - V4: Inativo some da busca do PDV (`GET /api/clients?paraVenda=true`), mantém histórico e pode ser
     reativado; Bloqueado aparece com aviso e a venda é recusada (409 `client_blocked`)
   - K6: `finance.client_id` opcional (só a receber; o residual herda). Resumo do cliente traz `aReceber`;
     filtro `clientId` no financeiro e na exportação; coluna Cliente no CSV. Contas antigas ficam sem cliente
   - D3: meta diária da loja em `/api/settings` (só o Dono altera) e meta por vendedor (`employee.dailyGoal`),
     iguais todos os dias; o Início traz as duas
   - K10: `product.minStock` opcional; sem ele vale o padrão da loja (`estoqueLimiteBaixo` em `/api/settings`, 3)
   - Desktop: não edita meta, mínimo nem cliente do título, mas preserva os valores ao salvar
   - Validado na API real: 31 checagens da etapa 9 + etapas 1–8 OK

## Decisões de produto pendentes

Nenhuma. Todas foram fechadas na etapa 9.
