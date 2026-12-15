import 'package:flutter/material.dart';

import '../theme/ss_theme.dart';
import 'icons.dart';

/// Quadrado de 40 px com iniciais (pessoas) ou ícone (coisas).
class SsAvatar extends StatelessWidget {
  const SsAvatar.initials(String name, {super.key, this.size = 40})
      : _name = name,
        icon = null,
        iconColor = null;
  const SsAvatar.icon(SsIconData this.icon, {super.key, this.size = 40, this.iconColor}) : _name = null;

  final String? _name;
  final SsIconData? icon;
  final Color? iconColor;
  final double size;

  /// "Ana Souza" → "AS"; "root" → "RO".
  static String iniciais(String nome) {
    final todas = nome.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (todas.isEmpty) return '?';
    // Ignora palavras que não começam com letra ("Ana Souza 912435" → AS).
    final comLetra = todas.where((p) => RegExp(r'^\p{L}', unicode: true).hasMatch(p)).toList();
    final partes = comLetra.isEmpty ? todas : comLetra;
    if (partes.length == 1) {
      final p = partes.first;
      return (p.length >= 2 ? p.substring(0, 2) : p).toUpperCase();
    }
    return (partes.first[0] + partes.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.surfaceRaised, borderRadius: BorderRadius.circular(size * 0.3)),
      child: icon != null
          ? SsIcon(icon!, size: size * 0.45, color: iconColor ?? c.textSecondary)
          : Text(iniciais(_name!),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: c.accent, fontWeight: FontWeight.w700)),
    );
  }
}

/// Item de lista: avatar + título + subtítulo + valor/status à direita (60–68 px).
class SsListItem extends StatelessWidget {
  const SsListItem({
    super.key,
    this.leading,
    required this.title,
    this.titleWidget,
    this.subtitle,
    this.subtitleColor,
    this.value,
    this.valueColor,
    this.riscado = false,
    this.status,
    this.trailing,
    this.onTap,
    this.divider = true,
    this.enabled = true,
    this.selected = false,
    this.accentBar,
  });

  final Widget? leading;
  final String title;

  /// Substitui o texto do título (ex.: trecho buscado em destaque).
  final Widget? titleWidget;
  final String? subtitle;
  final Color? subtitleColor;

  /// Valor à direita (R$), com números tabulares.
  final String? value;
  final Color? valueColor;

  /// Valor riscado (venda cancelada).
  final bool riscado;

  /// Status embaixo do valor (ex.: [SsBadgeText]).
  final Widget? status;

  /// Substitui valor/status (ex.: chevron, badge).
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;
  final bool enabled;

  /// Linha selecionada (painel de detalhe na web).
  final bool selected;

  /// Barra de cor à esquerda (prazo no financeiro).
  final Color? accentBar;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final direita = trailing ??
        (value == null && status == null
            ? null
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (value != null)
                    Text(value!,
                        style: t.titleSmall?.copyWith(
                          color: riscado ? c.textMuted : (valueColor ?? c.textPrimary),
                          decoration: riscado ? TextDecoration.lineThrough : null,
                          decorationColor: c.textMuted,
                        )),
                  if (status != null) ...[const SizedBox(height: 4), status!],
                ],
              ));

    return Opacity(
      opacity: enabled ? 1 : SsOpacity.disabled + 0.1,
      child: Material(
        color: selected ? c.surfaceRaised : Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            decoration: BoxDecoration(
              border: divider ? Border(bottom: BorderSide(color: c.surfaceRaised)) : null,
            ),
            padding: const EdgeInsets.symmetric(horizontal: SsSpacing.screen, vertical: 10),
            child: Row(
              children: [
                if (accentBar != null) ...[
                  Container(width: 3, height: 36, decoration: BoxDecoration(color: accentBar, borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: SsSpacing.sm),
                ],
                if (leading != null) ...[leading!, const SizedBox(width: SsSpacing.sm)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DefaultTextStyle.merge(
                        style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: titleWidget ?? Text(title),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: t.bodySmall?.copyWith(
                            color: subtitleColor ?? c.textMuted,
                            fontWeight: subtitleColor != null ? FontWeight.w600 : null,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (direita != null) ...[const SizedBox(width: SsSpacing.sm), direita],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Linha de navegação (Menu, Configurações): ícone + texto + info + chevron, 52 px.
class SsNavRow extends StatelessWidget {
  const SsNavRow({super.key, this.icon, required this.label, this.info, this.infoColor, this.onTap, this.divider = true, this.locked = false});

  final SsIconData? icon;
  final String label;
  final String? info;
  final Color? infoColor;
  final VoidCallback? onTap;
  final bool divider;

  /// Sem permissão: cadeado no lugar do chevron.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 52,
        // Margem dentro do cartão; o divisor fica recuado dos dois lados.
        margin: const EdgeInsets.symmetric(horizontal: SsSpacing.md),
        decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: c.surfaceRaised)) : null),
        child: Row(
          children: [
            if (icon != null) ...[
              SsIcon(icon!, size: 20, color: c.textSecondary),
              const SizedBox(width: SsSpacing.sm),
            ],
            Expanded(child: Text(label, style: t.bodyLarge)),
            if (info != null) ...[
              Text(info!, style: t.labelMedium?.copyWith(color: infoColor ?? c.textMuted)),
              if (onTap != null || locked) const SizedBox(width: SsSpacing.xs),
            ],
            if (onTap != null || locked)
              SsIcon(locked ? SsIcons.cadeado : SsIcons.avancar, size: 16, color: c.textMuted, strokeWidth: 1.6),
          ],
        ),
      ),
    );
  }
}
