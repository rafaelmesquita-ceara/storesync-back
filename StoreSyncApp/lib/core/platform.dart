import 'package:flutter/foundation.dart';

/// O que o aparelho oferece.
abstract final class Plataforma {
  /// Leitura de código de barras pela câmera (`mobile_scanner`): só Android/iOS.
  static bool get temLeitorCodigo =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Tela larga com teclado físico (atalhos visíveis): web e desktop.
  static bool get temTeclado =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;
}
