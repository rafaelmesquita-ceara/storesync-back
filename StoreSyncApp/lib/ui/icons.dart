import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/ss_theme.dart';

/// Ícone de traço fino do design (viewBox 24, traço 1,4–1,6, pontas redondas).
@immutable
class SsIconData {
  const SsIconData(this.body, {this.filled = false});

  /// Conteúdo do `<svg>` (paths, círculos, retângulos).
  final String body;

  /// Preenchido (ex.: ⋮), sem traço.
  final bool filled;
}

/// Catálogo extraído de `design/storesync-handoff/docs/telas` (mesmos desenhos).
abstract final class SsIcons {
  // Navegação
  static const voltar = SsIconData('<path d="m15 6-6 6 6 6"/>');
  static const avancar = SsIconData('<path d="m9 6 6 6-6 6"/>');
  static const abrir = SsIconData('<path d="m6 9 6 6 6-6"/>');
  static const fechar = SsIconData('<path d="M6 6l12 12M18 6 6 18"/>');
  static const seta = SsIconData('<path d="M5 12h14M13 6l6 6-6 6"/>');
  static const maisVertical = SsIconData(
      '<circle cx="12" cy="5" r="1.6"/><circle cx="12" cy="12" r="1.6"/><circle cx="12" cy="19" r="1.6"/>',
      filled: true);
  static const maisHorizontal = SsIconData(
      '<circle cx="5" cy="12" r="1.6"/><circle cx="12" cy="12" r="1.6"/><circle cx="19" cy="12" r="1.6"/>',
      filled: true);

  // Barra inferior e módulos
  static const inicio = SsIconData('<path d="M4 10.5 12 4l8 6.5V20h-5v-6H9v6H4z"/>');
  static const vendas = SsIconData('<path d="M6 3h12v18l-3-2-3 2-3-2-3 2z"/><path d="M9 8h6M9 12h6"/>');
  static const vender =
      SsIconData('<path d="M3 4h2l2.4 11h10.2L20 8H7"/><circle cx="9" cy="19.5" r="1.3"/><circle cx="17" cy="19.5" r="1.3"/>');
  static const financeiro = SsIconData('<rect x="3" y="6" width="18" height="13" rx="3"/><path d="M3 10h18M16 14.5h2"/>');
  static const menu = SsIconData(
      '<rect x="4" y="4" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="2"/>'
      '<rect x="4" y="13.5" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="2"/>');
  static const produto = SsIconData('<path d="M12 3 4 7v10l8 4 8-4V7z"/><path d="m4 7 8 4 8-4M12 11v10"/>');
  static const pacote = SsIconData('<path d="M12 3 4 7v10l8 4 8-4V7z"/>');
  static const categoria = SsIconData('<path d="M3 12V4h8l10 10-8 8z"/><circle cx="7.5" cy="8" r="1.3"/>');
  static const clientes = SsIconData(
      '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c1-3.5 3.5-5 6.5-5s5.5 1.5 6.5 5M16 4.5a3.5 3.5 0 0 1 0 7M18 15c2 .6 3 2.2 3.5 5"/>');
  static const funcionarios = SsIconData(
      '<rect x="3" y="7" width="18" height="13" rx="3"/><path d="M9 7V5a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2M3 13h18"/>');
  static const formasPagamento = SsIconData('<rect x="3" y="6" width="18" height="13" rx="3"/><path d="M3 10h18M7 15h3"/>');
  static const dashboards = SsIconData('<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>');
  static const caixa = SsIconData('<rect x="3" y="8" width="18" height="12" rx="2"/><path d="M7 8V5h10v3"/>');
  static const caixaMenu =
      SsIconData('<rect x="3" y="8" width="18" height="12" rx="2"/><path d="M7 8V5h10v3M12 12v4M10 14h4"/>');
  static const caixaFechado = SsIconData(
      '<rect x="3" y="9" width="18" height="11" rx="2"/><path d="M7 9V6h10v3"/><rect x="10" y="12.5" width="4" height="4" rx="1"/>');
  static const comissoes = SsIconData(
      '<circle cx="12" cy="12" r="9"/><path d="M14.5 9.5c-.5-.9-1.4-1.3-2.5-1.3-1.4 0-2.5.8-2.5 1.9 0 2.6 5 1.3 5 3.9 '
      '0 1.1-1.1 1.9-2.5 1.9-1.1 0-2-.4-2.6-1.3M12 7v1.2M12 15.8V17"/>');
  static const usuariosPerfis =
      SsIconData('<path d="M12 3 5 6v5c0 4.5 3 8 7 10 4-2 7-5.5 7-10V6z"/><path d="m9 12 2 2 4-4"/>');
  static const escudo = SsIconData('<path d="M12 3 5 6v5c0 4.5 3 8 7 10 4-2 7-5.5 7-10V6z"/>');
  static const configuracoes = SsIconData(
      '<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9 7 7M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1"/>');

  // Ações
  static const buscar = SsIconData('<circle cx="11" cy="11" r="7"/><path d="m20 20-4-4"/>');
  static const mais = SsIconData('<path d="M12 5v14M5 12h14"/>');
  static const menos = SsIconData('<path d="M5 12h14"/>');
  static const percentual = SsIconData('<path d="M19 5 5 19"/><circle cx="7" cy="7" r="2.5"/><circle cx="17" cy="17" r="2.5"/>');
  static const check = SsIconData('<path d="m5 12 5 5 9-10"/>');
  static const checkGrande = SsIconData('<path d="m5 12.5 4.5 4.5L19 7.5"/>');
  static const lixeira = SsIconData('<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>');
  static const codigoBarras =
      SsIconData('<path d="M4 8V5h3M17 5h3v3M20 16v3h-3M7 19H4v-3M8 9v6M11 9v6M14 9v6M17 9v6"/>');
  static const lanterna = SsIconData('<path d="M8 3h8l-1 5H9zM9 8h6v3l-1.5 2v8h-3v-8L9 11z"/>');
  static const compartilhar =
      SsIconData('<path d="M12 15V3M7 8l5-5 5 5M5 13v6a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6"/>');
  static const baixar = SsIconData('<path d="M12 3v12M7 10l5 5 5-5M5 19h14"/>');
  static const ordenar = SsIconData('<path d="M7 4v16M3 8l4-4 4 4M17 20V4M13 16l4 4 4-4"/>');
  static const recarregar = SsIconData('<path d="M20 12a8 8 0 1 1-2.3-5.7M20 4v4h-4"/>');
  static const sair = SsIconData('<path d="M15 4h3a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-3M10 8l-4 4 4 4M6 12h10"/>');
  static const olho = SsIconData('<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/>');
  static const olhoFechado =
      SsIconData('<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12Z"/><circle cx="12" cy="12" r="3"/><path d="M3 3l18 18"/>');

  // Campos
  static const calendario =
      SsIconData('<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M3 10h18M8 3v4M16 3v4"/>');
  static const calendarioSimples = SsIconData('<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M3 10h18"/>');

  // Estados e avisos
  static const cadeado = SsIconData('<rect x="5" y="10" width="14" height="10" rx="3"/><path d="M8 10V7a4 4 0 0 1 8 0v3"/>');
  static const alerta = SsIconData(
      '<path d="M12 8v5M12 16.5v.5"/><path d="M10.3 3.9 2.5 17.5A2 2 0 0 0 4.2 20.5h15.6a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0Z"/>');
  static const erro = SsIconData('<circle cx="12" cy="12" r="9"/><path d="M12 8v5M12 16v.5"/>');
  static const semConexao = SsIconData(
      '<path d="M2 8.5a15 15 0 0 1 20 0M5 12a10 10 0 0 1 14 0M8.5 15.5a5 5 0 0 1 7 0M12 19h.01M3 3l18 18"/>');

  // Pessoas e contato
  static const usuario = SsIconData('<circle cx="12" cy="8" r="4"/><path d="M4 21c1.5-4 4.5-6 8-6s6.5 2 8 6"/>');
  static const pessoa = SsIconData('<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c1-3.5 3.5-5 6.5-5s5.5 1.5 6.5 5"/>');
  static const clienteNovo =
      SsIconData('<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c1-3.5 3.5-5 6.5-5s5.5 1.5 6.5 5M19 8v6M16 11h6"/>');
  static const telefone = SsIconData(
      '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2"/>');
  static const whatsapp = SsIconData(
      '<path d="M4 20l1.3-4A8 8 0 1 1 8 19z"/><path d="M9 9.5c0 2.5 3 5.5 5.5 5.5l1-1.5-2-1-1 .8a4 4 0 0 1-1.8-1.8l.8-1-1-2z"/>');
  static const email = SsIconData('<rect x="3" y="5" width="18" height="14" rx="3"/><path d="m4 7 8 6 8-6"/>');
  static const sol = SsIconData('<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>');
}

/// Desenha um [SsIconData] na cor do tema (padrão: `textSecondary`).
class SsIcon extends StatelessWidget {
  const SsIcon(this.icon, {super.key, this.size = 20, this.color, this.strokeWidth = 1.5, this.semanticLabel});

  final SsIconData icon;
  final double size;
  final Color? color;
  final double strokeWidth;
  final String? semanticLabel;

  static String _hex(Color c) {
    String h(double v) => (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    return '#${h(c.r)}${h(c.g)}${h(c.b)}';
  }

  static String svg(SsIconData icon, Color color, double strokeWidth) {
    final cor = _hex(color);
    final opacidade = color.a < 1 ? ' opacity="${color.a.toStringAsFixed(3)}"' : '';
    final pintura = icon.filled
        ? 'fill="$cor" stroke="none"'
        : 'fill="none" stroke="$cor" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round"';
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" $pintura$opacidade>${icon.body}</svg>';
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? context.ss.textSecondary;
    return SizedBox.square(
      dimension: size,
      child: SvgPicture.string(
        svg(icon, c, strokeWidth),
        width: size,
        height: size,
        semanticsLabel: semanticLabel,
        excludeFromSemantics: semanticLabel == null,
      ),
    );
  }
}

/// Logo line-art (sacola/loja) do login e da sidebar.
class SsLogo extends StatelessWidget {
  const SsLogo({super.key, this.size = 56, this.color});

  final double size;
  final Color? color;

  static const _body = '<path d="M8 18 11 9h26l3 9"/>'
      '<path d="M8 18c0 2.2 1.8 4 4 4s4-1.8 4-4c0 2.2 1.8 4 4 4s4-1.8 4-4c0 2.2 1.8 4 4 4s4-1.8 4-4c0 2.2 1.8 4 4 4s4-1.8 4-4"/>'
      '<path d="M11 22v17h26V22"/>'
      '<path d="M27 27.5c-.6-1-1.7-1.5-3-1.5-1.7 0-3 .9-3 2.2 0 3 6 1.6 6 4.6 0 1.3-1.3 2.2-3 2.2-1.3 0-2.5-.5-3.1-1.5M24 24.5V26M24 34.5V36"/>';

  @override
  Widget build(BuildContext context) {
    final c = SsIcon._hex(color ?? context.ss.accent);
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" fill="none" stroke="$c" stroke-width="1.4" '
      'stroke-linecap="round" stroke-linejoin="round">$_body</svg>',
      width: size,
      height: size,
      semanticsLabel: 'Logo StoreSync',
    );
  }
}
