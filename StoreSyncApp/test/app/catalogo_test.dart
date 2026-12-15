import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/app/catalogo.dart';

import '../helpers.dart';

void main() {
  testWidgets('catálogo desenha todos os componentes sem erro de layout', (t) async {
    await pumpUi(t, const CatalogoComponentes());
    await t.pump();
    await t.scrollUntilVisible(find.text('Toast'), 300, scrollable: find.byType(Scrollable).first);
    await t.pump();
    expect(find.text('Toast'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
