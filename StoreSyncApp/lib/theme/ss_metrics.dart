import 'package:flutter/widgets.dart';

/// Espaçamento, raios, bordas, opacidades e movimento.
///
/// Não mudam entre tema escuro e claro, então são constantes simples
/// (não precisam de ThemeExtension).

abstract final class SsSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double x3 = 40;
  static const double x4 = 48;

  /// Margem lateral padrão das telas no celular.
  static const double screen = md;

  /// Alvo de toque mínimo.
  static const double touch = 48;
}

abstract final class SsRadii {
  static const double xs = 6; // kbd, checkbox
  static const double sm = 10; // ícone em caixa
  static const double md = 16; // campo, botão
  static const double lg = 20; // card
  static const double xl = 24; // bottom sheet, card grande
  static const double pill = 999; // chip, badge

  static const BorderRadius field = BorderRadius.all(Radius.circular(md));
  static const BorderRadius card = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius sheet =
      BorderRadius.vertical(top: Radius.circular(xl));
}

abstract final class SsBorders {
  static const double width = 1;

  /// Anel de foco: borda 1 px no accent + anel externo de 3 px a 24%.
  static const double focusRingWidth = 3;
  static const double focusRingOpacity = 0.24;
}

abstract final class SsOpacity {
  static const double hover = 0.04;
  static const double pressed = 0.08;
  static const double tint = 0.14;
  static const double disabled = 0.38;
  static const double scrim = 0.60;
}

abstract final class SsMotion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration base = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);
  static const Duration sheet = Duration(milliseconds: 280);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuint;

  /// Escala do botão ao ser pressionado.
  static const double pressScale = 0.97;
}
