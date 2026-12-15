import 'package:flutter/material.dart';

import '../theme/ss_theme.dart';
import 'icons.dart';

enum _Kind { primary, secondary, ghost, destructive, destructiveSolid }

/// Botões do design (52 px, raio 16): primário (dourado), secundário, ghost,
/// destrutivo (tint) e destrutivo cheio (só no confirmar de diálogo).
class SsButton extends StatelessWidget {
  const SsButton.primary({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.shortcut, this.expand = true, this.height = 52})
      : _kind = _Kind.primary;
  const SsButton.secondary({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.shortcut, this.expand = true, this.height = 52})
      : _kind = _Kind.secondary;
  const SsButton.ghost({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.shortcut, this.expand = true, this.height = 52})
      : _kind = _Kind.ghost;
  const SsButton.destructive({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.shortcut, this.expand = true, this.height = 52})
      : _kind = _Kind.destructive;
  const SsButton.destructiveSolid({super.key, required this.label, required this.onPressed, this.loading = false, this.icon, this.shortcut, this.expand = true, this.height = 48})
      : _kind = _Kind.destructiveSolid;

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final SsIconData? icon;

  /// Atalho visível no botão (web): "F2", "F8".
  final String? shortcut;
  final bool expand;
  final double height;
  final _Kind _kind;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final onTap = loading ? null : onPressed;

    final (Color fg, Color? bg, BorderSide? side) = switch (_kind) {
      _Kind.primary => (c.onAccent, null, null),
      _Kind.secondary => (c.textPrimary, null, null),
      _Kind.ghost => (c.accent, null, null),
      _Kind.destructive => (c.danger, c.dangerTint, BorderSide(color: c.danger.withValues(alpha: 0.35))),
      _Kind.destructiveSolid => (const Color(0xFFFFFFFF), c.dangerBase, BorderSide.none),
    };

    final weight = _kind == _Kind.primary || _kind == _Kind.destructive || _kind == _Kind.destructiveSolid
        ? FontWeight.w700
        : FontWeight.w600;
    final style = t.titleSmall?.copyWith(color: fg, fontWeight: weight);

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg, backgroundColor: fg.withValues(alpha: 0.3)),
          ),
          const SizedBox(width: SsSpacing.xs),
        ] else if (icon != null) ...[
          SsIcon(icon!, size: 20, color: fg, strokeWidth: 1.6),
          const SizedBox(width: SsSpacing.xs),
        ],
        // Rótulo inteiro: encolhe um pouco em vez de cortar com reticências.
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: style, maxLines: 1))),
        if (shortcut != null) ...[
          const SizedBox(width: SsSpacing.xs),
          SsKbd(shortcut!, onAccent: _kind == _Kind.primary),
        ],
      ],
    );

    final size = Size(expand ? double.infinity : 0, height);
    final Widget button = switch (_kind) {
      _Kind.primary => FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(minimumSize: size, padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md)),
          child: content),
      _Kind.secondary => OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(minimumSize: size, padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md)),
          child: content),
      _Kind.ghost => TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(minimumSize: size, padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md)),
          child: content),
      _ => FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: bg?.withValues(alpha: SsOpacity.disabled),
            minimumSize: size,
            padding: const EdgeInsets.symmetric(horizontal: SsSpacing.md),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_kind == _Kind.destructiveSolid ? 14 : SsRadii.md),
              side: side ?? BorderSide.none,
            ),
          ),
          child: content),
    };

    return Opacity(
      opacity: onPressed == null && !loading && _kind != _Kind.primary ? SsOpacity.disabled + 0.2 : 1,
      child: button,
    );
  }
}

/// Botão quadrado de ícone (ex.: leitor de código ao lado da busca; busca no topo).
class SsIconButton extends StatelessWidget {
  const SsIconButton({super.key, required this.icon, required this.onPressed, required this.label, this.size = 52, this.plain = false, this.color, this.fill});

  final SsIconData icon;
  final VoidCallback? onPressed;

  /// Rótulo para leitor de tela.
  final String label;
  final double size;

  /// Sem fundo nem borda (topo das telas).
  final bool plain;
  final Color? color;

  /// Fundo cheio (ex.: `c.accent` no "+" do PDV); some a borda.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final radius = BorderRadius.circular(size >= 52 ? SsRadii.md : 14);
    final botao = Semantics(
      button: true,
      label: label,
      enabled: onPressed != null,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Material(
          color: fill ?? (plain ? Colors.transparent : (size >= 52 ? c.surfaceRaised : c.surface)),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: plain || fill != null ? BorderSide.none : BorderSide(color: size >= 52 ? c.borderStrong : c.border),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onPressed,
            child: SizedBox.square(
              dimension: size,
              child: Center(child: SsIcon(icon, size: 22, color: color ?? (plain ? c.textPrimary : c.textSecondary))),
            ),
          ),
        ),
      ),
    );
    return onPressed == null ? Opacity(opacity: SsOpacity.disabled, child: botao) : botao;
  }
}

/// Tecla de atalho visível ("F2").
class SsKbd extends StatelessWidget {
  const SsKbd(this.text, {super.key, this.onAccent = false});
  final String text;
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final fg = onAccent ? c.onAccent : c.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SsRadii.xs),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: fg)),
    );
  }
}
