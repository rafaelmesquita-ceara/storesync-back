import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_error.dart';
import '../../core/auth/session.dart';
import '../../core/auth/usuario.dart';
import '../../core/format/busca_texto.dart';
import '../../core/format/formatters.dart';
import '../../core/json.dart';
import '../../core/providers.dart';
import '../../theme/ss_theme.dart';
import '../../ui/ui.dart';
import '../caixa/data/caixa.dart';
import '../clientes/data/cliente_resumo.dart';
import '../produtos/data/produto_resumo.dart';
import '../vendas/data/venda_resumo.dart';
import '../vendas/ui/venda_tile.dart';
import 'busca_catalogo.dart';

enum _Filtro {
  tudo('Tudo'),
  telas('Telas'),
  produtos('Produtos'),
  clientes('Clientes'),
  vendas('Vendas');

  const _Filtro(this.rotulo);
  final String rotulo;

  String? get tipoApi => switch (this) {
        produtos => 'products',
        clientes => 'clients',
        vendas => 'sales',
        _ => null,
      };
}

class _Resultado {
  const _Resultado({this.produtos = const [], this.clientes = const [], this.vendas = const []});
  final List<ProdutoResumo> produtos;
  final List<ClienteResumo> clientes;
  final List<VendaResumo> vendas;
}

/// Busca global (`Shell-Busca`): ações, telas, produtos, clientes e vendas.
class BuscaPage extends ConsumerStatefulWidget {
  const BuscaPage({super.key});

  @override
  ConsumerState<BuscaPage> createState() => _BuscaPageState();
}

class _BuscaPageState extends ConsumerState<BuscaPage> {
  String _q = '';
  _Filtro _filtro = _Filtro.tudo;
  _Resultado _res = const _Resultado();
  bool _carregando = false;
  ApiError? _erro;
  int _geracao = 0;

  bool _apiPermitida(Usuario u) => u.pode(Modulo.cadastros) || u.pode(Modulo.vendas);

  Future<void> _buscar() async {
    final g = ++_geracao;
    final q = _q.trim();
    final u = ref.read(usuarioProvider);
    if (q.length < 2 || _filtro == _Filtro.telas || u == null || !_apiPermitida(u)) {
      setState(() {
        _res = const _Resultado();
        _carregando = false;
        _erro = null;
      });
      return;
    }
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final j = await ref.read(apiClientProvider).get('/api/search', query: {
        'q': q,
        'types': _filtro.tipoApi,
        'limit': _filtro == _Filtro.tudo ? 5 : 20,
      });
      if (g != _geracao || !mounted) return;
      final m = (j as Map).cast<String, Object?>();
      setState(() {
        _res = _Resultado(
          produtos: lista(m['products']).map(ProdutoResumo.fromJson).toList(),
          clientes: lista(m['clients']).map(ClienteResumo.fromJson).toList(),
          vendas: lista(m['sales']).map(VendaResumo.fromJson).toList(),
        );
        _carregando = false;
      });
    } on ApiError catch (e) {
      if (g != _geracao || !mounted) return;
      setState(() {
        _erro = e;
        _carregando = false;
      });
    }
  }

  void _abrir(String rota) {
    if (raizesDeAba.contains(rota)) {
      context.go(rota);
    } else {
      context.pushReplacement(rota);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(usuarioProvider);
    if (u == null) return const Scaffold();
    final c = context.ss;
    final q = _q.trim();
    final caixaAberto = ref.watch(caixaAbertoProvider).value != null;

    final filtros = [
      _Filtro.tudo,
      _Filtro.telas,
      if (u.pode(Modulo.cadastros)) ...[_Filtro.produtos, _Filtro.clientes],
      if (u.pode(Modulo.vendas)) _Filtro.vendas,
    ];
    final locais = _filtro == _Filtro.tudo || _filtro == _Filtro.telas;
    final acoes = !locais || q.isEmpty
        ? const <ItemNavegavel>[]
        : acoesDaBusca(caixaAberto: caixaAberto).where((a) => a.permitido(u) && contem(a.rotulo, q)).toList();
    final telas = !locais || q.isEmpty ? const <ItemNavegavel>[] : telasDaBusca.where((s) => s.permitido(u) && contem(s.rotulo, q)).toList();
    bool mostra(_Filtro f) => _filtro == _Filtro.tudo || _filtro == f;
    final produtos = mostra(_Filtro.produtos) ? _res.produtos : const <ProdutoResumo>[];
    final clientes = mostra(_Filtro.clientes) ? _res.clientes : const <ClienteResumo>[];
    final vendas = mostra(_Filtro.vendas) ? _res.vendas : const <VendaResumo>[];
    final vazio = acoes.isEmpty && telas.isEmpty && produtos.isEmpty && clientes.isEmpty && vendas.isEmpty;

    Widget destaque(String s) => _Destaque(texto: s, q: q);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(SsSpacing.lg, SsSpacing.md, SsSpacing.xs, SsSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: SsSearchField(
                      hint: u.vendedor ? 'Buscar produto, preço ou cliente…' : 'Buscar telas, produtos, clientes…',
                      autofocus: true,
                      onChanged: (v) {
                        setState(() => _q = v);
                        _buscar();
                      },
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.pop(),
                    style: TextButton.styleFrom(foregroundColor: c.textSecondary),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
            SsChipBar(
              padding: const EdgeInsets.symmetric(horizontal: SsSpacing.lg),
              children: [
                for (final f in filtros)
                  SsFilterChip(
                    label: f.rotulo,
                    selected: _filtro == f,
                    onTap: () {
                      setState(() => _filtro = f);
                      _buscar();
                    },
                  ),
              ],
            ),
            SizedBox(
              height: 2,
              child: _carregando ? LinearProgressIndicator(minHeight: 2, color: c.accent, backgroundColor: Colors.transparent) : null,
            ),
            Expanded(
              child: q.isEmpty
                  ? const SsEmptyState(
                      icon: SsIcons.buscar,
                      title: 'O que você procura?',
                      message: 'Telas, ações, produtos, clientes e vendas. Digite pelo menos duas letras para buscar nos cadastros.',
                    )
                  : vazio && !_carregando && _erro == null && (q.length >= 2 || _filtro == _Filtro.telas)
                      ? SsEmptyState(icon: SsIcons.buscar, title: 'Nada encontrado para “$q”', message: 'Confira a grafia ou tente outro filtro.')
                      : ListView(
                          padding: const EdgeInsets.only(bottom: SsSpacing.xl),
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          children: [
                            if (acoes.isNotEmpty) ...[
                              const _Secao('Ações'),
                              for (final a in acoes)
                                _AcaoCard(icone: a.icone, titulo: destaque(a.rotulo), onTap: () => _abrir(a.rota)),
                            ],
                            if (telas.isNotEmpty) ...[
                              const _Secao('Telas'),
                              for (final (i, s) in telas.indexed)
                                _TelaRow(
                                  icone: s.icone,
                                  titulo: destaque(s.rotulo),
                                  grupo: s.grupo,
                                  divider: i < telas.length - 1,
                                  onTap: () => _abrir(s.rota),
                                ),
                            ],
                            if (_erro != null)
                              Padding(
                                padding: const EdgeInsets.all(SsSpacing.lg),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text('Não deu para buscar nos cadastros agora.',
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.danger)),
                                    ),
                                    TextButton(onPressed: _buscar, child: const Text('Tentar de novo')),
                                  ],
                                ),
                              ),
                            if (produtos.isNotEmpty) ...[
                              const _Secao('Produtos'),
                              for (final (i, p) in produtos.indexed)
                                _Lado(
                                  child: SsListItem(
                                    leading: const SsAvatar.icon(SsIcons.produto),
                                    title: p.nome,
                                    titleWidget: destaque(p.nome),
                                    subtitle: p.semEstoque
                                        ? 'Sem estoque'
                                        : [?p.codigo, '${Fmt.inteiro(p.estoque)} em estoque'].join(' · '),
                                    subtitleColor: p.semEstoque ? c.danger : null,
                                    value: Fmt.moeda(p.preco),
                                    divider: i < produtos.length - 1,
                                    onTap: () => _abrir('/produtos/${p.id}'),
                                  ),
                                ),
                            ],
                            if (clientes.isNotEmpty) ...[
                              const _Secao('Clientes'),
                              for (final (i, cl) in clientes.indexed)
                                _Lado(
                                  child: SsListItem(
                                    leading: SsAvatar.initials(cl.nome),
                                    title: cl.nome,
                                    titleWidget: destaque(cl.nome),
                                    subtitle: [?cl.codigo, if (cl.telefone != null) Fmt.telefone(cl.telefone)].join(' · '),
                                    trailing: SsBadgeText(cl.status.rotulo, tone: cl.status.tom),
                                    divider: i < clientes.length - 1,
                                    onTap: () => _abrir('/clientes/${cl.id}'),
                                  ),
                                ),
                            ],
                            if (vendas.isNotEmpty) ...[
                              const _Secao('Vendas'),
                              for (final (i, v) in vendas.indexed)
                                _Lado(
                                  child: VendaTile(
                                    venda: v,
                                    mostrarData: true,
                                    divider: i < vendas.length - 1,
                                    onTap: () => _abrir('/vendas/${v.id}'),
                                  ),
                                ),
                            ],
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Texto com as ocorrências de [q] em dourado.
class _Destaque extends StatelessWidget {
  const _Destaque({required this.texto, required this.q});
  final String texto;
  final String q;

  @override
  Widget build(BuildContext context) {
    final faixas = faixasDe(texto, q);
    if (faixas.isEmpty) return Text(texto);
    final cor = context.ss.accent;
    final spans = <TextSpan>[];
    var i = 0;
    for (final (a, b) in faixas) {
      if (a > i) spans.add(TextSpan(text: texto.substring(i, a)));
      spans.add(TextSpan(text: texto.substring(a, b), style: TextStyle(color: cor)));
      i = b;
    }
    if (i < texto.length) spans.add(TextSpan(text: texto.substring(i)));
    return Text.rich(TextSpan(children: spans), maxLines: 1, overflow: TextOverflow.ellipsis);
  }
}

class _Secao extends StatelessWidget {
  const _Secao(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: SsSpacing.lg),
        child: SsSectionLabel(texto),
      );
}

class _Lado extends StatelessWidget {
  const _Lado({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: SsSpacing.lg - SsSpacing.screen), child: child);
}

class _AcaoCard extends StatelessWidget {
  const _AcaoCard({required this.icone, required this.titulo, required this.onTap});
  final SsIconData icone;
  final Widget titulo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(SsSpacing.lg, 0, SsSpacing.lg, SsSpacing.xs),
      child: SsCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: SsSpacing.sm + 2, vertical: SsSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.accentTint, borderRadius: BorderRadius.circular(SsRadii.sm)),
              child: SsIcon(icone, size: 20, color: c.accent),
            ),
            const SizedBox(width: SsSpacing.sm),
            Expanded(child: DefaultTextStyle.merge(style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600), child: titulo)),
            Text('Ação', style: t.bodySmall?.copyWith(color: c.textMuted)),
          ],
        ),
      ),
    );
  }
}

class _TelaRow extends StatelessWidget {
  const _TelaRow({required this.icone, required this.titulo, required this.grupo, required this.onTap, this.divider = true});
  final SsIconData icone;
  final Widget titulo;
  final String grupo;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 52,
        margin: const EdgeInsets.symmetric(horizontal: SsSpacing.lg),
        decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: c.surfaceRaised)) : null),
        child: Row(
          children: [
            SsIcon(icone, size: 22, color: c.textSecondary),
            const SizedBox(width: SsSpacing.md),
            Expanded(child: DefaultTextStyle.merge(style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600), child: titulo)),
            Text(grupo, style: t.bodySmall?.copyWith(color: c.textMuted)),
          ],
        ),
      ),
    );
  }
}
