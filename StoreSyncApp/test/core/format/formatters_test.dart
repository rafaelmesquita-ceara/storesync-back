import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:storesync_app/core/format/formatters.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('moeda', () {
    test('formata pt-BR', () {
      expect(Fmt.moeda(1234.56), 'R\$ 1.234,56');
      expect(Fmt.moeda(0), 'R\$ 0,00');
    });
    test('negativo com sinal de menos tipográfico', () {
      expect(Fmt.moeda(-10), '−R\$ 10,00');
    });
    test('sem símbolo', () {
      expect(Fmt.valor(1500), '1.500,00');
    });
    test('parse aceita vírgula e milhar', () {
      expect(Fmt.parseValor('1.234,56'), 1234.56);
      expect(Fmt.parseValor('12,5'), 12.5);
      expect(Fmt.parseValor('R\$ 99,90'), 99.9);
      expect(Fmt.parseValor(''), isNull);
      expect(Fmt.parseValor('abc'), isNull);
    });
  });

  group('datas', () {
    final hoje = DateTime(2026, 12, 14, 10);
    test('data completa e curta', () {
      expect(Fmt.data(DateTime(2026, 1, 5)), '05/01/2026');
      expect(Fmt.dataCurta(DateTime(2026, 1, 5)), '05/01');
    });
    test('relativa: hoje, ontem, amanhã e data', () {
      expect(Fmt.dataRelativa(DateTime(2026, 12, 14, 18), agora: hoje), 'Hoje');
      expect(Fmt.dataRelativa(DateTime(2026, 12, 13), agora: hoje), 'Ontem');
      expect(Fmt.dataRelativa(DateTime(2026, 12, 15), agora: hoje), 'Amanhã');
      expect(Fmt.dataRelativa(DateTime(2026, 12, 1), agora: hoje), '01/12');
    });
    test('vencimento', () {
      expect(Fmt.vencimento(DateTime(2026, 12, 11), agora: hoje), 'Venceu 11/12');
      expect(Fmt.vencimento(DateTime(2026, 12, 14), agora: hoje), 'Vence hoje');
      expect(Fmt.vencimento(DateTime(2026, 12, 20), agora: hoje), 'Vence 20/12');
    });
  });

  group('números', () {
    test('percentual e quantidade', () {
      expect(Fmt.percentual(3.5), '3,5%');
      expect(Fmt.percentual(10), '10%');
      expect(Fmt.quantidade(12), '12 un.');
    });
  });

  group('documentos', () {
    test('CPF e CNPJ', () {
      expect(Fmt.documento('12345678901'), '123.456.789-01');
      expect(Fmt.documento('12345678000199'), '12.345.678/0001-99');
      expect(Fmt.documento('123'), '123');
      expect(Fmt.documento(null), '');
    });
    test('telefone e CEP', () {
      expect(Fmt.telefone('88999999999'), '(88) 99999-9999');
      expect(Fmt.telefone('8833334444'), '(88) 3333-4444');
      expect(Fmt.cep('62010000'), '62010-000');
    });
    test('só dígitos', () {
      expect(Fmt.digitos('123.456.789-01'), '12345678901');
    });
  });
}
