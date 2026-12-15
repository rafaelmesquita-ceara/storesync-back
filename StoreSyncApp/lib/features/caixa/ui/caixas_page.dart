import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../data/caixa.dart';
import 'caixa_widgets.dart';

final resumoCaixasProvider =
    FutureProvider.autoDispose.family<ResumoCaixas, FiltroCaixas>((ref, f) => ref.watch(caixaApiProvider).resumo(f));

/// "Dezembro" (ano atual) ou "Dezembro de 2025".
String nomeMes(DateTime m, {required DateTime agora}) {
  final nome = DateFormat('MMMM', 'pt_BR').format(m);
  final cap = nome[0].toUpperCase() + nome.substring(1);
  return m.year == agora.year ? cap : '$cap de ${m.year}';
}

/// Lista de caixas (`Caixa-Lista`): mês, Todos/Aberto/Com diferença e o resumo do filtro.
class CaixasPage extends ConsumerStatefulWidget {
  const CaixasPage({super.key});

  @override
  ConsumerState<CaixasPage> createState() => _CaixasPageState();
}

class _CaixasPageState extends ConsumerState<CaixasPage> {
  late final DateTime _agora = ref.read(relogioProvider)();
  late final PagedController<Caixa, FiltroCaixas> _lista = PagedController(
    fetch: (f, limit, offset) => ref.read(caixaApiProvider).lista(f, limit, offset),
    filtro: FiltroCaixas(mes: DateTime(_agora.year, _agora.month)),
  );

  @override
  void dispose() {
    _lista.dispose();
    super.dispose();
  }

  FiltroCaixas get _filtro => _lista.filtro;

  void _filtrar(FiltroCaixas f) {
    setState(() {});
    _lista.setFiltro(f);
  }

  Future<void> _escolherMes() async {
    final meses = [for (var i = 0; i < 12; i++) DateTime(_agora.year, _agora.month - i)];
    final r = await showSsOptions<DateTime?>(
      context,
      title: 'Mês de abertura',
      selected: _filtro.mes,
      options: [
        for (final m in meses) SsOption(m, nomeMes(m, agora: _agora)),
        const SsOption(null, 'Todos os meses'),
      ],
    );
    if (r == null || r.value == _filtro.mes) return;
    _filtrar(FiltroCaixas(mes: r.value, status: _filtro.status));
  }

  @override
  Widget build(BuildContext context) {
    final f = _filtro;
    return Scaffold(
      appBar: const SsTopBar(title: 'Caixas'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(resumoCaixasProvider(f));
          await _lista.refresh();
        },
        child: SsPagedList<Caixa, FiltroCaixas>(
          controller: _lista,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: SsSpacing.xs),
              SsChipBar(children: [
                SsFilterChip(
                  label: f.mes == null ? 'Todos os meses' : nomeMes(f.mes!, agora: _agora),
                  selected: true,
                  style: SsChipStyle.tint,
                  dropdown: true,
                  onTap: _escolherMes,
                ),
                for (final (s, rotulo) in const [
                  (StatusFiltroCaixa.todos, 'Todos'),
                  (StatusFiltroCaixa.aberto, 'Aberto'),
                  (StatusFiltroCaixa.comDiferenca, 'Com diferença'),
                ])
                  SsFilterChip(
                    label: rotulo,
                    selected: f.status == s,
                    onTap: () => _filtrar(f.copyWith(status: s)),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.md, SsSpacing.md, SsSpacing.xs),
                child: _Resumo(filtro: f),
              ),
            ],
          ),
          empty: SsEmptyState(
            icon: SsIcons.caixa,
            title: 'Nenhum caixa neste período',
            message: f.status == StatusFiltroCaixa.todos ? 'Escolha outro mês para ver os caixas.' : 'Tente outro filtro ou outro mês.',
          ),
          itemBuilder: (context, cx, i) => _LinhaCaixa(caixa: cx, agora: _agora),
        ),
      ),
    );
  }
}

class _Resumo extends ConsumerWidget {
  const _Resumo({required this.filtro});
  final FiltroCaixas filtro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final r = ref.watch(resumoCaixasProvider(filtro)).value;

    Widget col(String rotulo, String? valor, {Color? cor, int flex = 1}) => Expanded(
          flex: flex,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rotulo, style: t.bodyMedium?.copyWith(color: c.textMuted, fontSize: 13.5)),
              const SizedBox(height: SsSpacing.xxs),
              valor == null
                  ? const SsShimmer(child: SsSkeletonBox(width: 64, height: 18))
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(valor, style: t.titleLarge?.copyWith(fontSize: 19, color: cor ?? c.textPrimary)),
                    ),
            ],
          ),
        );

    final d = r?.diferencas ?? 0;
    return SsCard(
      radius: SsRadii.xl,
      child: Row(
        children: [
          col('Caixas', r == null ? null : Fmt.inteiro(r.quantidade), flex: 2),
          col(filtro.mes == null ? 'Vendas' : 'Vendas no mês', r == null ? null : Fmt.moeda(r.totalVendas), flex: 4),
          col('Diferenças', r == null ? null : (d.abs() < 0.005 ? Fmt.valor(0) : comSinal(d)),
              cor: d.abs() < 0.005 ? null : corDiferenca(c, d), flex: 3),
        ],
      ),
    );
  }
}

class _LinhaCaixa extends StatelessWidget {
  const _LinhaCaixa({required this.caixa, required this.agora});
  final Caixa caixa;
  final DateTime agora;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final d = caixa.diferenca;
    final (String status, SsTone tom) = switch (d) {
      null => ('Aberto', SsTone.success),
      _ => switch (SituacaoDiferenca.de(d)) {
          SituacaoDiferenca.bateu => ('Sem diferença', SsTone.neutral),
          SituacaoDiferenca.falta => ('Falta ${Fmt.moeda(d.abs())}', SsTone.danger),
          SituacaoDiferenca.sobra => ('Sobra ${Fmt.moeda(d)}', SsTone.warning),
        },
    };
    return SsListItem(
      leading: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: caixa.aberto ? c.successTint : c.surfaceRaised,
          borderRadius: BorderRadius.circular(SsRadii.md),
        ),
        child: SsIcon(SsIcons.caixa, size: 20, color: caixa.aberto ? c.success : c.textSecondary),
      ),
      title: Fmt.dataRelativa(caixa.abertura, agora: agora),
      subtitle: caixa.periodo,
      value: Fmt.moeda(caixa.totalVendas),
      status: SsBadgeText(status, tone: tom),
      onTap: () => context.push(caixa.aberto ? '/caixa/atual' : '/caixa/${caixa.id}'),
    );
  }
}
