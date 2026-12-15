import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'core/providers.dart';
import 'theme/ss_theme.dart';

/// Rotas do app. O perfil (vendedor) e o redirecionamento de login entram na F2.
final routerProvider = Provider<GoRouter>((ref) {
  // SS_ROTA abre direto numa tela no desenvolvimento: --dart-define=SS_ROTA=/dev/componentes
  final router = criarRouter(initialLocation: const String.fromEnvironment('SS_ROTA', defaultValue: '/'), vendedor: () => false);
  ref.onDispose(router.dispose);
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
