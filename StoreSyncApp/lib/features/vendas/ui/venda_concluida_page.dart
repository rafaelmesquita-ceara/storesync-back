import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../core/format/formatters.dart';
import '../../../core/share.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../data/venda.dart';
import 'comprovante.dart';

/// Venda concluída (`PDV-Concluida`): troco em destaque, resumo e "Nova venda".
class VendaConcluidaPage extends ConsumerWidget {
  const VendaConcluidaPage({super.key, required this.id, this.venda});
  final String id;

  /// Venda que o finalizar devolveu (evita buscar de novo).
  final VendaDetalhe? venda;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (venda != null) return _Conteudo(venda: venda!);
    return switch (ref.watch(vendaProvider(id))) {
      AsyncData(:final value) => _Conteudo(venda: value),
      AsyncError(:final error) => Scaffold(
          appBar: SsTopBar(title: 'Venda', onBack: () => context.go('/vendas')),
          body: SsErrorState(error: error is ApiError ? error : null, onRetry: () => ref.invalidate(vendaProvider(id))),
        ),
      _ => const Scaffold(body: Center(child: SsSkeletonList(count: 4))),
    };
  }
}

class _Conteudo extends ConsumerWidget {
  const _Conteudo({required this.venda});
  final VendaDetalhe venda;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final v = venda;
    final descontos = v.descontos;

    Widget linha(String rotulo, String valor, {bool ultima = false}) => Container(
          padding: const EdgeInsets.symmetric(vertical: SsSpacing.sm),
          decoration: BoxDecoration(border: ultima ? null : Border(bottom: BorderSide(color: c.border))),
          child: Row(
            children: [
              Text(rotulo, style: t.bodyMedium?.copyWith(color: c.textMuted)),
              const SizedBox(width: SsSpacing.sm),
              Expanded(child: Text(valor, textAlign: TextAlign.right, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
        );

    final linhas = <(String, String)>[
      ('Cliente', v.nomeCliente),
      ('Itens', [Fmt.inteiro(v.quantidadeItens), if (descontos > 0.005) 'desconto ${Fmt.moeda(descontos)}'].join(' · ')),
      for (final p in v.pagamentos) (p.dinheiro ? '${p.nome} recebido' : p.nome, Fmt.moeda(p.valor)),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/vendas');
      },
      child: Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xxl, SsSpacing.md, SsSpacing.lg),
            children: [
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.accentTint,
                    borderRadius: BorderRadius.circular(SsRadii.xl),
                    border: Border.all(color: c.accent),
                  ),
                  child: SsIcon(SsIcons.check, size: 32, color: c.accent, strokeWidth: 2.2),
                ),
              ),
              const SizedBox(height: SsSpacing.md),
              Text('Venda finalizada', textAlign: TextAlign.center, style: t.headlineSmall),
              const SizedBox(height: SsSpacing.xxs),
              Text(
                ['#${v.referencia}', Fmt.data(v.data), Fmt.hora(v.data), if (v.funcionario != null) v.funcionario!.split(' ').first].join(' · '),
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: c.textMuted),
              ),
              const SizedBox(height: SsSpacing.xs),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(Fmt.moeda(v.total), style: t.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: c.textPrimary)),
              ),
              if (v.troco > 0.005) ...[
                const SizedBox(height: SsSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: SsSpacing.lg, vertical: SsSpacing.md),
                  decoration: BoxDecoration(
                    color: c.successTint,
                    borderRadius: BorderRadius.circular(SsRadii.lg),
                    border: Border.all(color: c.success.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: Text('Troco a devolver', style: t.titleSmall?.copyWith(color: c.success))),
                      Text(Fmt.moeda(v.troco), style: t.headlineSmall?.copyWith(color: c.success, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: SsSpacing.md),
              SsCard(
                radius: SsRadii.xl,
                padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md, vertical: SsSpacing.xxs),
                child: Column(
                  children: [
                    for (var i = 0; i < linhas.length; i++) linha(linhas[i].$1, linhas[i].$2, ultima: i == linhas.length - 1),
                  ],
                ),
              ),
              const SizedBox(height: SsSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SsIcon(SsIcons.pacote, size: 16, color: c.textMuted),
                  const SizedBox(width: 6),
                  Text('Estoque atualizado', style: t.bodySmall?.copyWith(color: c.textMuted)),
                ],
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SsButton.primary(label: 'Nova venda', icon: SsIcons.mais, onPressed: () => context.go('/vendas/nova')),
                const SizedBox(height: SsSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: SsButton.secondary(
                        label: 'Comprovante',
                        icon: SsIcons.compartilhar,
                        onPressed: () => ref.read(compartilharTextoProvider)(textoComprovante(v), assunto: 'Venda #${v.referencia}'),
                      ),
                    ),
                    const SizedBox(width: SsSpacing.xs),
                    Expanded(child: SsButton.ghost(label: 'Ver detalhes', onPressed: () => context.go('/vendas/${v.id}'))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
