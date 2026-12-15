import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  testWidgets('abre no login quando não há sessão', (tester) async {
    await pumpApp(tester, api: FakeApi());
    expect(find.text('StoreSync'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });
}
