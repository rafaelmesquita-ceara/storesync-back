import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/health.dart';
import '../../core/auth/session.dart';
import '../../core/providers.dart';
import '../../theme/ss_theme.dart';
import '../../ui/ui.dart';

/// Abertura do app: logo enquanto restaura a sessão; sem rede, explica e tenta de novo.
class AbrindoPage extends ConsumerWidget {
  const AbrindoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.ss;
    final sessao = ref.watch(sessaoProvider);
    if (sessao is! SessaoOffline) {
      return Scaffold(body: Center(child: SsLogo(size: 56, color: c.accent)));
    }
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SsErrorState(
                error: sessao.erro,
                title: 'Sem conexão com o servidor',
                message: 'Não deu para falar com ${hostDe(ref.watch(apiUrlProvider))}. '
                    'Confira a internet e tente de novo.',
                onRetry: () => ref.read(sessaoProvider.notifier).tentarDeNovo(),
              ),
            ),
            TextButton(
              onPressed: () => ref.read(sessaoProvider.notifier).sair(),
              child: Text('Entrar com outra conta ou servidor', style: t.labelLarge?.copyWith(color: c.textSecondary)),
            ),
            const SizedBox(height: SsSpacing.lg),
          ],
        ),
      ),
    );
  }
}
