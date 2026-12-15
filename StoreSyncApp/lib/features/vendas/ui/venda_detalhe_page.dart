import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_error.dart';
import '../../../core/auth/session.dart';
import '../../../core/auth/usuario.dart';
import '../../../core/format/formatters.dart';
import '../../../core/share.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../../caixa/data/caixa.dart';
import '../data/venda.dart';
import '../data/venda_resumo.dart';
import '../pdv/rascunho.dart';
import '../pdv/rascunho_controller.dart';
import 'comprovante.dart';
import 'venda_tile.dart';

/// Detalhe da venda (`Vendas-Detalhe`): itens, totais, pagamentos; cancelar (`Vendas-Cancelar`)
/// e retomar a venda Aberta no PDV.
class VendaDetalhePage extends ConsumerWidget {
  const VendaDetalhePage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(vendaProvider(id))) {
      AsyncData(:final value) => _Detalhe(venda: value),
      AsyncError(:final error) => Scaffold(
          appBar: const SsTopBar(title: 'Venda'),
          body: SsErrorState(
            error: error is ApiError ? error : null,
            title: error is ApiError && error.isNotFound ? 'Venda não encontrada' : null,
            onRetry: () => ref.invalidate(vendaProvider(id)),
          ),
        ),
      _ => const Scaffold(appBar: SsTopBar(title: 'Venda'), body: SsSkeletonList(count: 5)),
    };
  }
}

class _Detalhe extends ConsumerStatefulWidget {
  const _Detalhe({required this.venda});
  final VendaDetalhe venda;

  @override
  ConsumerState<_Detalhe> createState() => _DetalheState();
}

class _DetalheState extends ConsumerState<_Detalhe> {
  bool _ocupado = false;

  VendaDetalhe get v => widget.venda;

  Future<void> _cancelar() async {
    final n = v.quantidadeItens;
    final ok = await showSsConfirm(
      context,
      title: 'Cancelar a venda #${v.referencia}?',
      consequences: [
        n == 1 ? 'O item volta para o estoque.' : 'Os $n itens voltam para o estoque.',
        if (v.status == StatusVenda.finalizada) 'O valor de ${Fmt.moeda(v.total)} sai do caixa e dos totais.',
        'Não dá para desfazer.',
      ],
      confirmLabel: 'Cancelar venda',
      cancelLabel: 'Manter venda',
    );
    if (!ok || !mounted) return;
    setState(() => _ocupado = true);
    try {
      await ref.read(vendasApiProvider).cancelar(v.id);
      if (!mounted) return;
      // A venda em andamento no aparelho era esta? Sai dele também.
      if (ref.read(rascunhoProvider)?.id == v.id) ref.read(rascunhoProvider.notifier).descartar();
      ref.invalidate(vendaProvider(v.id));
      ref.invalidate(caixaAbertoProvider);
      ref.invalidate(caixaAtualProvider);
      showSsToast(context, 'Venda #${v.referencia} cancelada');
    } on ApiError catch (e) {
      if (mounted) showSsToast(context, e.message, tone: SsToastTone.error);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _retomar() async {
    final atual = ref.read(rascunhoProvider);
    if (atual != null && !atual.vazio && atual.id != v.id) {
      final ok = await showSsConfirm(
        context,
        title: 'Trocar a venda em andamento?',
        message: 'Já existe uma venda guardada neste aparelho (${atual.quantidadeItens} itens · ${Fmt.moeda(atual.total)}).',
        consequences: const ['Ela sai do aparelho; o que já foi ao servidor continua lá como Aberta.'],
        confirmLabel: 'Trocar',
        cancelLabel: 'Manter',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _ocupado = true);
    try {
      // Estoque de agora de cada produto, para o "+" travar no lugar certo.
      final api = ref.read(vendasApiProvider);
      final estoques = <String, int>{};
      for (final i in v.itens) {
        final achados = await api.produtos(i.codigo ?? i.nome, limit: 10);
        for (final p in achados) {
          if (p.id == i.produtoId) estoques[p.id] = p.estoque;
        }
      }
      if (!mounted) return;
      ref.read(rascunhoProvider.notifier).carregar(RascunhoVenda.deVenda(v, estoques: estoques));
      context.go('/vendas/nova');
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _ocupado = false);
        showSsToast(context, e.message, tone: SsToastTone.error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final pode = ref.watch(usuarioProvider)?.pode(Modulo.vendas, Nivel.tudo) ?? false;
    final cancelada = v.status == StatusVenda.cancelada;
    final aberta = v.status == StatusVenda.aberta;
    final mutedSmall = t.bodySmall?.copyWith(color: c.textMuted);

    Widget info(String rotulo, String valor, {bool divisor = true}) => Container(
          padding: const EdgeInsets.symmetric(vertical: SsSpacing.sm),
          decoration: BoxDecoration(border: divisor ? Border(top: BorderSide(color: c.border)) : null),
          child: Row(
            children: [
              SizedBox(width: 110, child: Text(rotulo, style: t.bodyMedium?.copyWith(color: c.textMuted))),
              Expanded(child: Text(valor, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
          ),
        );

    Widget linhaValor(String rotulo, String valor, {Color? cor}) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Expanded(child: Text(rotulo, style: t.bodyMedium?.copyWith(color: c.textMuted))),
              Text(valor, style: t.bodyMedium?.copyWith(color: cor ?? c.textPrimary, fontWeight: FontWeight.w600)),
            ],
          ),
        );

    Widget quadro(String titulo, List<Widget> linhas) => Expanded(
          child: SsCard(
            radius: SsRadii.xl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(titulo.toUpperCase(), style: SsTypography.overline(c.textMuted)),
                ...linhas,
              ],
            ),
          ),
        );

    return Scaffold(
      appBar: SsTopBar(title: 'Venda #${v.referencia}'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.xs, SsSpacing.md, SsSpacing.xl),
        children: [
          SsCard(
            radius: SsRadii.xl,
            padding: const EdgeInsets.fromLTRB(SsSpacing.lg, SsSpacing.md, SsSpacing.lg, SsSpacing.xxs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SsBadge(v.status.rotulo, tone: v.status.tom),
                    const Spacer(),
                    Text('${Fmt.data(v.data)} · ${Fmt.hora(v.data)}', style: mutedSmall),
                  ],
                ),
                const SizedBox(height: SsSpacing.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Fmt.moeda(v.total),
                    style: t.displaySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: cancelada ? c.textMuted : c.textPrimary,
                      decoration: cancelada ? TextDecoration.lineThrough : null,
                      decorationColor: c.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: SsSpacing.sm),
                info('Cliente', v.nomeCliente),
                info('Funcionário', v.funcionario ?? '—'),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: SsSpacing.xl, bottom: SsSpacing.xs),
            child: Text('ITENS · ${v.quantidadeItens}', style: SsTypography.overline(c.textMuted)),
          ),
          for (final i in v.itens)
            Container(
              padding: const EdgeInsets.symmetric(vertical: SsSpacing.sm),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.surfaceRaised))),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.nome, style: t.bodyLarge),
                        const SizedBox(height: 2),
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${i.quantidade} × ${Fmt.moeda(i.preco)}'),
                            if (i.desconto > 0.005)
                              TextSpan(text: ' · desc. −${Fmt.moeda(i.desconto)}', style: TextStyle(color: c.accent)),
                            if (i.acrescimo > 0.005)
                              TextSpan(text: ' · acrés. +${Fmt.moeda(i.acrescimo)}', style: TextStyle(color: c.accent)),
                          ]),
                          style: mutedSmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: SsSpacing.sm),
                  Text(Fmt.moeda(i.total), style: t.titleSmall),
                ],
              ),
            ),
          const SizedBox(height: SsSpacing.lg),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                quadro('Totais', [
                  linhaValor('Subtotal', Fmt.valor(v.subtotal)),
                  linhaValor('Descontos', v.descontos > 0.005 ? Fmt.valor(-v.descontos) : Fmt.valor(0),
                      cor: v.descontos > 0.005 ? c.accent : null),
                  linhaValor('Acréscimos', Fmt.valor(v.acrescimos)),
                ]),
                const SizedBox(width: SsSpacing.sm),
                quadro('Pagamentos', [
                  if (v.pagamentos.isEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Nenhum', style: mutedSmall)),
                  for (final p in v.pagamentos) linhaValor(p.nome, Fmt.valor(p.valor)),
                  if (v.troco > 0.005) linhaValor('Troco', Fmt.valor(v.troco), cor: c.success),
                ]),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SsActionBar(
        child: Row(
          children: [
            if (aberta && pode)
              Expanded(child: SsButton.primary(label: 'Retomar venda', loading: _ocupado, onPressed: _retomar))
            else
              Expanded(
                child: SsButton.secondary(
                  label: 'Comprovante',
                  icon: SsIcons.compartilhar,
                  onPressed: () => ref.read(compartilharTextoProvider)(textoComprovante(v), assunto: 'Venda #${v.referencia}'),
                ),
              ),
            if (!cancelada && pode) ...[
              const SizedBox(width: SsSpacing.sm),
              Expanded(child: SsButton.destructive(label: 'Cancelar venda', loading: _ocupado && !aberta, onPressed: _ocupado ? null : _cancelar)),
            ],
          ],
        ),
      ),
    );
  }
}
