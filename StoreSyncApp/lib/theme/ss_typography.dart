import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tipografia: Manrope, com números tabulares em tudo
/// (valores em R$ alinham em listas e totais).
abstract final class SsTypography {
  static const List<FontFeature> _tnum = [FontFeature.tabularFigures()];

  static TextTheme textTheme(Color primary, Color secondary) {
    TextStyle s(double size, double height, FontWeight w, [Color? c]) =>
        GoogleFonts.manrope(
          fontSize: size,
          height: height / size,
          fontWeight: w,
          color: c ?? primary,
          fontFeatures: _tnum,
        );

    return TextTheme(
      displaySmall: s(40, 44, FontWeight.w600).copyWith(letterSpacing: -0.8),
      headlineLarge: s(28, 34, FontWeight.w600),
      headlineSmall: s(24, 30, FontWeight.w600),
      titleLarge: s(20, 26, FontWeight.w600),
      titleMedium: s(16, 22, FontWeight.w600),
      titleSmall: s(15, 20, FontWeight.w600),
      bodyLarge: s(15, 22, FontWeight.w500),
      bodyMedium: s(14, 20, FontWeight.w500),
      bodySmall: s(12, 16, FontWeight.w500, secondary),
      labelLarge: s(13, 18, FontWeight.w600),
      labelMedium: s(12, 16, FontWeight.w700),
      labelSmall: s(11, 14, FontWeight.w700),
    );
  }

  /// Valor de destaque em R$ (Início, total do PDV).
  static TextStyle moneyDisplay(Color c) => GoogleFonts.manrope(
        fontSize: 40,
        height: 1.1,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.8,
        color: c,
        fontFeatures: _tnum,
      );

  /// Rótulo de seção em caixa alta ("CADASTROS").
  static TextStyle overline(Color c) => GoogleFonts.manrope(
        fontSize: 11,
        height: 14 / 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.9,
        color: c,
      );

  /// Palavra "StoreSync" do logo.
  static TextStyle brandWordmark(Color c) => GoogleFonts.manrope(
        fontSize: 32,
        fontWeight: FontWeight.w300,
        letterSpacing: 0.3,
        color: c,
      );
}
