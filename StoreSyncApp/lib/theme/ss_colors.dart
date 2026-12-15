import 'package:flutter/material.dart';

/// Cores do StoreSync (Direção A — Camadas).
///
/// O mesmo nome vale nos dois temas; só o valor muda.
/// Uso: `context.ss.accent` (ver `ss_theme.dart`).
@immutable
class SsColors extends ThemeExtension<SsColors> {
  const SsColors({
    required this.bg,
    required this.surfaceSunken,
    required this.surface,
    required this.surfaceRaised,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.success,
    required this.danger,
    required this.warning,
    required this.successBase,
    required this.dangerBase,
    required this.warningBase,
    required this.highlight,
  });

  /// Fundo da tela.
  final Color bg;

  /// Barra inferior, rodapés fixos, sidebar.
  final Color surfaceSunken;

  /// Cards e campos.
  final Color surface;

  /// Tiles, item selecionado, botão secundário.
  final Color surfaceRaised;

  /// Borda padrão (bordas no lugar de sombras).
  final Color border;

  /// Borda de ênfase (botão secundário, sheet).
  final Color borderStrong;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// Dourado: ação principal, item ativo, destaque. Nunca fundo de tudo.
  final Color accent;

  /// Texto e ícone em cima do dourado.
  final Color onAccent;

  /// Status para TEXTO e ícones (contraste garantido no fundo do tema).
  final Color success;
  final Color danger;
  final Color warning;

  /// Status da marca (#16A34A, #DC2626, #D97706): base dos fundos de badge
  /// e do botão destrutivo cheio.
  final Color successBase;
  final Color dangerBase;
  final Color warningBase;

  /// Laranja: acento raro.
  final Color highlight;

  // Fundos de badge/alerta: a cor base com 14–18% de opacidade.
  Color get successTint => successBase.withValues(alpha: 0.16);
  Color get dangerTint => dangerBase.withValues(alpha: 0.16);
  Color get warningTint => warningBase.withValues(alpha: 0.18);
  Color get accentTint => accent.withValues(alpha: 0.14);

  static const dark = SsColors(
    bg: Color(0xFF1E1914),
    surfaceSunken: Color(0xFF231D17),
    surface: Color(0xFF27211B),
    surfaceRaised: Color(0xFF312A22),
    border: Color(0xFF3A3229),
    borderStrong: Color(0xFF4A4035),
    textPrimary: Color(0xFFF3F3E6),
    textSecondary: Color(0xFFB9B2A2),
    textMuted: Color(0xFF958D7D),
    accent: Color(0xFFEBC75A),
    onAccent: Color(0xFF1E1914),
    success: Color(0xFF4ADE80),
    danger: Color(0xFFF87171),
    warning: Color(0xFFF59E0B),
    successBase: Color(0xFF16A34A),
    dangerBase: Color(0xFFDC2626),
    warningBase: Color(0xFFD97706),
    highlight: Color(0xFFFF5722),
  );

  static const light = SsColors(
    bg: Color(0xFFF7F3E8),
    surfaceSunken: Color(0xFFEFEADC),
    surface: Color(0xFFFFFDF7),
    surfaceRaised: Color(0xFFF0EADB),
    border: Color(0xFFE4DCC8),
    borderStrong: Color(0xFFD2C8AF),
    textPrimary: Color(0xFF1E1914),
    textSecondary: Color(0xFF5C5246),
    textMuted: Color(0xFF6E6456),
    accent: Color(0xFF8A6A12),
    onAccent: Color(0xFFFFFDF7),
    success: Color(0xFF15803D),
    danger: Color(0xFFB91C1C),
    warning: Color(0xFFB45309),
    successBase: Color(0xFF16A34A),
    dangerBase: Color(0xFFDC2626),
    warningBase: Color(0xFFD97706),
    highlight: Color(0xFFE64A19),
  );

  @override
  SsColors copyWith({
    Color? bg,
    Color? surfaceSunken,
    Color? surface,
    Color? surfaceRaised,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? success,
    Color? danger,
    Color? warning,
    Color? successBase,
    Color? dangerBase,
    Color? warningBase,
    Color? highlight,
  }) {
    return SsColors(
      bg: bg ?? this.bg,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      warning: warning ?? this.warning,
      successBase: successBase ?? this.successBase,
      dangerBase: dangerBase ?? this.dangerBase,
      warningBase: warningBase ?? this.warningBase,
      highlight: highlight ?? this.highlight,
    );
  }

  @override
  SsColors lerp(ThemeExtension<SsColors>? other, double t) {
    if (other is! SsColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return SsColors(
      bg: l(bg, other.bg),
      surfaceSunken: l(surfaceSunken, other.surfaceSunken),
      surface: l(surface, other.surface),
      surfaceRaised: l(surfaceRaised, other.surfaceRaised),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      success: l(success, other.success),
      danger: l(danger, other.danger),
      warning: l(warning, other.warning),
      successBase: l(successBase, other.successBase),
      dangerBase: l(dangerBase, other.dangerBase),
      warningBase: l(warningBase, other.warningBase),
      highlight: l(highlight, other.highlight),
    );
  }
}
