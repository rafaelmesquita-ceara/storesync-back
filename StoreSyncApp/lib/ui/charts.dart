import 'package:flutter/material.dart';

import '../core/format/formatters.dart';
import '../theme/ss_theme.dart';

/// Variação "↑ 8,2%" colorida; `null` = sem base de comparação ("—").
class SsDelta extends StatelessWidget {
  const SsDelta(this.percent, {super.key, this.goodWhenDown = false, this.pill = true});

  final double? percent;

  /// Para custos e vencidos: cair é bom.
  final bool goodWhenDown;
  final bool pill;

  static String texto(double? p) {
    if (p == null) return '—';
    if (p == 0) return '= 0%';
    return '${p > 0 ? '↑' : '↓'} ${Fmt.percentual(p.abs())}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final p = percent;
    final bom = p == null || p == 0 ? null : (p > 0) != goodWhenDown;
    final fg = bom == null ? c.textMuted : (bom ? c.success : c.danger);
    final bg = bom == null ? c.surfaceRaised : (bom ? c.successTint : c.dangerTint);
    final text = Text(texto(p), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg));
    if (!pill) return text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(SsRadii.pill)),
      child: text,
    );
  }
}

/// Card de indicador: rótulo, valor, variação, mini barras opcionais e legenda.
class SsKpiCard extends StatelessWidget {
  const SsKpiCard({super.key, required this.label, required this.value, this.delta, this.caption, this.spark, this.valueColor, this.onTap});

  final String label;
  final String value;
  final SsDelta? delta;
  final String? caption;

  /// Mini gráfico (a última barra em dourado).
  final List<double>? spark;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Material(
      color: c.bg,
      shape: RoundedRectangleBorder(
        borderRadius: SsRadii.card,
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: SsRadii.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(SsSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: t.bodySmall?.copyWith(color: c.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ?delta,
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: t.headlineSmall?.copyWith(letterSpacing: -0.24, color: valueColor)),
              ),
              if (spark != null && spark!.isNotEmpty) ...[const SizedBox(height: 6), SizedBox(height: 32, child: _Spark(spark!))],
              if (caption != null) ...[
                const SizedBox(height: 6),
                Text(
                  caption!,
                  style: t.bodySmall?.copyWith(color: c.textMuted),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Spark extends StatelessWidget {
  const _Spark(this.values);
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < values.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: FractionallySizedBox(
              heightFactor: max == 0 ? 0.05 : (values[i] / max).clamp(0.05, 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: i == values.length - 1 ? c.accent : c.surfaceRaised,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

@immutable
class SsBar {
  const SsBar(this.label, this.value, {this.valueText});
  final String label;
  final double value;

  /// Texto do valor em cima da barra (senão o número cru).
  final String? valueText;
}

/// Barras simples, a maior em dourado, rótulo de valor em cima (sem biblioteca).
class SsBarChart extends StatelessWidget {
  const SsBarChart({super.key, required this.bars, this.showValues = false, this.highlight, this.height = 160});

  final List<SsBar> bars;
  final bool showValues;

  /// Índice destacado; padrão = a maior barra.
  final int? highlight;

  /// Altura total (barras + rótulos); funciona dentro de lista rolável.
  final double height;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) return const SizedBox.shrink();
    final max = bars.fold<double>(0, (a, b) => b.value > a ? b.value : a);
    var destaque = highlight;
    if (destaque == null && max > 0) destaque = bars.indexWhere((b) => b.value == max);
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < bars.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: SsBarChartBar(
                bar: bars[i],
                fraction: max == 0 ? 0 : bars[i].value / max,
                destaque: i == destaque,
                showValue: showValues,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class SsBarChartBar extends StatelessWidget {
  const SsBarChartBar({super.key, required this.bar, required this.fraction, required this.destaque, required this.showValue});
  final SsBar bar;
  final double fraction;
  final bool destaque;
  final bool showValue;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, box) {
              final reserva = showValue ? 18.0 : 0.0;
              final h = ((box.maxHeight - reserva) * fraction).clamp(fraction > 0 ? 3.0 : 2.0, box.maxHeight);
              return Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (showValue)
                    SizedBox(
                      height: reserva,
                      child: FittedBox(
                        child: Text(
                          bar.valueText ?? Fmt.inteiro(bar.value),
                          style: t.labelSmall?.copyWith(color: destaque ? c.accent : c.textMuted),
                        ),
                      ),
                    ),
                  Container(
                    height: h,
                    decoration: BoxDecoration(
                      color: destaque ? c.accent : c.surfaceRaised,
                      borderRadius: BorderRadius.circular(SsRadii.xs),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          bar.label,
          style: t.labelSmall?.copyWith(color: destaque ? c.textPrimary : c.textMuted),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
