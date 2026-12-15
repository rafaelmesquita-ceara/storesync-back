import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'theme/ss_theme.dart';

class StoreSyncApp extends ConsumerWidget {
  const StoreSyncApp({super.key, this.home});

  /// Tela inicial provisória até as rotas (F1).
  final Widget? home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'StoreSync',
      debugShowCheckedModeBanner: false,
      theme: SsTheme.light(),
      darkTheme: SsTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home ?? const _Inicio(),
    );
  }
}

class _Inicio extends ConsumerStatefulWidget {
  const _Inicio();

  @override
  ConsumerState<_Inicio> createState() => _InicioState();
}

class _InicioState extends ConsumerState<_Inicio> {
  String _status = 'Verificando a API…';

  @override
  void initState() {
    super.initState();
    _verificar();
  }

  Future<void> _verificar() async {
    final api = ref.read(apiClientProvider);
    try {
      await api.get('/health');
      if (mounted) setState(() => _status = 'API conectada em ${api.baseUrl}');
    } catch (e) {
      if (mounted) setState(() => _status = 'Sem conexão com ${api.baseUrl}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ss = context.ss;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('StoreSync', style: SsTypography.brandWordmark(ss.textPrimary)),
            const SizedBox(height: SsSpacing.md),
            Text(_status, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ss.textSecondary)),
          ],
        ),
      ),
    );
  }
}
