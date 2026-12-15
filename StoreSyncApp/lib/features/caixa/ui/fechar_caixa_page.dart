import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../core/auth/session.dart';
import '../../../core/auth/usuario.dart';
import '../../../core/format/formatters.dart';
import '../../../core/providers.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../acesso/sem_permissao.dart';
import '../data/caixa.dart';
import 'caixa_atual_page.dart';
import 'caixa_widgets.dart';

/// Fechar caixa (`Caixa-Fechar`): dinheiro contado × esperado, com a diferença ao vivo.
class FecharCaixaPage extends ConsumerWidget {
  const FecharCaixaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atual = ref.watch(caixaAtualProvider);
    return switch (atual) {
      AsyncData(value: final Caixa cx) => _FecharForm(caixa: cx),
      AsyncData() => const SemCaixaAberto(),
      AsyncError(:final error) when !atual.isLoading => Scaffold(
          appBar: const SsTopBar(title: 'Fechar caixa'),
          body: SsErrorState(error: error is ApiError ? error : null, onRetry: () => caixaMudou(ref)),
        ),
      _ => const Scaffold(appBar: SsTopBar(title: 'Fechar caixa'), body: EsqueletoCaixa()),
    };
  }
}

class _FecharForm extends ConsumerStatefulWidget {
  const _FecharForm({required this.caixa});
  final Caixa caixa;

  @override
  ConsumerState<_FecharForm> createState() => _FecharFormState();
}

class _FecharFormState extends ConsumerState<_FecharForm> {
  double? _contado;
  final _obs = TextEditingController();
  bool _enviando = false;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  double get _esperado => widget.caixa.saldoEsperado ?? 0;
  double? get _diferenca => _contado == null ? null : ((_contado! - _esperado) * 100).roundToDouble() / 100;

  Future<void> _fechar() async {
    final usuario = ref.read(usuarioProvider);
    if (!(usuario?.pode(Modulo.caixa, Nivel.tudo) ?? false)) {
      await avisarSemPermissao(context, acao: 'Fechar o caixa', modulo: Modulo.caixa);
      return;
    }
    final d = _diferenca!;
    final obs = _obs.text.trim();
    setState(() => _enviando = true);
    try {
      await ref.read(caixaApiProvider).fechar(
            widget.caixa.id,
            valorFechamento: _contado!,
            observacao: SituacaoDiferenca.de(d) == SituacaoDiferenca.bateu || obs.isEmpty ? null : obs,
          );
      if (!mounted) return;
      caixaMudou(ref);
      ref.invalidate(caixaPorIdProvider(widget.caixa.id));
      showSsToast(context, 'Caixa fechado');
      context.go('/caixa/${widget.caixa.id}');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      showSsToast(context, e.message, tone: SsToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final agora = ref.watch(relogioProvider)();
    final d = _diferenca;
    final situacao = d == null ? null : SituacaoDiferenca.de(d);

    return Scaffold(
      appBar: SsTopBar(title: 'Fechar caixa', subtitle: 'Aberto há ${tempoAberto(widget.caixa.abertura, agora: agora)}'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.xl),
        children: [
          SsMoneyField(
            label: 'Dinheiro contado na gaveta',
            autofocus: true,
            value: _contado,
            helperText: 'Some notas e moedas que estão na gaveta agora.',
            onChanged: (v) => setState(() => _contado = v),
          ),
          const SizedBox(height: SsSpacing.md),
          SsCard(
            radius: SsRadii.xl,
            padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md, vertical: SsSpacing.xs),
            child: Column(
              children: [
                _Linha('Esperado', Fmt.moeda(_esperado)),
                Divider(height: 1, color: c.border),
                _Linha('Contado', _contado == null ? '—' : Fmt.moeda(_contado!)),
                if (situacao != null) ...[
                  Divider(height: 1, color: c.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: SsSpacing.sm),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: corDiferenca(c, d!), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: SsSpacing.xs),
                        Expanded(
                          child: Text(situacao.rotulo, style: t.titleSmall?.copyWith(color: corDiferenca(c, d))),
                        ),
                        Text(moedaComSinal(d),
                            style: SsTypography.moneyDisplay(corDiferenca(c, d)).copyWith(fontSize: 22)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (situacao != null && situacao != SituacaoDiferenca.bateu) ...[
            const SizedBox(height: SsSpacing.md),
            SsTextField(
              label: 'Observação sobre a diferença',
              controller: _obs,
              hint: 'Opcional. Ex.: troco dado a mais',
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
          const SizedBox(height: SsSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(SsRadii.lg),
              border: Border.all(color: c.borderStrong),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('Pix e cartões (conferidos pelo sistema)', style: t.bodyMedium?.copyWith(color: c.textMuted)),
                ),
                const SizedBox(width: SsSpacing.xs),
                Text(Fmt.valor(widget.caixa.pixECartoes), style: t.titleSmall),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SsActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Depois de fechado, o caixa não pode ser reaberto.',
                textAlign: TextAlign.center, style: t.bodySmall?.copyWith(color: c.textMuted, fontSize: 13)),
            const SizedBox(height: SsSpacing.sm),
            SsButton.primary(
              label: 'Fechar caixa',
              loading: _enviando,
              onPressed: _contado == null ? null : _fechar,
            ),
          ],
        ),
      ),
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha(this.rotulo, this.valor);
  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(child: Text(rotulo, style: t.bodyMedium?.copyWith(color: c.textMuted, fontSize: 14.5))),
          Text(valor, style: t.titleSmall),
        ],
      ),
    );
  }
}
