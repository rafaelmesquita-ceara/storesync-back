import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../core/format/formatters.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../caixa/data/caixa.dart';
import '../data/venda.dart';
import '../pdv/finalizador.dart';
import '../pdv/rascunho.dart';
import '../pdv/rascunho_controller.dart';

/// Atalhos de dinheiro: o que falta arredondado para cima em 50 e 100 (sem repetir).
List<double> atalhosDinheiro(double falta) {
  if (falta <= 0) return const [];
  final r = <double>{};
  for (final passo in const [50.0, 100.0]) {
    final v = (falta / passo).ceil() * passo;
    if (v - falta > 0.005) r.add(v);
  }
  return r.toList()..sort();
}

/// Pagamento (`PDV-Pagamento`): formas ativas, valor com atalhos, pagamentos lançados,
/// pago / falta / troco, e o finalizar que aguenta queda de conexão (`PDV-Erro`).
class PagamentoPage extends ConsumerStatefulWidget {
  const PagamentoPage({super.key});

  @override
  ConsumerState<PagamentoPage> createState() => _PagamentoPageState();
}

class _PagamentoPageState extends ConsumerState<PagamentoPage> {
  String? _formaId;
  double? _valor;
  String? _erro;
  bool _finalizando = false;

  /// Venda que acabou de finalizar: segue na tela durante a transição para a concluída.
  RascunhoVenda? _finalizada;

  RascunhoController get _ctrl => ref.read(rascunhoProvider.notifier);

  void _lancar(RascunhoVenda r, FormaPagamento f) {
    final erro = validarPagamento(r, f, _valor);
    if (erro != null) {
      setState(() => _erro = erro);
      return;
    }
    _ctrl.adicionarPagamento(f, _valor!);
    setState(() {
      _valor = null;
      _erro = null;
    });
  }

  Future<void> _finalizar() async {
    final r = ref.read(rascunhoProvider);
    if (r == null || !r.podeFinalizar || _finalizando) return;
    setState(() => _finalizando = true);
    try {
      final v = await ref.read(finalizadorProvider).finalizar(r);
      if (!mounted) return;
      _finalizada = r;
      _ctrl.descartar();
      ref.invalidate(caixaAbertoProvider);
      ref.invalidate(caixaAtualProvider);
      context.go('/vendas/concluida/${v.id}', extra: v);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _finalizando = false);
      if (!e.isNetwork) {
        showSsToast(context, e.message, tone: SsToastTone.error);
        return;
      }
      final acao = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => _ErroConexao(referencia: r.referencia),
      );
      if (!mounted) return;
      if (acao == 'guardar') {
        showSsToast(context, 'Venda guardada neste aparelho. Retome em Vendas.', tone: SsToastTone.info);
        context.go('/vendas');
      } else {
        await _finalizar();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final r = ref.watch(rascunhoProvider) ?? _finalizada;
    final formas = ref.watch(formasPagamentoProvider);

    if (r == null || r.vazio) {
      return Scaffold(
        appBar: const SsTopBar(title: 'Pagamento'),
        body: Center(
          child: SsEmptyState(
            icon: SsIcons.vender,
            title: 'Carrinho vazio',
            message: 'Adicione produtos antes de lançar o pagamento.',
            actionLabel: 'Ir para o carrinho',
            onAction: () => context.go('/vendas/nova'),
          ),
        ),
      );
    }

    final lista = formas.value ?? const <FormaPagamento>[];
    final forma = lista.where((f) => f.id == _formaId).firstOrNull ?? lista.firstOrNull;
    final n = r.quantidadeItens;

    return Scaffold(
      appBar: SsTopBar(
        title: 'Pagamento',
        subtitle: [if (r.referencia != null) '#${r.referencia}', r.cliente?.nome ?? 'Consumidor', n == 1 ? '1 item' : '$n itens'].join(' · '),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.xl),
        children: [
          _Totais(r: r),
          const SizedBox(height: SsSpacing.lg),
          Text('Forma de pagamento', style: t.titleSmall?.copyWith(color: c.textSecondary)),
          const SizedBox(height: SsSpacing.xs),
          switch (formas) {
            AsyncData(:final value) when value.isEmpty => Text('Nenhuma forma de pagamento ativa. Ative em Cadastros › Formas de pagamento.',
                style: t.bodyMedium?.copyWith(color: c.textMuted)),
            AsyncData(:final value) => GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: SsSpacing.xs,
                crossAxisSpacing: SsSpacing.xs,
                childAspectRatio: 1.25,
                children: [
                  for (final f in value)
                    _BotaoForma(
                      key: ValueKey('forma-${f.nome}'),
                      forma: f,
                      selecionada: f.id == forma?.id,
                      onTap: () => setState(() {
                        _formaId = f.id;
                        _erro = null;
                      }),
                    ),
                ],
              ),
            AsyncError(:final error) => SsErrorState(
                error: error is ApiError ? error : null,
                onRetry: () => ref.invalidate(formasPagamentoProvider),
              ),
            _ => const SsShimmer(child: SsSkeletonBox(height: 72, radius: 16)),
          },
          if (forma != null) ...[
            const SizedBox(height: SsSpacing.lg),
            Text(forma.dinheiro ? 'Valor em dinheiro' : 'Valor no ${forma.nome}', style: t.titleSmall?.copyWith(color: c.textSecondary)),
            const SizedBox(height: SsSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SsMoneyField(
                    value: _valor,
                    errorText: _erro,
                    onChanged: (v) => setState(() {
                      _valor = v;
                      _erro = null;
                    }),
                    onSubmitted: () => _lancar(r, forma),
                  ),
                ),
                const SizedBox(width: SsSpacing.xs),
                SsButton.secondary(label: 'Adicionar', expand: false, onPressed: () => _lancar(r, forma)),
              ],
            ),
            if (r.falta > 0) ...[
              const SizedBox(height: SsSpacing.sm),
              Wrap(
                spacing: SsSpacing.xs,
                runSpacing: SsSpacing.xs,
                children: [
                  SsFilterChip(label: 'Restante ${Fmt.moeda(r.falta)}', onTap: () => setState(() => _valor = r.falta)),
                  if (forma.dinheiro)
                    for (final v in atalhosDinheiro(r.falta))
                      SsFilterChip(label: 'R\$ ${Fmt.inteiro(v)}', onTap: () => setState(() => _valor = v)),
                ],
              ),
            ],
          ],
          if (r.pagamentos.isNotEmpty) ...[
            const SizedBox(height: SsSpacing.lg),
            Text('Pagamentos lançados', style: t.titleSmall?.copyWith(color: c.textSecondary)),
            for (final p in r.pagamentos)
              Container(
                constraints: const BoxConstraints(minHeight: 56),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.surfaceRaised))),
                child: Row(
                  children: [
                    _Sigla(p.forma.sigla),
                    const SizedBox(width: SsSpacing.sm),
                    Expanded(child: Text(p.nome, style: t.bodyLarge)),
                    Text(Fmt.moeda(p.valor), style: t.titleSmall),
                    SsIconButton(
                      icon: SsIcons.fechar,
                      label: 'Remover pagamento ${p.nome}',
                      size: 40,
                      plain: true,
                      onPressed: _finalizando ? null : () => _ctrl.removerPagamento(p.id),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: SsActionBar(
        child: SsButton.primary(
          label: switch (r) {
            _ when r.falta > 0.005 => 'Falta ${Fmt.moeda(r.falta)}',
            _ when r.trocoSemDinheiro => 'Troco maior que o dinheiro recebido',
            _ when r.troco > 0.005 => 'Finalizar · troco ${Fmt.moeda(r.troco)}',
            _ => 'Finalizar venda',
          },
          loading: _finalizando,
          onPressed: r.podeFinalizar ? _finalizar : null,
        ),
      ),
    );
  }
}

class _Totais extends StatelessWidget {
  const _Totais({required this.r});
  final RascunhoVenda r;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final pronto = r.falta < 0.005;
    final frac = r.total <= 0 ? 1.0 : (r.pago / r.total).clamp(0.0, 1.0);

    Widget col(String rotulo, String valor, Color? cor) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rotulo, style: t.bodySmall?.copyWith(color: c.textMuted)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(valor, style: t.titleMedium?.copyWith(color: cor ?? c.textPrimary)),
              ),
            ],
          ),
        );

    return SsCard(
      radius: SsRadii.xl,
      padding: const EdgeInsets.all(SsSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Total a pagar', style: t.bodyMedium?.copyWith(color: c.textSecondary)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(Fmt.moeda(r.total), style: t.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: c.textPrimary)),
          ),
          const SizedBox(height: SsSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(SsRadii.pill),
            child: LinearProgressIndicator(
              value: frac,
              minHeight: 6,
              backgroundColor: c.surfaceRaised,
              color: pronto ? c.success : c.accent,
            ),
          ),
          const SizedBox(height: SsSpacing.md),
          Row(
            children: [
              col('Pago', Fmt.moeda(r.pago), null),
              col('Falta', Fmt.moeda(r.falta), r.falta > 0.005 ? c.warning : c.textMuted),
              col('Troco', Fmt.moeda(r.troco), r.troco > 0.005 ? c.success : c.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class _BotaoForma extends StatelessWidget {
  const _BotaoForma({super.key, required this.forma, required this.selecionada, required this.onTap});
  final FormaPagamento forma;
  final bool selecionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final fg = selecionada ? c.accent : c.textSecondary;
    return Semantics(
      selected: selecionada,
      button: true,
      child: Material(
        color: selecionada ? c.accentTint : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SsRadii.lg),
          side: BorderSide(color: selecionada ? c.accent : c.border),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SsRadii.lg)),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(SsSpacing.xxs),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(forma.sigla, style: t.titleMedium?.copyWith(color: fg, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(forma.nome, style: t.bodySmall?.copyWith(color: fg), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sigla extends StatelessWidget {
  const _Sigla(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: BorderRadius.circular(SsRadii.sm)),
      child: Text(texto, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: c.accent, fontWeight: FontWeight.w700)),
    );
  }
}

/// "A conexão caiu ao finalizar": tenta de novo sozinho em 5 s; devolve 'tentar' ou 'guardar'.
class _ErroConexao extends StatefulWidget {
  const _ErroConexao({required this.referencia});
  final String? referencia;

  @override
  State<_ErroConexao> createState() => _ErroConexaoState();
}

class _ErroConexaoState extends State<_ErroConexao> {
  static const _espera = 5;
  int _resta = _espera;
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) {
    if (_resta <= 1) {
      _sair('tentar');
    } else {
      setState(() => _resta--);
    }
  });

  @override
  void initState() {
    super.initState();
    _timer; // Começa a contar.
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _sair(String acao) {
    _timer.cancel();
    if (mounted) Navigator.of(context).pop(acao);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final texto = t.bodyMedium?.copyWith(color: c.textSecondary, height: 1.5);
    final venda = widget.referencia == null ? 'A venda' : 'A venda #${widget.referencia}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(SsSpacing.lg, 10, SsSpacing.lg, SsSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: c.borderStrong, borderRadius: BorderRadius.circular(SsRadii.pill)),
            ),
          ),
          const SizedBox(height: SsSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.dangerTint, borderRadius: BorderRadius.circular(SsRadii.md)),
              child: SsIcon(SsIcons.semConexao, size: 24, color: c.danger),
            ),
          ),
          const SizedBox(height: SsSpacing.sm),
          Text('A conexão caiu ao finalizar', style: t.titleLarge),
          const SizedBox(height: SsSpacing.xs),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '$venda '),
              TextSpan(text: 'não foi finalizada', style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w700)),
              const TextSpan(text: ' e o estoque não mudou. Ela está guardada neste aparelho, com os itens e os pagamentos lançados.'),
            ]),
            style: texto,
          ),
          const SizedBox(height: SsSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md, vertical: SsSpacing.sm),
            decoration: BoxDecoration(color: c.surfaceSunken, borderRadius: BorderRadius.circular(SsRadii.md)),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    value: _resta / _espera,
                    strokeWidth: 2.5,
                    color: c.accent,
                    backgroundColor: c.surfaceRaised,
                  ),
                ),
                const SizedBox(width: SsSpacing.sm),
                Text('Tentando de novo em $_resta s…', style: t.bodyMedium?.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: SsSpacing.md),
          SsButton.primary(label: 'Tentar agora', onPressed: () => _sair('tentar')),
          const SizedBox(height: SsSpacing.xs),
          SsButton.ghost(label: 'Guardar e retomar depois', onPressed: () => _sair('guardar')),
        ],
      ),
    );
  }
}
