import 'package:flutter/material.dart';

import '../theme/ss_theme.dart';
import 'fields.dart' show SsOption;
import 'icons.dart';

export 'fields.dart' show SsOption;

/// Tom de status (badge, texto de status, toast).
enum SsTone { success, warning, danger, accent, neutral, dangerOutline }

extension SsToneColors on SsTone {
  Color fg(SsColors c) => switch (this) {
        SsTone.success => c.success,
        SsTone.warning => c.warning,
        SsTone.danger || SsTone.dangerOutline => c.danger,
        SsTone.accent => c.accent,
        SsTone.neutral => c.textSecondary,
      };

  Color bg(SsColors c) => switch (this) {
        SsTone.success => c.successTint,
        SsTone.warning => c.warningTint,
        SsTone.danger => c.dangerTint,
        SsTone.accent => c.accentTint,
        SsTone.neutral => c.surfaceRaised,
        SsTone.dangerOutline => Colors.transparent,
      };
}

/// Badge de status em pílula (22–24 px).
class SsBadge extends StatelessWidget {
  const SsBadge(this.label, {super.key, this.tone = SsTone.neutral});
  final String label;
  final SsTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: tone.bg(c),
        borderRadius: BorderRadius.circular(SsRadii.pill),
        border: tone == SsTone.dangerOutline ? Border.all(color: c.danger) : null,
      ),
      // Row mínima: a pílula tem a largura do texto, mesmo num pai que estica.
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.fg(c), height: 1), maxLines: 1),
      ]),
    );
  }
}

/// Status só em texto colorido (canto direito do item de lista).
class SsBadgeText extends StatelessWidget {
  const SsBadgeText(this.label, {super.key, this.tone = SsTone.neutral});
  final String label;
  final SsTone tone;

  @override
  Widget build(BuildContext context) => Text(label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: tone.fg(context.ss)), maxLines: 1);
}

enum SsChipStyle {
  /// Selecionado = dourado cheio (filtros de status).
  solid,

  /// Selecionado = fundo tint + borda/texto dourado (filtros com valor, ex.: "Período: Hoje").
  tint,

  /// Tracejado, para adicionar filtro ("+ Funcionário").
  add,
}

/// Chip de filtro em pílula (36 px).
class SsFilterChip extends StatelessWidget {
  const SsFilterChip({super.key, required this.label, this.selected = false, required this.onTap, this.style = SsChipStyle.solid, this.dropdown = false});

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final SsChipStyle style;

  /// Mostra a setinha (abre opções).
  final bool dropdown;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final ativo = selected && style != SsChipStyle.add;

    final (Color bg, Color fg, Color borda) = switch ((ativo, style)) {
      (true, SsChipStyle.solid) => (c.accent, c.onAccent, c.accent),
      (true, _) => (c.accentTint, c.accent, c.accent),
      _ => (Colors.transparent, c.textSecondary, style == SsChipStyle.add ? c.borderStrong : c.border),
    };

    final shape = StadiumBorder(side: BorderSide(color: borda));
    final conteudo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: t.labelLarge?.copyWith(color: fg, fontWeight: ativo ? FontWeight.w700 : FontWeight.w600)),
        if (dropdown) ...[const SizedBox(width: 6), SsIcon(SsIcons.abrir, size: 14, color: fg, strokeWidth: 2)],
      ],
    );

    return Semantics(
      selected: ativo,
      button: true,
      child: Material(
        color: bg,
        shape: style == SsChipStyle.add ? const StadiumBorder() : shape,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: CustomPaint(
            painter: style == SsChipStyle.add ? _DashedStadium(borda) : null,
            child: Container(
              height: 36,
              padding: EdgeInsets.only(left: 14, right: dropdown ? 10 : 14),
              alignment: Alignment.center,
              child: conteudo,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedStadium extends CustomPainter {
  _DashedStadium(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)).deflate(0.5);
    final path = Path()..addRRect(r);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, d + 4), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedStadium old) => old.color != color;
}

/// Linha de chips com rolagem horizontal.
class SsChipBar extends StatelessWidget {
  const SsChipBar({super.key, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: SsSpacing.screen)});
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: padding,
          itemCount: children.length,
          separatorBuilder: (_, _) => const SizedBox(width: SsSpacing.xs),
          itemBuilder: (_, i) => children[i],
        ),
      );
}

/// Alternância em pílula (Pagar/Receber, Sangria/Suprimento, R$/%).
class SsSegmented<T> extends StatelessWidget {
  const SsSegmented({super.key, required this.options, required this.value, required this.onChanged, this.height = 40});

  final List<SsOption<T>> options;
  final T value;
  final ValueChanged<T>? onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: Semantics(
                selected: o.value == value,
                button: true,
                child: Material(
                  color: o.value == value ? c.surfaceRaised : Colors.transparent,
                  borderRadius: BorderRadius.circular(SsRadii.sm),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(SsRadii.sm),
                    onTap: onChanged == null || !o.enabled ? null : () => onChanged!(o.value),
                    child: SizedBox(
                      height: height,
                      child: Center(
                        child: Text(
                          o.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.labelLarge?.copyWith(
                            fontSize: height < 40 ? 13 : 14,
                            color: o.value == value ? c.textPrimary : c.textMuted,
                            fontWeight: o.value == value ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
