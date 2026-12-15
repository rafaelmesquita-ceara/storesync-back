import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/session.dart';
import '../../../core/auth/usuario.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../caixa/data/caixa.dart';
import '../data/venda.dart';
import '../data/venda_resumo.dart';
import '../pdv/rascunho_controller.dart';
import 'venda_tile.dart';

final resumoVendasProvider = FutureProvider.autoDispose.family<ResumoVendas, FiltroVendas>(
  (ref, f) => ref.watch(vendasApiProvider).resumo(f, ref.read(relogioProvider)()),
);

final _funcionariosProvider = FutureProvider.autoDispose<List<FuncionarioResumo>>((ref) => ref.watch(vendasApiProvider).funcionarios());

/// Lista de vendas (`Vendas-Lista`): busca, período, funcionário, status e o resumo do filtro.
class VendasPage extends ConsumerStatefulWidget {
  const VendasPage({super.key});

  @override
  ConsumerState<VendasPage> createState() => _VendasPageState();
}

class _VendasPageState extends ConsumerState<VendasPage> {
  late final PagedController<VendaResumo, FiltroVendas> _lista = PagedController(
    fetch: (f, limit, offset) => ref.read(vendasApiProvider).listar(f, ref.read(relogioProvider)(), limit, offset),
    filtro: const FiltroVendas(),
  );

  @override
  void dispose() {
    _lista.dispose();
    super.dispose();
  }

  FiltroVendas get _filtro => _lista.filtro;

  void _filtrar(FiltroVendas f) {
    if (f == _filtro) return;
    setState(() {});
    _lista.setFiltro(f);
  }

  Future<void> _periodo() async {
    final r = await showSsOptions<PeriodoVendas>(
      context,
      title: 'Período',
      selected: _filtro.periodo,
      options: [for (final p in PeriodoVendas.values) SsOption(p, p.rotulo)],
    );
    if (r != null) _filtrar(_filtro.copyWith(periodo: r.value));
  }

  Future<void> _funcionario() async {
    final List<FuncionarioResumo> lista;
    try {
      lista = await ref.read(_funcionariosProvider.future);
    } on Object {
      if (mounted) showSsToast(context, 'Não deu para carregar os funcionários.', tone: SsToastTone.error);
      return;
    }
    if (!mounted) return;
    final r = await showSsOptions<String?>(
      context,
      title: 'Funcionário',
      selected: _filtro.funcionarioId,
      options: [const SsOption(null, 'Todos'), for (final f in lista) SsOption(f.id, f.nome)],
    );
    if (r == null) return;
    _filtrar(r.value == null ? _filtro.copyWith(limparFuncionario: true) : _filtro.copyWith(funcionarioId: r.value, funcionario: r.label));
  }

  @override
  Widget build(BuildContext context) {
    final f = _filtro;
    final caixa = ref.watch(caixaAbertoProvider);
    final u = ref.watch(usuarioProvider);
    final rascunho = ref.watch(rascunhoProvider);
    final podeVender = u?.pode(Modulo.vendas, Nivel.tudo) ?? false;
    final podeCaixa = u?.pode(Modulo.caixa) ?? false;

    return Scaffold(
      appBar: SsTopBar(
        title: 'Vendas',
        large: true,
        actions: [
          if (caixa.hasValue)
            SsCashStatus(aberto: caixa.value != null, onTap: podeCaixa ? () => context.push(caixa.value != null ? '/caixa/atual' : '/caixa') : null),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(resumoVendasProvider(f));
          await _lista.refresh();
        },
        child: SsPagedList<VendaResumo, FiltroVendas>(
          controller: _lista,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.sm),
                child: SsSearchField(
                  hint: 'Nº da venda, cliente ou produto',
                  onChanged: (s) => _filtrar(f.copyWith(busca: s)),
                ),
              ),
              SsChipBar(
                children: [
                  SsFilterChip(label: f.periodo.rotulo, selected: true, style: SsChipStyle.tint, dropdown: true, onTap: _periodo),
                  SsFilterChip(
                    label: 'Funcionário: ${f.funcionario ?? 'todos'}',
                    selected: f.funcionarioId != null,
                    style: SsChipStyle.tint,
                    dropdown: true,
                    onTap: _funcionario,
                  ),
                ],
              ),
              const SizedBox(height: SsSpacing.xs),
              SsChipBar(
                children: [
                  SsFilterChip(label: 'Todas', selected: f.status == null, onTap: () => _filtrar(f.copyWith(limparStatus: true))),
                  for (final (s, rotulo) in const [
                    (StatusVenda.aberta, 'Abertas'),
                    (StatusVenda.finalizada, 'Finalizadas'),
                    (StatusVenda.cancelada, 'Canceladas'),
                  ])
                    SsFilterChip(
                      label: rotulo,
                      selected: f.status == s,
                      onTap: () => _filtrar(f.copyWith(status: s)),
                    ),
                ],
              ),
              if (rascunho != null && !rascunho.vazio && podeVender)
                Padding(
                  padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.md, SsSpacing.md, 0),
                  child: _VendaGuardada(itens: rascunho.quantidadeItens, total: rascunho.total, onContinuar: () => context.push('/vendas/nova')),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.md, SsSpacing.md, SsSpacing.xs),
                child: _Resumo(filtro: f),
              ),
            ],
          ),
          empty: SsEmptyState(
            icon: SsIcons.vendas,
            title: 'Nenhuma venda',
            message: f.periodo == PeriodoVendas.hoje && f.status == null && f.busca.isEmpty
                ? 'As vendas de hoje aparecem aqui.'
                : 'Tente outro período ou filtro.',
            actionLabel: podeVender ? 'Nova venda' : null,
            onAction: podeVender ? () => context.push('/vendas/nova') : null,
          ),
          itemBuilder: (context, v, i) =>
              VendaTile(venda: v, mostrarData: f.periodo != PeriodoVendas.hoje, onTap: () => context.push('/vendas/${v.id}')),
        ),
      ),
    );
  }
}

class _VendaGuardada extends StatelessWidget {
  const _VendaGuardada({required this.itens, required this.total, required this.onContinuar});
  final int itens;
  final double total;
  final VoidCallback onContinuar;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return SsCard(
      color: c.accentTint,
      borderColor: c.accent.withValues(alpha: 0.5),
      padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.sm, SsSpacing.sm, SsSpacing.sm),
      child: Row(
        children: [
          SsIcon(SsIcons.vender, size: 22, color: c.accent),
          const SizedBox(width: SsSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Venda guardada neste aparelho', style: t.titleSmall),
                Text('${itens == 1 ? '1 item' : '$itens itens'} · ${Fmt.moeda(total)}', style: t.bodySmall?.copyWith(color: c.textMuted)),
              ],
            ),
          ),
          SsButton.primary(label: 'Continuar', expand: false, height: 40, onPressed: onContinuar),
        ],
      ),
    );
  }
}

class _Resumo extends ConsumerWidget {
  const _Resumo({required this.filtro});
  final FiltroVendas filtro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final res = ref.watch(resumoVendasProvider(filtro));
    final r = res.value;
    // Sem resumo (erro): traço no lugar do valor, sem skeleton infinito.
    final falhou = r == null && res.hasError;

    Widget col(String rotulo, String? valor, {int flex = 1}) => Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: t.bodyMedium?.copyWith(color: c.textMuted, fontSize: 13.5)),
          const SizedBox(height: SsSpacing.xxs),
          valor == null && falhou
              ? Text('—', style: t.titleLarge?.copyWith(fontSize: 19, color: c.textMuted))
              : valor == null
              ? const SsShimmer(child: SsSkeletonBox(width: 64, height: 18))
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(valor, style: t.titleLarge?.copyWith(fontSize: 19, color: c.textPrimary)),
                ),
        ],
      ),
    );

    return SsCard(
      radius: SsRadii.xl,
      child: Row(
        children: [
          col('Vendas', r == null ? null : Fmt.inteiro(r.quantidade), flex: 2),
          col('Total do filtro', r == null ? null : Fmt.moeda(r.total), flex: 4),
          col('Ticket médio', r == null ? null : Fmt.moeda(r.ticketMedio), flex: 3),
        ],
      ),
    );
  }
}
