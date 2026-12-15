# StoreSync App (Flutter)

App mobile do StoreSync (Android primeiro); a mesma base vira Flutter Web e substitui o desktop.
Faz **tudo** o que o desktop faz. Interface em pt-BR, moeda R$.

## Comandos

```bash
flutter pub get
flutter test                       # unit + widget tests
flutter analyze                    # deve ficar sem avisos
flutter run -d windows             # desenvolvimento do dia a dia (janela 420×880)
flutter run -d windows --dart-define=SS_ROTA=/dev/componentes   # abre direto numa rota (catálogo só em debug)
flutter run -d <emulador|celular>  # validação no Android ao fim de cada fase
```

API local: `docker compose up -d` na raiz do repositório. Endereço padrão:
`http://localhost:5269` (Windows/web) e `http://10.0.2.2:5269` (emulador Android).
Muda em Configurações (fica salvo no aparelho).

Windows exige Modo de Desenvolvedor ligado e o componente "ATL do C++" nas Ferramentas de
Build do Visual Studio (plugin `flutter_secure_storage`). A câmera (`mobile_scanner`) não
existe no Windows: o botão de leitura some.

## Design (fonte da verdade)

- `../design/storesync-handoff/docs/HANDOFF.md` — regras, navegação, componentes. Vale mais que o resto.
- Telas: `../design/storesync-handoff/docs/telas/<módulo>/*.dc.html` (especificação visual) e
  PNGs em `../design/StoreSync Mobile — Design system-png/`.
- Tema em `lib/theme/` (copiado do handoff): `context.ss`, `SsSpacing`, `SsRadii`, `SsMotion`,
  `SsTypography`. **Nunca** cor, raio ou espaçamento literal fora dele.
- Sem sombra de elevação nem cara de Material; dourado só como acento; uma ação principal por
  tela; toda tela com dados tem skeleton, vazio e erro; confirmação só no que é destrutivo.

## Arquitetura

- `lib/core/api` — `ApiClient` (Dio): `Accept: application/problem+json`, Bearer, refresh único
  em fila num 401, toda falha vira `ApiError { status, code, message, field, extras }`.
  `Paginated<T>` = `{ items, totalCount, limit, offset }`.
- `lib/core/auth` — tokens no armazenamento seguro; `sessaoProvider` (abrindo / sem sessão / offline / ativa)
  e `usuarioProvider`; permissões (`Modulo`, `Nivel`) vêm de `/api/users/me`. `app/guards.dart` redireciona
  (login, abertura, módulo com Nada → Início).
- `lib/core/format` — `Fmt` (moeda `R$ 1.234,56` / `−R$`, datas, CPF/CNPJ, telefone, CEP).
- `lib/core/prefs` — tema e endereço da API.
- `lib/core/providers.dart` — providers Riverpod globais (`prefsProvider` é sobrescrito no `main`).
- `lib/ui` — componentes `Ss*` do HANDOFF §4; listas paginadas com `PagedController` + `SsPagedList`.
- `lib/app` — `router.dart` (todas as rotas do HANDOFF §5; abas num `StatefulShellRoute`,
  detalhes/formulários/PDV no navegador raiz, por cima da barra), `shell.dart` (barra inferior),
  `em_breve.dart` (provisória das rotas ainda não feitas), `catalogo.dart` (`/dev/componentes`).
- `lib/features/<modulo>/{data,state,ui}` — chamadas, estado (Notifiers) e telas.

Estado com Riverpod 3 (sem codegen); rotas com `go_router`; modelos com `fromJson` escritos à mão
(`core/json.dart` lê números e datas com tolerância). A retentativa automática do Riverpod fica
desligada (`semRetentativa` no `ProviderScope`): erro aparece com "Tentar novamente".

Testes de tela: `test/fakes.dart` (`FakeApi` por rota, `pumpApp` sobe o app inteiro com tokens e
preferências em memória) e `test/fixtures.dart` (JSON real da API). Depois de `enterText` num campo
que habilita botão, dê `pump()` antes de tocar. `pumpApp(overrides: …)` aceita overrides extras:
`relogioProvider` fixa a data ("hoje", "aberto há…") e `compartilharProvider` (`core/share.dart`,
folha de compartilhamento do sistema para PDF/CSV) guarda o arquivo em vez de abrir o sistema.

Caixa (`features/caixa`): `caixaAbertoProvider` (resumo, pede só Vendas; Menu/Início/PDV) e
`caixaAtualProvider` (detalhe com vendas e movimentações). Depois de abrir, fechar ou movimentar,
chame `caixaMudou(ref)`. Com o caixa aberto os totais da tabela ficam zerados: sangrias e
suprimentos saem das movimentações.

PDV (`features/vendas/pdv`): a venda em andamento é o `rascunhoProvider` (uma por aparelho, salva no
`shared_preferences` a cada mudança; ids gerados no app com `novoId()`). `FinalizadorVenda` envia e finaliza
conferindo antes o que já está no servidor, então pode ser repetido depois de queda de rede sem duplicar
venda nem abater estoque duas vezes. Só apague o rascunho depois que o finalizar voltar. Testes do PDV usam
`test/features/vendas/servidor_vendas.dart` (backend de vendas em memória sobre `FakeApi.outras`, com
`derrubar`/`perderResposta` para simular a rede caindo). `leitorCodigoProvider` diz se há câmera para ler
código (falso nos testes e no Windows); `compartilharTextoProvider` compartilha o comprovante em texto.
Sheets (`showSsSheet`) abrem no navegador raiz, por cima da barra inferior.

## Regras

- TDD: teste antes da implementação (`test/` espelha `lib/`); nomes descritivos em português.
- Erro de campo: `ApiError.field` (camelCase) aparece no próprio campo do formulário.
- Erro de negócio (`duplicate`, `in_use`, `client_blocked`, …): diálogo de bloqueio ou link para
  o registro (`extras['conflictId']`). Códigos documentados em `../Planejamentos/Documentacao/`.
- Permissões: módulo com Nada some; ação sem Tudo aparece com cadeado e motivo.
- Plano das fases: F0 base → F1 componentes/shell/rotas → F2 login/início/menu/busca/config →
  F3 caixa → F4 PDV/vendas → F5 cadastros → F6 financeiro → F7 comissões → F8 acesso →
  F9 dashboards → F10 web.
