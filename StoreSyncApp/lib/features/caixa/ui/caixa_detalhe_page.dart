import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_error.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../core/share.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../data/caixa.dart';
import 'caixa_atual_page.dart';
import 'caixa_widgets.dart';

/// Caixa de um dia (`Caixa-Detalhe`). Aberto mostra a mesma tela do caixa atual.
class CaixaDetalhePage extends ConsumerWidget {
  const CaixaDetalhePage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cx = ref.watch(caixaPorIdProvider(id));
    return switch (cx) {
      AsyncData(:final value) when value.aberto => CaixaAbertoView(caixa: value),
      AsyncData(:final value) => _Fechado(caixa: value),
      AsyncError(:final error) when !cx.isLoading => Scaffold(
          appBar: const SsTopBar(title: 'Caixa'),
          body: SsErrorState(error: error is ApiError ? error : null, onRetry: () => ref.invalidate(caixaPorIdProvider(id))),
        ),
      _ => const Scaffold(appBar: SsTopBar(title: 'Caixa'), body: EsqueletoCaixa()),
    };
  }
}

class _Fechado extends ConsumerStatefulWidget {
  const _Fechado({required this.caixa});
  final Caixa caixa;

  @override
  ConsumerState<_Fechado> createState() => _FechadoState();
}

class _FechadoState extends ConsumerState<_Fechado> {
  bool _gerando = false;

  Future<void> _compartilhar() async {
    setState(() => _gerando = true);
    try {
      final arq = await ref.read(caixaApiProvider).relatorioPdf(widget.caixa.id);
      final nome = arq.fileName ?? 'Caixa_${Fmt.dataCurta(widget.caixa.abertura).replaceAll('/', '-')}.pdf';
      await ref.read(compartilharProvider)(arq.bytes, nome, 'application/pdf');
    } on ApiError catch (e) {
      if (mounted) showSsToast(context, e.message, tone: SsToastTone.error);
    } on Object {
      if (mounted) showSsToast(context, 'Não deu para compartilhar o resumo.', tone: SsToastTone.error);
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final cx = widget.caixa;
    final agora = ref.watch(relogioProvider)();
    final d = cx.diferenca ?? 0;
    final corD = corDiferenca(c, d);
    final fim = cx.fechamento == null ? '' : ' às ${Fmt.hora(cx.fechamento!)}';

    Widget coluna(String rotulo, String valor, {Color? cor}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rotulo, style: t.bodyMedium?.copyWith(color: cor ?? c.textMuted, fontSize: 13.5)),
              const SizedBox(height: SsSpacing.xxs),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(valor, style: t.titleLarge?.copyWith(fontSize: 19, color: cor ?? c.textPrimary)),
              ),
            ],
          ),
        );

    return Scaffold(
      appBar: SsTopBar(
        title: cx.titulo(agora: agora),
        subtitle: '${Fmt.dataCurta(cx.abertura)} · ${Fmt.hora(cx.abertura)}$fim',
        actions: const [StatusCaixaPill(aberto: false), SizedBox(width: SsSpacing.sm)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.xl),
        children: [
          CartaoCaixa(children: [
            Row(children: [
              coluna('Esperado', Fmt.valor(cx.saldoEsperado ?? 0)),
              coluna('Contado', Fmt.valor(cx.valorFechamento ?? 0)),
              coluna('Diferença', d.abs() < 0.005 ? Fmt.valor(0) : comSinal(d),
                  cor: SituacaoDiferenca.de(d) == SituacaoDiferenca.bateu ? null : corD),
            ]),
            if (cx.observacao != null) ...[
              const SizedBox(height: SsSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: SsSpacing.sm, vertical: SsSpacing.sm),
                decoration: BoxDecoration(color: c.surfaceSunken, borderRadius: BorderRadius.circular(SsRadii.md)),
                child: Text('“${cx.observacao}”', style: t.bodyMedium?.copyWith(color: c.textSecondary)),
              ),
            ],
            const DivisorCartao(),
            ComposicaoGaveta(caixa: cx),
          ]),
          VendasPorForma(caixa: cx),
          MovimentacoesCaixa(caixa: cx),
        ],
      ),
      bottomNavigationBar: SsActionBar(
        child: SsButton.secondary(
          label: 'Compartilhar resumo do caixa',
          icon: SsIcons.compartilhar,
          loading: _gerando,
          onPressed: _compartilhar,
        ),
      ),
    );
  }
}
