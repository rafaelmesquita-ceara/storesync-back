import 'package:flutter/widgets.dart';

import '../../core/auth/usuario.dart';
import '../../ui/ui.dart';

/// Ação pontual sem "Tudo" no módulo: explica o motivo e quem pode fazer (HANDOFF §6.7).
Future<void> avisarSemPermissao(BuildContext context, {required String acao, required Modulo modulo}) => showSsBlocked(
      context,
      title: 'Sem permissão',
      message: '$acao pede acesso "Tudo" em ${modulo.rotulo}. '
          'Peça ao dono da loja para ajustar seu perfil em Usuários e perfis.',
      icon: SsIcons.cadeado,
    );
