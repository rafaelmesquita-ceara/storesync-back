import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:storesync_app/app.dart';
import 'package:storesync_app/app/shell.dart';
import 'package:storesync_app/core/prefs/app_prefs.dart';
import 'package:storesync_app/core/providers.dart';

void main() {
  testWidgets('abre no Início com a barra inferior', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = AppPrefs(await SharedPreferences.getInstance(), padraoApi: 'http://api');

    await tester.pumpWidget(ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: const StoreSyncApp(),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(SsBottomBar), findsOneWidget);
    expect(find.text('Início'), findsWidgets);
  });
}
