import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/ss_theme.dart';
import '../ui/icons.dart';

/// Abas da barra inferior, na ordem dos ramos do [StatefulShellRoute].
enum SsAba { inicio, vendas, financeiro, estoque, menu }

/// Moldura das telas raiz: conteúdo + barra inferior (HANDOFF §5).
class SsShell extends StatelessWidget {
  const SsShell({super.key, required this.navigationShell, required this.vendedor});

  final StatefulNavigationShell navigationShell;

  /// Vendedor vê Estoque no lugar de Financeiro.
  final bool vendedor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: SsBottomBar(
        atual: SsAba.values[navigationShell.currentIndex],
        vendedor: vendedor,
        onAba: (a) => navigationShell.goBranch(a.index, initialLocation: a.index == navigationShell.currentIndex),
        onVender: () => context.push('/vendas/nova'),
      ),
    );
  }
}

/// Barra inferior: Início · Vendas · [Vender] · Financeiro/Estoque · Menu.
class SsBottomBar extends StatelessWidget {
  const SsBottomBar({super.key, required this.atual, required this.onAba, required this.onVender, this.vendedor = false});

  final SsAba atual;
  final ValueChanged<SsAba> onAba;
  final VoidCallback onVender;
  final bool vendedor;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final baixo = MediaQuery.viewPaddingOf(context).bottom;
    Widget aba(SsAba a, SsIconData icone, String rotulo) => Expanded(
      flex: 5,
      child: _BarItem(icon: icone, label: rotulo, ativo: atual == a, onTap: () => onAba(a)),
    );

    // A barra tem a faixa de 26 px acima dela (transparente) para o Vender receber toques
    // na parte que sobe; o Scaffold usa extendBody, então o conteúdo passa por trás dessa faixa.
    return SizedBox(
      height: SsBottomBar.subida + SsSpacing.xs + 52 + (baixo > 0 ? baixo : SsSpacing.sm),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: SsBottomBar.subida,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
            ),
          ),
          Positioned(
            left: SsSpacing.xs,
            right: SsSpacing.xs,
            top: SsBottomBar.subida + SsSpacing.xs,
            height: 52,
            child: Row(
              children: [
                aba(SsAba.inicio, SsIcons.inicio, 'Início'),
                aba(SsAba.vendas, SsIcons.vendas, 'Vendas'),
                const Spacer(flex: 6),
                if (vendedor) aba(SsAba.estoque, SsIcons.pacote, 'Estoque') else aba(SsAba.financeiro, SsIcons.financeiro, 'Financeiro'),
                aba(SsAba.menu, SsIcons.menu, 'Menu'),
              ],
            ),
          ),
          Positioned(
            top: SsSpacing.xs,
            left: 0,
            right: 0,
            child: Center(child: _Vender(onTap: onVender)),
          ),
        ],
      ),
    );
  }

  /// Quanto o botão Vender sobe acima da barra.
  static const double subida = 26;
}

class _BarItem extends StatelessWidget {
  const _BarItem({required this.icon, required this.label, required this.ativo, required this.onTap});
  final SsIconData icon;
  final String label;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final cor = ativo ? c.accent : c.textMuted;
    return Semantics(
      button: true,
      selected: ativo,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SsIcon(icon, size: 22, color: cor, strokeWidth: ativo ? 1.6 : 1.5),
            const SizedBox(height: SsSpacing.xxs),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: TextStyle(fontSize: 11, fontWeight: ativo ? FontWeight.w700 : FontWeight.w600, color: cor),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quadrado dourado de 60 px que sobe 26 px acima da barra.
class _Vender extends StatelessWidget {
  const _Vender({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Semantics(
      button: true,
      label: 'Vender: nova venda',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.accent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.bg, width: 4),
              ),
              child: SsIcon(SsIcons.vender, size: 26, color: c.onAccent, strokeWidth: 1.8),
            ),
            const SizedBox(height: SsSpacing.xxs),
            Text(
              'Vender',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
