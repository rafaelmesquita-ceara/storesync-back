import 'package:flutter/material.dart';

import 'package:go_router/go_router.dart';

import '../ui/ui.dart';

/// Tela provisória das rotas ainda não implementadas (some fase a fase).
class EmBreve extends StatelessWidget {
  const EmBreve({super.key, required this.titulo, this.raiz = false, this.fase});

  final String titulo;

  /// Tela raiz de aba: título grande, sem voltar.
  final bool raiz;

  /// Ex.: "F3".
  final String? fase;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SsTopBar(title: titulo, large: raiz),
      body: SsEmptyState(
        icon: SsIcons.configuracoes,
        title: 'Em construção',
        message: fase == null ? 'Esta tela chega numa próxima versão.' : 'Esta tela chega na fase $fase.',
      ),
    );
  }
}

/// Rota desconhecida (link antigo ou digitado errado).
class NaoEncontrada extends StatelessWidget {
  const NaoEncontrada({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SsTopBar(title: 'Página não encontrada', onBack: () => context.go('/')),
      body: SsEmptyState(
        icon: SsIcons.buscar,
        title: 'Página não encontrada',
        message: 'O endereço não existe ou mudou.',
        actionLabel: 'Ir para o Início',
        onAction: () => context.go('/'),
      ),
    );
  }
}
