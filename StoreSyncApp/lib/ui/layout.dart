import 'package:flutter/material.dart';

import '../theme/ss_theme.dart';
import 'buttons.dart';
import 'icons.dart';

/// Rótulo de seção em caixa alta ("CADASTROS").
class SsSectionLabel extends StatelessWidget {
  const SsSectionLabel(this.text, {super.key, this.trailing, this.padding = const EdgeInsets.only(top: SsSpacing.xl, bottom: SsSpacing.xs)});
  final String text;
  final Widget? trailing;

  /// Respiro padrão entre seções: 24 em cima, 8 embaixo.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final label = Text(text.toUpperCase(), style: SsTypography.overline(context.ss.textMuted));
    return Padding(
      padding: padding,
      child: trailing == null ? label : Row(children: [Expanded(child: label), trailing!]),
    );
  }
}

/// Cartão com borda sutil (sem sombra).
class SsCard extends StatelessWidget {
  const SsCard({super.key, required this.child, this.padding = const EdgeInsets.all(SsSpacing.md), this.onTap, this.color, this.radius = SsRadii.lg, this.borderColor});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final r = BorderRadius.circular(radius);
    return Material(
      color: color ?? c.surface,
      shape: RoundedRectangleBorder(borderRadius: r, side: BorderSide(color: borderColor ?? c.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Topo das telas: sem fundo próprio (herda o bg), voltar, título/subtítulo e ações.
class SsTopBar extends StatelessWidget implements PreferredSizeWidget {
  const SsTopBar({super.key, required this.title, this.subtitle, this.onBack, this.actions = const [], this.large = false, this.fechar = false});

  final String title;
  final String? subtitle;

  /// Sem [onBack] e com rota anterior, volta com `Navigator.maybePop`.
  final VoidCallback? onBack;
  final List<Widget> actions;

  /// Título grande de tela raiz ("Menu", "Vendas").
  final bool large;

  /// "X" no lugar da seta (fluxos que se fecham, como o PDV).
  final bool fechar;

  @override
  Size get preferredSize => Size.fromHeight(large ? 64 : 56);

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final podeVoltar = onBack != null || (!large && Navigator.of(context).canPop());
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: preferredSize.height,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: large ? SsSpacing.lg : 6),
          child: Row(
            children: [
              if (podeVoltar)
                SsIconButton(
                  icon: fechar ? SsIcons.fechar : SsIcons.voltar,
                  label: fechar ? 'Fechar' : 'Voltar',
                  size: 44,
                  plain: true,
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                ),
              if (podeVoltar) const SizedBox(width: SsSpacing.xxs),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: large ? t.headlineSmall : t.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (subtitle != null)
                      Text(subtitle!, style: t.bodySmall?.copyWith(color: c.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra inferior fixa de confirmação (fundo `surfaceSunken`, borda no topo).
class SsActionBar extends StatelessWidget {
  const SsActionBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return DecoratedBox(
      decoration: BoxDecoration(color: c.surfaceSunken, border: Border(top: BorderSide(color: c.border))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(SsSpacing.md, SsSpacing.sm, SsSpacing.md, SsSpacing.sm),
          child: child,
        ),
      ),
    );
  }
}

/// Linha "rótulo .... valor" (resumos, totais).
class SsInfoRow extends StatelessWidget {
  const SsInfoRow(this.label, this.value, {super.key, this.valueColor, this.strong = false});
  final String label;
  final String value;
  final Color? valueColor;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: t.bodyMedium?.copyWith(color: c.textSecondary))),
        Text(value,
            style: (strong ? t.titleMedium : t.bodyMedium)?.copyWith(
              color: valueColor ?? c.textPrimary,
              fontWeight: FontWeight.w600,
            )),
      ],
    );
  }
}
