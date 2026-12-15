import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_error.dart';
import '../providers.dart';
import 'token_store.dart';
import 'usuario.dart';

/// Estado da sessão do app.
sealed class Sessao {
  const Sessao();
}

/// Abrindo o app: lendo os tokens guardados e o `/me`.
class SessaoAbrindo extends Sessao {
  const SessaoAbrindo();
}

/// Precisa entrar. [aviso] explica por que caiu (sessão expirada, usuário inativo).
class SemSessao extends Sessao {
  const SemSessao({this.aviso});
  final String? aviso;
}

/// Há tokens guardados, mas o servidor não respondeu ao abrir.
class SessaoOffline extends Sessao {
  const SessaoOffline(this.erro);
  final ApiError erro;
}

class SessaoAtiva extends Sessao {
  const SessaoAtiva(this.usuario);
  final Usuario usuario;
}

final sessaoProvider = NotifierProvider<SessionController, Sessao>(SessionController.new);

/// Usuário logado (nulo fora da sessão).
final usuarioProvider = Provider<Usuario?>((ref) => switch (ref.watch(sessaoProvider)) {
      SessaoAtiva(:final usuario) => usuario,
      _ => null,
    });

class SessionController extends Notifier<Sessao> {
  static const avisoExpirou = 'Sua sessão expirou. Entre novamente.';

  @override
  Sessao build() {
    ref.listen(sessionExpiredProvider, (_, _) {
      if (state is! SemSessao) state = const SemSessao(aviso: avisoExpirou);
    });
    scheduleMicrotask(_restaurar);
    return const SessaoAbrindo();
  }

  TokenStore get _tokens => ref.read(tokenStoreProvider);

  Future<void> _restaurar() async {
    final prefs = ref.read(prefsProvider);
    if (!prefs.lembrarAcesso) {
      await _tokens.clear();
      state = const SemSessao();
      return;
    }
    if (await _tokens.read() == null) {
      state = const SemSessao();
      return;
    }
    try {
      state = SessaoAtiva(await _carregarMe());
    } on ApiError catch (e) {
      if (e.isNetwork || e.status >= 500) {
        state = SessaoOffline(e);
      } else {
        await _tokens.clear();
        if (state is! SemSessao) state = SemSessao(aviso: e.code == 'user_inactive' ? e.message : null);
      }
    }
  }

  Future<Usuario> _carregarMe() async {
    final j = await ref.read(apiClientProvider).get('/api/users/me');
    return Usuario.fromJson((j as Map).cast<String, Object?>());
  }

  /// Sem rede ao abrir: tenta de novo.
  Future<void> tentarDeNovo() async {
    state = const SessaoAbrindo();
    await _restaurar();
  }

  /// Entra; lança [ApiError] (401 senha errada, 403 `user_inactive`, rede).
  Future<void> entrar(String login, String senha, {required bool lembrar}) async {
    final api = ref.read(apiClientProvider);
    final r = (await api.post('/api/users/login', data: {'login': login.trim(), 'password': senha}) as Map).cast<String, Object?>();
    await _tokens.save(Tokens(access: r['token']! as String, refresh: r['refreshToken']! as String));
    final prefs = ref.read(prefsProvider);
    await prefs.setLembrarAcesso(lembrar);
    await prefs.setUltimoLogin(login.trim());
    try {
      state = SessaoAtiva(await _carregarMe());
    } on ApiError {
      await _tokens.clear();
      rethrow;
    }
  }

  /// Recarrega o `/me` (perfil ou permissões mudaram).
  Future<void> atualizar() async {
    if (state is! SessaoAtiva) return;
    try {
      state = SessaoAtiva(await _carregarMe());
    } on ApiError {
      // Mantém o que tem; o 401 já derruba a sessão pelo refresh.
    }
  }

  /// Sai: revoga o refresh no servidor (sem esperar rede) e limpa o aparelho.
  Future<void> sair() async {
    final t = await _tokens.read();
    if (t != null) {
      try {
        await ref.read(apiClientProvider).post('/api/users/logout', data: {'refreshToken': t.refresh});
      } on ApiError {
        // Offline: o token expira sozinho no servidor.
      }
    }
    await _tokens.clear();
    state = const SemSessao();
  }
}
