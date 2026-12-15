import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

String _so(String s) => s.replaceAll(RegExp(r'\D'), '');

TextEditingValue _fim(String s) => TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));

String _aplica(String d, String mascara) {
  final b = StringBuffer();
  var i = 0;
  for (final c in mascara.split('')) {
    if (i >= d.length) break;
    if (c == '#') {
      b.write(d[i++]);
    } else {
      b.write(c);
    }
  }
  return b.toString();
}

/// Moeda digitada da direita para a esquerda: "1", "12", "124990" → "1.249,90".
class MoneyMask extends TextInputFormatter {
  static final _fmt = NumberFormat.decimalPatternDigits(locale: 'pt_BR', decimalDigits: 2);

  /// Limite de dígitos (até 999.999.999,99).
  static const maxDigitos = 11;

  static String format(num v) => _fmt.format(v);

  static double? parse(String s) {
    final d = _so(s);
    return d.isEmpty ? null : int.parse(d) / 100;
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = _so(newValue.text);
    if (d.isEmpty) return _fim('');
    if (d.length > maxDigitos) d = d.substring(d.length - maxDigitos);
    return _fim(format(int.parse(d) / 100));
  }
}

enum Pessoa { fisica, juridica }

/// CPF até 11 dígitos, CNPJ de 12 a 14 (ou fixo, com [pessoa]).
class DocumentoMask extends TextInputFormatter {
  DocumentoMask({this.pessoa});
  final Pessoa? pessoa;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final d0 = _so(newValue.text);
    final pj = pessoa == Pessoa.juridica || (pessoa == null && d0.length > 11);
    final d = d0.length > (pj ? 14 : 11) ? d0.substring(0, pj ? 14 : 11) : d0;
    return _fim(_aplica(d, pj ? '##.###.###/####-##' : '###.###.###-##'));
  }
}

class TelefoneMask extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = _so(newValue.text);
    if (d.length > 11) d = d.substring(0, 11);
    return _fim(_aplica(d, d.length <= 10 ? '(##) ####-####' : '(##) #####-####'));
  }
}

class CepMask extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = _so(newValue.text);
    if (d.length > 8) d = d.substring(0, 8);
    return _fim(_aplica(d, '#####-###'));
  }
}

/// Só dígitos, com limite (código/EAN, quantidades).
class DigitosMask extends TextInputFormatter {
  DigitosMask({this.max});
  final int? max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = _so(newValue.text);
    if (max != null && d.length > max!) d = d.substring(0, max);
    return _fim(d);
  }
}
