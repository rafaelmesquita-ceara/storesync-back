import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/api_error.dart';
import 'package:storesync_app/core/auth/session.dart';
import 'package:storesync_app/core/auth/token_store.dart';
import 'package:storesync_app/core/auth/usuario.dart';
import 'package:storesync_app/core/providers.dart';

import '../../fakes.dart';
import '../../fixtures.dart';

void main() {
  group('Usuario', () {
    test('lê o /me real: nome do funcionário, perfil e permissões', () {
      final u = Usuario.fromJson(me());
      expect(u.login, 'marcos');
      expect(u.nome, 'Marcos Andrade');
      expect(u.primeiroNome, 'Marcos');
      expect(u.perfil, 'Dono');
      expect(u.isAdmin, isTrue);
      expect(u.nivel(Modulo.financeiro), Nivel.tudo);
    });

    test('sem funcionário usa o login como nome', () {
      final u = Usuario.fromJson(me(semFuncionario: true));
      expect(u.nome, 'marcos');
      expect(u.metaDiaria, isNull);
    });

    test('vendedor: módulos com Nada e meta do cadastro', () {
      final u = Usuario.fromJson(meVendedor());
      expect(u.pode(Modulo.financeiro), isFalse);
      expect(u.pode(Modulo.cadastros), isTrue);
      expect(u.pode(Modulo.cadastros, Nivel.tudo), isFalse);
      expect(u.metaDiaria, 2000);
      expect(u.vendedor, isTrue);
    });

    test('módulo ausente nas permissões conta como Nada', () {
      final u = Usuario.fromJson({...me(), 'permissions': {'vendas': 2}});
      expect(u.nivel(Modulo.usuarios), Nivel.nada);
    });
  });

  group('SessionController', () {
    late FakeApi api;
    late MemoryTokenStore tokens;

    Future<ProviderContainer> criar({Map<String, Object> prefs = const {}}) async {
      final c = ProviderContainer(retry: semRetentativa, overrides: await overridesDeTeste(api: api, tokens: tokens, prefs: prefs));
      addTearDown(c.dispose);
      return c;
    }

    /// Espera sair de "abrindo".
    Future<Sessao> estavel(ProviderContainer c) async {
      for (var i = 0; i < 50 && c.read(sessaoProvider) is SessaoAbrindo; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      return c.read(sessaoProvider);
    }

    setUp(() {
      api = FakeApi({'GET /api/users/me': (_) => me(), 'POST /api/users/login': (_) => loginOk()});
      tokens = MemoryTokenStore();
    });

    test('sem tokens guardados abre sem sessão', () async {
      final c = await criar();
      expect(await estavel(c), isA<SemSessao>());
      expect(api.chamadas('GET /api/users/me'), isEmpty);
    });

    test('com tokens guardados restaura pelo /me', () async {
      await tokens.save(const Tokens(access: 'A', refresh: 'R'));
      final c = await criar();
      final s = await estavel(c);
      expect(s, isA<SessaoAtiva>());
      expect((s as SessaoAtiva).usuario.nome, 'Marcos Andrade');
    });

    test('sem "lembrar acesso" descarta os tokens ao abrir de novo', () async {
      await tokens.save(const Tokens(access: 'A', refresh: 'R'));
      final c = await criar(prefs: {'ss_lembrar': false});
      expect(await estavel(c), isA<SemSessao>());
      expect(await tokens.read(), isNull);
    });

    test('sem rede ao restaurar fica offline e tenta de novo', () async {
      await tokens.save(const Tokens(access: 'A', refresh: 'R'));
      api.on('GET /api/users/me', (_) => const SemRede());
      final c = await criar();
      expect(await estavel(c), isA<SessaoOffline>());

      api.on('GET /api/users/me', (_) => me());
      await c.read(sessaoProvider.notifier).tentarDeNovo();
      expect(c.read(sessaoProvider), isA<SessaoAtiva>());
    });

    test('login guarda os tokens, o último login e carrega as permissões', () async {
      final c = await criar();
      await estavel(c);
      await c.read(sessaoProvider.notifier).entrar('marcos', 'segredo123', lembrar: true);

      expect(c.read(sessaoProvider), isA<SessaoAtiva>());
      expect((await tokens.read())?.access, 'A1');
      expect(c.read(prefsProvider).ultimoLogin, 'marcos');
      final corpo = api.chamadas('POST /api/users/login').single.data as Map;
      expect(corpo, {'login': 'marcos', 'password': 'segredo123'});
    });

    test('login recusado lança o erro e continua sem sessão', () async {
      api.on('POST /api/users/login', (_) => Resp(401, problema(401, 'unauthorized', 'Login ou senha inválidos.')));
      final c = await criar();
      await estavel(c);
      await expectLater(
        c.read(sessaoProvider.notifier).entrar('marcos', 'x', lembrar: true),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 401)),
      );
      expect(c.read(sessaoProvider), isA<SemSessao>());
      expect(await tokens.read(), isNull);
    });

    test('sair revoga o refresh no servidor e limpa os tokens', () async {
      await tokens.save(const Tokens(access: 'A', refresh: 'R9'));
      api.on('POST /api/users/logout', (_) => const Resp(204));
      final c = await criar();
      await estavel(c);
      await c.read(sessaoProvider.notifier).sair();

      expect(c.read(sessaoProvider), isA<SemSessao>());
      expect(await tokens.read(), isNull);
      expect(api.chamadas('POST /api/users/logout').single.data, {'refreshToken': 'R9'});
    });

    test('sair sem rede ainda limpa a sessão local', () async {
      await tokens.save(const Tokens(access: 'A', refresh: 'R9'));
      api.on('POST /api/users/logout', (_) => const SemRede());
      final c = await criar();
      await estavel(c);
      await c.read(sessaoProvider.notifier).sair();
      expect(c.read(sessaoProvider), isA<SemSessao>());
    });

    test('sessão expirada (refresh falhou) volta ao login com aviso', () async {
      await tokens.save(const Tokens(access: 'A', refresh: 'R'));
      final c = await criar();
      await estavel(c);
      c.read(sessionExpiredProvider.notifier).avisar();
      final s = c.read(sessaoProvider);
      expect(s, isA<SemSessao>());
      expect((s as SemSessao).aviso, 'Sua sessão expirou. Entre novamente.');
    });
  });
}
