import 'package:flutter/material.dart';

import '../theme/ss_theme.dart';
import 'buttons.dart';
import 'fields.dart' show SsOption;
import 'icons.dart';

/// Bottom sheet do design: raio 24 no topo, alça, borda forte, título e subtítulo.
Future<T?> showSsSheet<T>(
  BuildContext context, {
  String? title,
  String? subtitle,
  required WidgetBuilder builder,
  bool scrollable = true,
}) {
  return showModalBottomSheet<T>(
    // Por cima da barra inferior também nas abas (navegador raiz).
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    builder: (ctx) {
      final c = ctx.ss;
      final t = Theme.of(ctx).textTheme;
      final corpo = Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(SsSpacing.lg, 10, SsSpacing.lg, SsSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: c.borderStrong, borderRadius: BorderRadius.circular(SsRadii.pill)),
                ),
              ),
              const SizedBox(height: 14),
              if (title != null) Text(title, style: t.titleMedium?.copyWith(fontSize: 17)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle, style: t.bodyMedium?.copyWith(color: c.textMuted, fontSize: 13)),
              ],
              if (title != null || subtitle != null) const SizedBox(height: 14),
              Flexible(child: builder(ctx)),
            ],
          ),
        ),
      );
      return scrollable ? SingleChildScrollView(child: corpo) : corpo;
    },
  );
}

/// Lista de opções num sheet (usado pelo [SsSelectField]).
Future<SsOption<T>?> showSsOptions<T>(BuildContext context, {required String title, required List<SsOption<T>> options, T? selected}) {
  return showSsSheet<SsOption<T>>(
    context,
    title: title,
    builder: (ctx) {
      final c = ctx.ss;
      final t = Theme.of(ctx).textTheme;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final o in options)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: o.enabled ? () => Navigator.of(ctx).pop(o) : null,
              child: Container(
                constraints: const BoxConstraints(minHeight: 52),
                padding: const EdgeInsets.symmetric(horizontal: SsSpacing.sm, vertical: 10),
                decoration: BoxDecoration(
                  color: o.value == selected ? c.surfaceRaised : null,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.label, style: t.bodyLarge?.copyWith(color: o.enabled ? c.textPrimary : c.textMuted)),
                          if (o.subtitle != null) Text(o.subtitle!, style: t.bodySmall?.copyWith(color: c.textMuted)),
                        ],
                      ),
                    ),
                    if (o.value == selected) SsIcon(SsIcons.check, size: 18, color: c.accent, strokeWidth: 2),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _DialogShell extends StatelessWidget {
  const _DialogShell({required this.icon, required this.iconColor, required this.iconBg, required this.title, this.message, this.bullets, required this.actions});

  final SsIconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String? message;
  final List<String>? bullets;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    final texto = t.bodyMedium?.copyWith(color: c.textSecondary, height: 1.5);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: SsSpacing.lg, vertical: SsSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(SsSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
                child: SsIcon(icon, size: 20, color: iconColor, strokeWidth: 1.6),
              ),
              const SizedBox(height: SsSpacing.sm),
              Text(title, style: t.titleMedium?.copyWith(fontSize: 17)),
              if (message != null) ...[const SizedBox(height: SsSpacing.sm), Text(message!, style: texto)],
              if (bullets != null)
                for (final b in bullets!)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text('•  ', style: texto), Expanded(child: Text(b, style: texto))],
                    ),
                  ),
              const SizedBox(height: SsSpacing.md),
              Row(children: [for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: actions[i])]]),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirmação de ação destrutiva/irreversível: [Manter] [Ação]. Devolve `true` se confirmou.
Future<bool> showSsConfirm(
  BuildContext context, {
  required String title,
  String? message,
  List<String>? consequences,
  required String confirmLabel,
  String cancelLabel = 'Voltar',
  bool destructive = true,
  SsIconData icon = SsIcons.alerta,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final c = ctx.ss;
      return _DialogShell(
        icon: icon,
        iconColor: destructive ? c.danger : c.accent,
        iconBg: destructive ? c.dangerTint : c.accentTint,
        title: title,
        message: message,
        bullets: consequences,
        actions: [
          _DialogSecondary(label: cancelLabel, onPressed: () => Navigator.of(ctx).pop(false)),
          destructive
              ? SsButton.destructiveSolid(label: confirmLabel, onPressed: () => Navigator.of(ctx).pop(true))
              : SsButton.primary(label: confirmLabel, height: 48, onPressed: () => Navigator.of(ctx).pop(true)),
        ],
      );
    },
  );
  return r ?? false;
}

/// "Não dá para fazer": motivo + saída ("Ver produtos"), ou só "Entendi".
Future<void> showSsBlocked(
  BuildContext context, {
  required String title,
  required String message,
  String? actionLabel,
  VoidCallback? onAction,
  String closeLabel = 'Entendi',
  SsIconData icon = SsIcons.cadeado,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final c = ctx.ss;
      return _DialogShell(
        icon: icon,
        iconColor: c.warning,
        iconBg: c.warningTint,
        title: title,
        message: message,
        actions: [
          _DialogSecondary(label: actionLabel == null ? closeLabel : 'Fechar', onPressed: () => Navigator.of(ctx).pop()),
          if (actionLabel != null)
            SsButton.primary(
              label: actionLabel,
              height: 48,
              onPressed: () {
                Navigator.of(ctx).pop();
                onAction?.call();
              },
            ),
        ],
      );
    },
  );
}

class _DialogSecondary extends StatelessWidget {
  const _DialogSecondary({required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        backgroundColor: Colors.transparent,
        side: BorderSide(color: c.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

enum SsToastTone { success, error, info }

/// Toast discreto (creme no tema escuro); erro em fundo escuro com borda vermelha.
void showSsToast(
  BuildContext context,
  String message, {
  SsToastTone tone = SsToastTone.success,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  final c = context.ss;
  final t = Theme.of(context).textTheme;
  final escuro = Theme.of(context).brightness == Brightness.dark;
  final erro = tone == SsToastTone.error;
  // Toast invertido: no escuro, fundo creme e cores do tema claro.
  final inv = escuro ? SsColors.light : SsColors.dark;
  final bg = erro ? c.surfaceRaised : c.textPrimary;
  final fg = erro ? c.textPrimary : c.bg;
  final icone = switch (tone) {
    SsToastTone.success => SsIcon(SsIcons.check, size: 20, color: inv.success, strokeWidth: 2),
    SsToastTone.error => SsIcon(SsIcons.erro, size: 20, color: c.danger, strokeWidth: 1.8),
    SsToastTone.info => SsIcon(SsIcons.erro, size: 20, color: inv.accent, strokeWidth: 1.8),
  };
  final acao = erro ? c.accent : inv.accent;

  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    duration: duration,
    behavior: SnackBarBehavior.floating,
    backgroundColor: bg,
    elevation: 0,
    padding: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: SsRadii.field,
      side: erro ? BorderSide(color: c.danger.withValues(alpha: 0.45)) : BorderSide.none,
    ),
    content: SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.only(left: 14, right: 8),
        child: Row(
          children: [
            icone,
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: t.bodyMedium?.copyWith(color: fg, fontWeight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            if (actionLabel != null)
              TextButton(
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  onAction?.call();
                },
                style: TextButton.styleFrom(foregroundColor: acao, minimumSize: const Size(48, 40)),
                child: Text(actionLabel, style: t.bodyMedium?.copyWith(color: acao, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
      ),
    ),
  ));
}
