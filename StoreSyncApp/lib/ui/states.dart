import 'package:flutter/material.dart';

import '../core/api/api_error.dart';
import '../theme/ss_theme.dart';
import 'icons.dart';

/// Brilho que varre da esquerda para a direita (1,2 s, repete).
class SsShimmer extends StatefulWidget {
  const SsShimmer({super.key, required this.child});
  final Widget child;

  @override
  State<SsShimmer> createState() => _SsShimmerState();
}

class _SsShimmerState extends State<SsShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brilho = context.ss.textPrimary.withValues(alpha: 0.06);
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) {
          final x = -1.0 + 3 * _a.value;
          return LinearGradient(
            begin: Alignment(x - 1, 0),
            end: Alignment(x, 0),
            colors: [Colors.transparent, brilho, Colors.transparent],
          ).createShader(r);
        },
        child: child,
      ),
    );
  }
}

/// Bloco do skeleton.
class SsSkeletonBox extends StatelessWidget {
  const SsSkeletonBox({super.key, this.width, required this.height, this.radius = 6, this.strong = false});
  final double? width;
  final double height;
  final double radius;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    // #3B332A no escuro: entre surfaceRaised e borderStrong.
    final cor = strong ? Color.lerp(c.surfaceRaised, c.borderStrong, 0.45)! : c.surfaceRaised;
    return Container(width: width, height: height, decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(radius)));
  }
}

/// Linha de skeleton no formato de [SsListItem].
class SsSkeletonRow extends StatelessWidget {
  const SsSkeletonRow({super.key, this.seed = 0});
  final int seed;

  @override
  Widget build(BuildContext context) {
    const larguras = [0.6, 0.72, 0.5, 0.66];
    const sub = [0.4, 0.34, 0.44, 0.3];
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: SsSpacing.screen),
        child: Row(
          children: [
            const SsSkeletonBox(width: 40, height: 40, radius: 12),
            const SizedBox(width: SsSpacing.sm),
            Expanded(
              child: LayoutBuilder(
                builder: (_, b) => Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SsSkeletonBox(width: b.maxWidth * larguras[seed % 4], height: 12, strong: true),
                    const SizedBox(height: 8),
                    SsSkeletonBox(width: b.maxWidth * sub[seed % 4], height: 10),
                  ],
                ),
              ),
            ),
            const SizedBox(width: SsSpacing.sm),
            SsSkeletonBox(width: 52.0 + (seed % 3) * 6, height: 12, strong: true),
          ],
        ),
      ),
    );
  }
}

class SsSkeletonList extends StatelessWidget {
  const SsSkeletonList({super.key, this.count = 6});
  final int count;

  @override
  Widget build(BuildContext context) => SsShimmer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 0; i < count; i++) SsSkeletonRow(seed: i)],
        ),
      );
}

class _StateBox extends StatelessWidget {
  const _StateBox({required this.badge, required this.title, this.message, this.action});
  final Widget badge;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(SsSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              badge,
              const SizedBox(height: SsSpacing.sm),
              Text(title, style: t.titleSmall, textAlign: TextAlign.center),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(message!, style: t.bodySmall?.copyWith(color: c.textMuted, height: 1.4), textAlign: TextAlign.center),
              ],
              if (action != null) ...[const SizedBox(height: SsSpacing.md), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Estado vazio com ação (borda tracejada, ícone dourado).
class SsEmptyState extends StatelessWidget {
  const SsEmptyState({super.key, required this.icon, required this.title, this.message, this.actionLabel, this.onAction});

  final SsIconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    return _StateBox(
      badge: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: c.borderStrong)),
        child: SsIcon(icon, size: 26, color: c.accent, strokeWidth: 1.3),
      ),
      title: title,
      message: message,
      action: actionLabel == null
          ? null
          : FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text(actionLabel!),
            ),
    );
  }
}

/// Estado de erro com "Tentar novamente".
class SsErrorState extends StatelessWidget {
  const SsErrorState({super.key, this.error, this.title, this.message, required this.onRetry});

  final ApiError? error;
  final String? title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final rede = error?.isNetwork ?? true;
    return _StateBox(
      badge: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.dangerBase.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
        child: SsIcon(rede ? SsIcons.semConexao : SsIcons.erro, size: 26, color: c.danger, strokeWidth: 1.4),
      ),
      title: title ?? 'Não carregou',
      message: message ?? (rede ? 'Verifique a internet e tente de novo.' : error?.message),
      action: onRetry == null
          ? null
          : OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: const Text('Tentar novamente'),
            ),
    );
  }
}

/// Barras de etapa (fluxo de comissão).
class SsStepper extends StatelessWidget {
  const SsStepper({super.key, required this.labels, required this.current});
  final List<String> labels;

  /// Índice da etapa atual (0-based).
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: SsMotion.base,
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= current ? c.accent : c.surfaceRaised,
                    borderRadius: BorderRadius.circular(SsRadii.pill),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${i + 1} · ${labels[i]}',
                  style: t.labelMedium?.copyWith(color: i == current ? c.accent : (i < current ? c.textSecondary : c.textMuted)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Pílula "Caixa aberto / fechado" com ponto colorido.
class SsCashStatus extends StatelessWidget {
  const SsCashStatus({super.key, required this.aberto, this.detail, this.onTap});
  final bool aberto;

  /// Ex.: "08:12".
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ss;
    final t = Theme.of(context).textTheme;
    return Material(
      color: c.surface,
      shape: StadiumBorder(side: BorderSide(color: c.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: aberto ? c.success : c.textMuted, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(aberto ? 'Caixa aberto' : 'Caixa fechado', style: t.labelLarge),
              if (detail != null) Text(' · $detail', style: t.labelLarge?.copyWith(color: c.textMuted)),
            ],
          ),
        ),
      ),
    );
  }
}
