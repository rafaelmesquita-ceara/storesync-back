import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:storesync_app/theme/ss_theme.dart';

/// Monta [child] com o tema escuro e pt-BR, dentro de um Scaffold.
Future<void> pumpUi(WidgetTester tester, Widget child, {Size size = const Size(420, 880)}) async {
  await initializeDateFormatting('pt_BR');
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(MaterialApp(
    theme: SsTheme.dark(),
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: child),
  ));
}

/// Contexto dentro do app de teste (para abrir diálogos e sheets).
BuildContext ctx(WidgetTester tester) => tester.element(find.byType(Scaffold).first);
