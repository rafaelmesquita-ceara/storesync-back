import 'package:flutter/material.dart';

import '../../../core/format/formatters.dart';
import '../../../theme/ss_theme.dart';
import '../../../ui/ui.dart';
import '../data/caixa.dart';

const _tnum = [FontFeature.tabularFigures()];

/// "+1.040,00" / "−220,00".
String comSinal(double v) => v.abs() < 0.005 ? Fmt.valor(0) : (v < 0 ? Fmt.valor(v) : '+${Fmt.valor(v)}');

/// "−R$ 15,00" / "+R$ 5,00" / "R$ 0,00".
String moedaComSinal(double v) {
  if (v.abs() < 0.005) return Fmt.moeda(0);
  return v < 0 ? Fmt.moeda(v) : '+${Fmt.moeda(v)}';
}

Color corDiferenca(SsColors c, double d) => switch (SituacaoDiferenca.de(d)) {
      SituacaoDiferenca.bateu => c.success,
      SituacaoDiferenca.falta => c.danger,
      SituacaoDiferenca.sobra => c.warning,
    };

/// Pílula "● Aberto" / "● Caixa fechado" do cabeçalho.
class StatusCaixaPill extends StatelessWidget {
  const StatusCaixaPill({super.key, required this.aberto, this.rotulo});
  final bool aberto;
  final String? rotulo;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final cor = aberto ? c.success : c.textMuted;
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: SsSpacing.sm),
      decoration: BoxDecoration(
        color: aberto ? c.successTint : c.surfaceRaised,
        borderRadius: BorderRadius.circular(SsRadii.pill),
        border: aberto ? null : Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: cor, shape: BoxShape.circle)),
          const SizedBox(width: SsSpacing.xs),
          Text(rotulo ?? (aberto ? 'Aberto' : 'Fechado'),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: aberto ? c.success : c.textSecondary)),
        ],
      ),
    );
  }
}

/// Linha "rótulo ........ valor" dentro do cartão do caixa.
class LinhaValor extends StatelessWidget {
  const LinhaValor(this.rotulo, this.valor, {super.key, this.cor});
  final String rotulo;
  final String valor;
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(rotulo, style: t.bodyMedium?.copyWith(color: c.textMuted, fontSize: 14.5))),
          Text(valor, style: t.bodyMedium?.copyWith(color: cor ?? c.textPrimary, fontSize: 14.5, fontFeatures: _tnum)),
        ],
      ),
    );
  }
}

/// Valor inicial + vendas em dinheiro + suprimentos − sangrias.
class ComposicaoGaveta extends StatelessWidget {
  const ComposicaoGaveta({super.key, required this.caixa});
  final Caixa caixa;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Column(
      children: [
        LinhaValor('Valor inicial', Fmt.valor(caixa.valorAbertura)),
        LinhaValor('Vendas em dinheiro', comSinal(caixa.dinheiroLiquido ?? 0)),
        LinhaValor('Suprimentos', comSinal(caixa.suprimentos), cor: caixa.suprimentos > 0 ? c.success : null),
        LinhaValor('Sangrias', comSinal(-caixa.sangrias), cor: caixa.sangrias > 0 ? c.danger : null),
      ],
    );
  }
}

/// Cartão grande do caixa (raio xl, borda).
class CartaoCaixa extends StatelessWidget {
  const CartaoCaixa({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SsCard(
        radius: SsRadii.xl,
        padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.md, SsSpacing.md, SsSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

class DivisorCartao extends StatelessWidget {
  const DivisorCartao({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: SsSpacing.sm),
        child: Divider(height: 1, thickness: 1, color: context.ss.border),
      );
}

/// "VENDAS POR FORMA" com barras proporcionais ao total.
class VendasPorForma extends StatelessWidget {
  const VendasPorForma({super.key, required this.caixa});
  final Caixa caixa;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final n = caixa.quantidadeVendas;
    final soma = caixa.formas.fold<double>(0, (s, f) => s + f.total);
    final resumo = [
      if (n != null) '$n ${n == 1 ? 'venda' : 'vendas'}',
      Fmt.moeda(caixa.totalVendas),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SsSectionLabel(
          'Vendas por forma',
          trailing: Text(resumo, style: t.bodySmall?.copyWith(color: c.textMuted, fontSize: 13)),
        ),
        if (caixa.formas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: SsSpacing.xs),
            child: Text('Nenhuma venda finalizada neste caixa.', style: t.bodyMedium?.copyWith(color: c.textMuted)),
          ),
        for (final f in caixa.formas)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 100,
                  child: Text(f.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(fontSize: 14.5)),
                ),
                const SizedBox(width: SsSpacing.xs),
                Expanded(child: _Barra(fracao: soma <= 0 ? 0 : f.total / soma)),
                const SizedBox(width: SsSpacing.md),
                SizedBox(
                  width: 84,
                  child: Text(Fmt.valor(f.total),
                      textAlign: TextAlign.right,
                      style: t.titleSmall?.copyWith(fontSize: 14.5, fontFeatures: _tnum)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra({required this.fracao});
  final double fracao;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Container(
      height: 8,
      decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: BorderRadius.circular(SsRadii.pill)),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        widthFactor: fracao.clamp(0.0, 1.0),
        child: DecoratedBox(decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(SsRadii.pill))),
      ),
    );
  }
}

/// Movimentações (mais recente primeiro) e a abertura no fim.
class MovimentacoesCaixa extends StatelessWidget {
  const MovimentacoesCaixa({super.key, required this.caixa});
  final Caixa caixa;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SsSectionLabel('Movimentações'),
        for (final m in caixa.movimentacoes)
          _LinhaMov(
            hora: Fmt.hora(m.data),
            titulo: m.tipo.rotulo,
            descricao: m.descricao,
            valor: comSinal(m.efeito),
            cor: m.tipo == TipoMovimentacao.sangria ? c.danger : c.success,
          ),
        _LinhaMov(hora: Fmt.hora(caixa.abertura), titulo: 'Abertura', valor: Fmt.valor(caixa.valorAbertura), ultima: true),
      ],
    );
  }
}

class _LinhaMov extends StatelessWidget {
  const _LinhaMov({required this.hora, required this.titulo, this.descricao, required this.valor, this.cor, this.ultima = false});
  final String hora;
  final String titulo;
  final String? descricao;
  final String valor;
  final Color? cor;
  final bool ultima;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: SsSpacing.sm),
      decoration: BoxDecoration(border: ultima ? null : Border(bottom: BorderSide(color: c.border))),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(hora, style: t.bodyMedium?.copyWith(color: c.textMuted, fontFeatures: _tnum)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: t.titleSmall?.copyWith(fontSize: 15)),
                if (descricao != null && descricao!.isNotEmpty)
                  Text(descricao!, style: t.bodyMedium?.copyWith(color: c.textMuted, fontSize: 13.5)),
              ],
            ),
          ),
          Text(valor, style: t.titleSmall?.copyWith(fontSize: 15, color: cor ?? c.textPrimary, fontFeatures: _tnum)),
        ],
      ),
    );
  }
}

/// Esqueleto das telas de caixa.
class EsqueletoCaixa extends StatelessWidget {
  const EsqueletoCaixa({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(SsSpacing.lg),
        child: SsShimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SsSkeletonBox(height: 180, radius: SsRadii.xl),
              SizedBox(height: SsSpacing.xl),
              SsSkeletonBox(width: 140, height: 12),
              SizedBox(height: SsSpacing.md),
              SsSkeletonBox(height: 14),
              SizedBox(height: SsSpacing.sm),
              SsSkeletonBox(height: 14),
              SizedBox(height: SsSpacing.sm),
              SsSkeletonBox(height: 14),
            ],
          ),
        ),
      );
}
