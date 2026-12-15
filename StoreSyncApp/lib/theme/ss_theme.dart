import 'package:flutter/material.dart';

import 'ss_colors.dart';
import 'ss_metrics.dart';
import 'ss_typography.dart';

export 'ss_colors.dart';
export 'ss_metrics.dart';
export 'ss_typography.dart';

/// Acesso curto às cores do tema: `context.ss.accent`.
extension SsContext on BuildContext {
  SsColors get ss => Theme.of(this).extension<SsColors>()!;
}

/// ThemeData do StoreSync. Uso:
///
/// ```dart
/// MaterialApp(
///   theme: SsTheme.light(),
///   darkTheme: SsTheme.dark(),
///   themeMode: ThemeMode.dark, // padrão do app; troque em Configurações
/// )
/// ```
abstract final class SsTheme {
  static ThemeData dark() => _build(SsColors.dark, Brightness.dark);
  static ThemeData light() => _build(SsColors.light, Brightness.light);

  static ThemeData _build(SsColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.accent,
      onSecondary: c.onAccent,
      tertiary: c.highlight,
      onTertiary: c.onAccent,
      error: c.danger,
      onError: c.bg,
      surface: c.bg,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surfaceSunken,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surfaceRaised,
      surfaceContainerHighest: c.surfaceRaised,
      outline: c.borderStrong,
      outlineVariant: c.border,
      shadow: Colors.transparent,
      scrim: c.bg.withValues(alpha: SsOpacity.scrim),
      surfaceTint: Colors.transparent,
    );

    final text = SsTypography.textTheme(c.textPrimary, c.textSecondary);

    OutlineInputBorder field(Color color, [double width = SsBorders.width]) =>
        OutlineInputBorder(
          borderRadius: SsRadii.field,
          borderSide: BorderSide(color: color, width: width),
        );

    const buttonSize = Size.fromHeight(52);
    const buttonShape = RoundedRectangleBorder(borderRadius: SsRadii.field);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      textTheme: text,
      extensions: [c],
      splashFactory: InkRipple.splashFactory,
      highlightColor: c.textPrimary.withValues(alpha: SsOpacity.pressed),
      hoverColor: c.textPrimary.withValues(alpha: SsOpacity.hover),

      // Topo sem cor própria: herda o fundo; sem sombra ao rolar.
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleMedium,
      ),

      // Bordas sutis no lugar de sombra.
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: SsRadii.card,
          side: BorderSide(color: c.border),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: c.onAccent,
          disabledBackgroundColor: c.accent.withValues(alpha: SsOpacity.disabled),
          disabledForegroundColor: c.onAccent,
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: c.surfaceRaised,
          foregroundColor: c.textPrimary,
          side: BorderSide(color: c.borderStrong),
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: text.titleSmall,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.accent,
          minimumSize: const Size(48, 48),
          shape: buttonShape,
          textStyle: text.titleSmall,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: SsSpacing.md, vertical: 16),
        hintStyle: text.bodyLarge?.copyWith(color: c.textMuted),
        labelStyle: text.labelLarge?.copyWith(color: c.textSecondary),
        floatingLabelBehavior: FloatingLabelBehavior.never,
        errorStyle: text.bodySmall?.copyWith(color: c.danger),
        border: field(c.border),
        enabledBorder: field(c.border),
        focusedBorder: field(c.accent),
        errorBorder: field(c.danger),
        focusedErrorBorder: field(c.danger),
        disabledBorder: field(c.border.withValues(alpha: 0.5)),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: c.accentTint,
        side: BorderSide(color: c.border),
        shape: const StadiumBorder(),
        labelStyle: text.labelMedium?.copyWith(color: c.textSecondary),
        secondaryLabelStyle: text.labelMedium?.copyWith(color: c.accent),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: SsSpacing.sm),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: c.borderStrong,
        dragHandleSize: const Size(40, 4),
        shape: RoundedRectangleBorder(
          borderRadius: SsRadii.sheet,
          side: BorderSide(color: c.borderStrong),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceRaised,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SsRadii.xl),
          side: BorderSide(color: c.borderStrong),
        ),
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium?.copyWith(color: c.textSecondary),
      ),

      // Toast: creme sobre o escuro (e escuro sobre o claro).
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.textPrimary,
        contentTextStyle: text.bodyMedium?.copyWith(color: c.bg),
        // O toast tem o fundo invertido, então usa o dourado do outro tema.
        actionTextColor: brightness == Brightness.dark
            ? SsColors.light.accent
            : SsColors.dark.accent,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: SsRadii.field),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surfaceSunken,
        elevation: 0,
        height: 72,
        indicatorColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelSmall?.copyWith(
            color: s.contains(WidgetState.selected) ? c.accent : c.textMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 22,
            color: s.contains(WidgetState.selected) ? c.accent : c.textMuted,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.surfaceSunken,
        elevation: 0,
        indicatorColor: c.surfaceRaised,
        selectedIconTheme: IconThemeData(color: c.accent, size: 20),
        unselectedIconTheme: IconThemeData(color: c.textMuted, size: 20),
        selectedLabelTextStyle: text.bodyMedium,
        unselectedLabelTextStyle: text.bodyMedium?.copyWith(color: c.textSecondary),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onAccent : c.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.accent : c.surfaceRaised,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.surfaceRaised,
      ),
      iconTheme: IconThemeData(color: c.textSecondary, size: 20),
    );
  }
}
