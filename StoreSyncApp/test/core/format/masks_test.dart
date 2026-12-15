import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/format/masks.dart';

TextEditingValue v(String s) => TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));

String aplica(TextInputFormatter f, String digitado) =>
    f.formatEditUpdate(TextEditingValue.empty, v(digitado)).text;

void main() {
  group('MoneyMask (centavos da direita para a esquerda)', () {
    final f = MoneyMask();
    test('digitos viram valor com 2 casas', () {
      expect(aplica(f, '5'), '0,05');
      expect(aplica(f, '124990'), '1.249,90');
      expect(aplica(f, '100000000'), '1.000.000,00');
    });
    test('ignora letras e zera vazio', () {
      expect(aplica(f, 'a1b2'), '0,12');
      expect(aplica(f, ''), '');
    });
    test('cursor fica no fim', () {
      final r = f.formatEditUpdate(TextEditingValue.empty, v('1234'));
      expect(r.selection.baseOffset, r.text.length);
    });
    test('valor de volta', () {
      expect(MoneyMask.parse('1.249,90'), 1249.90);
      expect(MoneyMask.parse(''), isNull);
      expect(MoneyMask.format(1249.9), '1.249,90');
    });
  });

  group('DocumentoMask', () {
    final f = DocumentoMask();
    test('CPF enquanto tiver até 11 dígitos', () {
      expect(aplica(f, '123'), '123');
      expect(aplica(f, '1234567'), '123.456.7');
      expect(aplica(f, '12345678901'), '123.456.789-01');
    });
    test('vira CNPJ a partir de 12 dígitos e para em 14', () {
      expect(aplica(f, '123456789012'), '12.345.678/9012');
      expect(aplica(f, '1234567800019999'), '12.345.678/0001-99');
    });
    test('modo fixo PJ', () {
      expect(aplica(DocumentoMask(pessoa: Pessoa.juridica), '12345678'), '12.345.678');
    });
  });

  test('TelefoneMask', () {
    final f = TelefoneMask();
    expect(aplica(f, '88'), '(88');
    expect(aplica(f, '8833334444'), '(88) 3333-4444');
    expect(aplica(f, '88999998888'), '(88) 99999-8888');
  });

  test('CepMask', () {
    expect(aplica(CepMask(), '62010000'), '62010-000');
    expect(aplica(CepMask(), '620'), '620');
  });

  test('DigitosMask limita e tira o resto', () {
    expect(aplica(DigitosMask(max: 13), '78a9-1234567890123'), '7891234567890');
  });
}
