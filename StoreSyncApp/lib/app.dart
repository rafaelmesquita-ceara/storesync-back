import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/guards.dart';
import 'app/router.dart';
import 'core/auth/session.dart';
import 'core/providers.dart';
import 'theme/ss_theme.dart';

/// Rotas do app: o redirecionamento segue a sessão (login, abertura, módulos sem acesso).
final routerProvider = Provider<GoRouter>((ref) {
  final mudou = ValueNotifier<int>(0);
  ref.listen(sessaoProvider, (_, _) => mudou.value++);
  final router = criarRouter(
    // SS_ROTA abre direto numa tela no desenvolvimento: --dart-define=SS_ROTA=/dev/componentes
    initialLocation: const String.fromEnvironment('SS_ROTA', defaultValue: '/'),
    vendedor: () => ref.read(usuarioProvider)?.vendedor ?? false,
    redirect: (_, state) => redirecionar(ref.read(sessaoProvider), state.uri),
    refreshListenable: mudou,
  );
  ref.onDispose(() {
    router.dispose();
    mudou.dispose();
  });
  return router;
});

class StoreSyncApp extends ConsumerWidget {
  const StoreSyncApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'StoreSync',
      debugShowCheckedModeBanner: false,
      theme: SsTheme.light(),
      darkTheme: SsTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
