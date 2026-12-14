# StoreSync Mobile — Prompts para o Claude Design

Sequência de prompts para prototipar o app (Flutter, mobile primeiro, depois Flutter Web
substituindo o desktop). Rodar **na ordem**: o Prompt 1 define a linguagem visual e a
navegação; os demais reutilizam o que foi aprovado.

| # | Etapa | Saída esperada |
|---|---|---|
| 1 | Direção visual + design system + navegação | 2 direções → escolher 1, tokens, componentes, shell |
| 2 | Vendas / PDV | Fluxo completo de venda |
| 3 | Caixa + Financeiro | Abertura/fechamento, contas a pagar/receber, liquidação |
| 4 | Cadastros | Produtos, categorias, clientes, funcionários, formas de pagamento |
| 5 | Comissões + Acesso + Configurações | Cálculo de comissão, usuários, perfis, senha |
| 6 | Dashboards + layout desktop/web | Indicadores e adaptação para tela grande |

---

## Prompt 1 — Direção visual, design system e navegação

```
Vou construir o StoreSync, um ERP para lojas de pequeno porte no Brasil (vendas/PDV,
caixa, estoque, financeiro, comissões, clientes, funcionários, usuários). O app será
feito em Flutter: primeiro mobile (iOS/Android) e, depois, a mesma base em Flutter Web
vai substituir a versão desktop. O app mobile precisa fazer TUDO o que o desktop faz,
porque o lojista pode não ter um computador. Os usuários são o dono da loja (gestão,
financeiro) e o vendedor (vendas, consulta de estoque). Idioma: português (BR), moeda R$.

OBJETIVO DESTA ETAPA
Definir a linguagem visual, o design system e a arquitetura de navegação. As telas de
cada módulo virão depois.

IDENTIDADE (manter a marca atual)
- Logo: ícone line-art dourado (pessoa, cifrão, carrinho, loja) e a palavra
  "StoreSync" em creme, sans-serif geométrica fina
- Dourado da marca: #EBC75A. Fundo da marca: marrom quase preto, quente (#1E1914).
  Creme: #F3F3E6
- Status: sucesso #16A34A, erro #DC2626, alerta #D97706. Laranja #FF5722 só como
  acento raro
- Tema escuro como padrão. Também quero o tema claro (creme/off-white quente, com o
  dourado escurecido para dar contraste)

ESTILO
- Original e moderno. NÃO quero cara de Material Design padrão: nada de FAB genérico,
  sombras de elevação do Material ou app bars azuis/cinzas de template
- Sóbrio e premium: superfícies em camadas de tons quentes, bordas sutis em vez de
  sombras, cantos arredondados generosos, muito respiro
- O dourado é acento: ação principal, item ativo, destaques. Não pode virar
  cor de fundo de tudo
- Tipografia com personalidade e números tabulares bem legíveis (valores em R$ são
  protagonistas num ERP)
- Ícones de traço fino, coerentes com o logo
- Microinterações discretas (transições, feedback de toque), sem exagero

PRINCÍPIOS DE UX (inegociáveis)
- Zero poluição: uma ação principal por tela. O resto vem sob demanda (bottom sheet,
  menu de contexto, seções que expandem)
- Uso com uma mão: ações importantes na metade inferior, alvo de toque de 48px ou mais
- Listas em vez de tabelas: cada item mostra 2 ou 3 informações-chave e um badge de
  status. Detalhes ficam na tela de detalhe
- Busca + filtros em chips em toda lista, com paginação infinita
- Formulários curtos, divididos em seções. Teclado certo para cada campo (numérico,
  moeda, CPF/CNPJ com máscara)
- Estados obrigatórios em toda tela: carregando (skeleton), vazio (com ação),
  erro (com tentar novamente)
- Confirmação só em ações destrutivas ou irreversíveis. O resto recebe feedback
  discreto (toast/snackbar)

ARQUITETURA DE NAVEGAÇÃO (proponha e justifique, partindo desta sugestão)
- Barra inferior com 4 destinos e um botão central de destaque "Vender":
  Início · Vendas · [Vender] · Financeiro · Menu
- "Menu" agrupa o restante: Caixa, Cadastros (Produtos, Categorias, Clientes,
  Funcionários, Formas de pagamento), Comissões, Usuários e Perfis, Configurações, Sair
- Busca global (estilo command palette) acessível do topo: encontra telas, produtos,
  clientes e vendas. É o que permite ter "tudo" no app sem poluir a navegação
- Indicador persistente e discreto do status do caixa (aberto/fechado)
- Pensar desde já na adaptação para tela grande (Flutter Web): a barra inferior vira
  sidebar/rail e as listas viram lista + painel de detalhe

ENTREGÁVEIS
1. Duas direções visuais distintas, aplicadas às mesmas 2 telas (Login e Início),
   para eu escolher uma
2. Para a direção escolhida (pode mostrar já com a que você recomendar):
   - Folha de tokens: cores (escuro e claro), tipografia, espaçamento, raios,
     bordas, opacidades, durações de animação, com nomes prontos para virar
     ThemeData/ThemeExtension no Flutter
   - Biblioteca de componentes: botões (primário, secundário, ghost, destrutivo),
     campos (texto, moeda, busca, select, data), chips de filtro, badges de status,
     item de lista, card de indicador, bottom sheet, diálogo de confirmação,
     toast, skeleton, estado vazio, barra inferior, top bar
   - Shell de navegação: Início, Menu aberto e a busca global em uso
3. Frames de celular 390x844. Mostre também o Início num frame desktop 1440x900
   para validar a adaptação
```

---

## Prompt 2 — Vendas / PDV

```
Usando o design system e a navegação aprovados, projete o módulo de Vendas/PDV.

REGRAS DE NEGÓCIO
- Venda: status Aberta, Finalizada ou Cancelada. Tem funcionário (pré-preenchido com o
  usuário logado), cliente opcional, desconto e acréscimo gerais
- Item: produto, quantidade, desconto e acréscimo por item. Não vende acima do
  estoque disponível
- Finalizar exige ao menos 1 item e pagamento(s) cobrindo o total (pode combinar
  várias formas de pagamento). Finalizar abate o estoque
- Venda nunca é excluída, só cancelada. Cancelar uma finalizada devolve o estoque
- Não edita venda Finalizada ou Cancelada

TELAS
1. Nova venda (fluxo principal, precisa ser o mais rápido do app):
   - Adicionar produto por busca (nome/código) ou leitura de código de barras pela
     câmera
   - Carrinho: alterar quantidade com poucos toques, deslizar para remover, editar
     desconto/acréscimo do item num bottom sheet
   - Total sempre visível e fixo embaixo, com o botão "Pagamento"
   - Vincular cliente (opcional) e desconto/acréscimo geral sem poluir a tela
2. Pagamento: escolher forma(s), dividir valor, ver quanto falta e o troco,
   finalizar
3. Venda concluída: confirmação com resumo e ações (nova venda, compartilhar
   comprovante)
4. Lista de vendas: busca, filtros (período, status, funcionário), totais do filtro
5. Detalhe da venda: itens, pagamentos, cliente, funcionário. Ação de cancelar com
   confirmação. Vendas Abertas podem ser retomadas
6. Estados: produto sem estoque, caixa fechado (exigir abertura antes de vender),
   erro de conexão no meio da venda
```

---

## Prompt 3 — Caixa e Financeiro

```
Usando o design system aprovado, projete os módulos Caixa e Financeiro.

CAIXA
- Abrir caixa (valor inicial), lançar movimentações (sangria/suprimento, com
  descrição), fechar caixa (valor contado x esperado, mostrando a diferença)
- Lista de caixas com status e totais; detalhe de um caixa com as movimentações e as
  vendas por forma de pagamento

FINANCEIRO (contas a pagar e a receber)
- Título: referência, descrição, valor, vencimento, tipo (Pagar/Receber),
  status (Aberto, Liquidado, Liquidado parcialmente), tipo de título
  (Original/Residual, com vínculo ao original)
- Liquidar: informar valor e observação. Valor menor que o total = liquidação
  parcial, e o sistema gera automaticamente um título Residual com o restante
  (deixe isso claro na interface antes de confirmar)
- Cancelar liquidação (bloqueado se o residual ainda existir: explique o motivo)
- Só exclui títulos Abertos
- Exportar relatório (período, tipo, status)

TELAS
1. Visão do Financeiro: alternância Pagar/Receber, resumo (vencidos, vence hoje,
   próximos 7 dias, total em aberto), lista com filtros
2. Detalhe do título, com histórico/vínculo original ↔ residual
3. Novo/editar título
4. Liquidar (bottom sheet ou tela), com prévia do residual
5. Exportar relatório
6. Telas do Caixa: abrir, movimentação, fechar, lista, detalhe
```

---

## Prompt 4 — Cadastros

```
Usando o design system aprovado, projete os Cadastros. Mantenha um padrão único
(lista → detalhe → formulário) reutilizável em todos.

1. Produtos: código/EAN (com leitura pela câmera), nome, categoria, preço, estoque.
   Lista com destaque para estoque baixo/zerado. Ajuste rápido de estoque
2. Categorias: nome único. Não exclui categoria com produtos (explique e mostre
   quantos produtos)
3. Clientes: código automático (CLI00001), nome, CPF/CNPJ, telefone, e-mail,
   endereço completo (CEP, cidade, UF), status (Ativo, Inativo, Bloqueado).
   Detalhe com histórico de compras e ações rápidas (ligar, WhatsApp, e-mail)
4. Funcionários: nome, CPF, perfil, % de comissão (0–100), usuário de sistema
   vinculado (0 ou 1). Não exclui funcionário com vendas
5. Formas de pagamento

Para cada um: lista com busca, estado vazio, formulário de criação/edição, erro de
duplicidade (ex.: CPF/CNPJ ou e-mail já cadastrado) e confirmação de exclusão.
```

---

## Prompt 5 — Comissões, Acesso e Configurações

```
Usando o design system aprovado, projete:

COMISSÕES
- Fluxo em etapas: escolher funcionário e período → Calcular (prévia: total de
  vendas, taxa, valor da comissão) → Confirmar
- Regras: sem sobreposição de período para o mesmo funcionário (mostrar a
  referência em conflito), início ≤ fim, bloqueia se não houver vendas no período,
  não edita depois de criada (só visualizar ou excluir)
- Depois de confirmar: oferecer gerar a conta a pagar (ref. COM{referência}) e, em
  seguida, oferecer a liquidação imediata
- Lista de comissões e detalhe

ACESSO
- Usuários: lista, criar/editar (login único, funcionário vinculado), excluir.
  Só admin gerencia
- Perfis/papéis
- Alterar a própria senha (pede a senha atual)
- Como a interface se comporta para um usuário sem permissão (esconder ou
  desabilitar com explicação)

CONFIGURAÇÕES
- Tema (escuro/claro/sistema), servidor/URL da API, sobre o app, sair
```

---

## Prompt 6 — Dashboards e adaptação desktop/web

```
Usando o design system aprovado, projete:

1. Dashboards (mobile): Visão geral, Vendas, Estoque, Financeiro. Poucos
   indicadores, os que mais importam, com comparação ao período anterior, gráficos
   simples e legíveis no celular e filtro de período. O Início deve mostrar um
   resumo diferente para dono e vendedor
2. Adaptação para Flutter Web/desktop (1440x900 e 1024x768) das telas: Início,
   Nova venda, Financeiro e Lista de produtos
   - Sidebar no lugar da barra inferior
   - Lista + painel de detalhe lado a lado
   - Atalhos de teclado visíveis (ex.: F1 novo, F5 recarregar, Esc cancelar)
   - Densidade um pouco maior sem perder a clareza
```
