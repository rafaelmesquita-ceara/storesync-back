import 'package:intl/intl.dart';

/// Formatação pt-BR (HANDOFF §7).
abstract final class Fmt {
  static final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);
  static final _valor = NumberFormat.decimalPatternDigits(locale: 'pt_BR', decimalDigits: 2);
  static final _pct = NumberFormat('#,##0.##', 'pt_BR');
  static final _int = NumberFormat('#,##0', 'pt_BR');

  /// `R$ 1.234,56`; negativo `−R$ 10,00` (sinal de menos tipográfico).
  static String moeda(num v) {
    final s = _moeda.format(v.abs()).replaceAll(' ', ' ');
    return v < 0 ? '−$s' : s;
  }

  /// `1.234,56` (sem símbolo).
  static String valor(num v) => (v < 0 ? '−' : '') + _valor.format(v.abs());

  /// Lê o que o usuário digitou: `1.234,56`, `12,5`, `R$ 99,90`.
  static double? parseValor(String? texto) {
    if (texto == null) return null;
    final limpo = texto.replaceAll(RegExp(r'[^0-9,\-]'), '').replaceAll(',', '.');
    if (limpo.isEmpty) return null;
    return double.tryParse(limpo);
  }

  static String percentual(num v) => '${_pct.format(v)}%';
  static String quantidade(num v) => '${_int.format(v)} un.';
  static String inteiro(num v) => _int.format(v);

  // ── Datas ───────────────────────────────────────────────────────────

  static String data(DateTime d) => DateFormat('dd/MM/yyyy', 'pt_BR').format(d);
  static String dataCurta(DateTime d) => DateFormat('dd/MM', 'pt_BR').format(d);
  static String hora(DateTime d) => DateFormat('HH:mm', 'pt_BR').format(d);
  static String dataHora(DateTime d) => DateFormat("dd/MM/yyyy 'às' HH:mm", 'pt_BR').format(d);

  static int _dias(DateTime d, DateTime agora) =>
      DateTime(d.year, d.month, d.day).difference(DateTime(agora.year, agora.month, agora.day)).inDays;

  /// "Hoje", "Ontem", "Amanhã" ou `dd/MM`.
  static String dataRelativa(DateTime d, {DateTime? agora}) => switch (_dias(d, agora ?? DateTime.now())) {
        0 => 'Hoje',
        -1 => 'Ontem',
        1 => 'Amanhã',
        _ => dataCurta(d),
      };

  /// "Venceu 11/12", "Vence hoje", "Vence 20/12".
  static String vencimento(DateTime d, {DateTime? agora}) {
    final dias = _dias(d, agora ?? DateTime.now());
    if (dias < 0) return 'Venceu ${dataCurta(d)}';
    if (dias == 0) return 'Vence hoje';
    return 'Vence ${dataCurta(d)}';
  }

  // ── Documentos ──────────────────────────────────────────────────────

  static String digitos(String? s) => (s ?? '').replaceAll(RegExp(r'\D'), '');

  static String _mascara(String d, String m) {
    final b = StringBuffer();
    var i = 0;
    for (final c in m.split('')) {
      if (i >= d.length) break;
      if (c == '#') {
        b.write(d[i++]);
      } else {
        b.write(c);
      }
    }
    return b.toString();
  }

  /// CPF (11) ou CNPJ (14) com máscara; outro tamanho volta como veio.
  static String documento(String? s) {
    final d = digitos(s);
    if (d.length == 11) return _mascara(d, '###.###.###-##');
    if (d.length == 14) return _mascara(d, '##.###.###/####-##');
    return s ?? '';
  }

  static String telefone(String? s) {
    final d = digitos(s);
    if (d.length == 11) return _mascara(d, '(##) #####-####');
    if (d.length == 10) return _mascara(d, '(##) ####-####');
    return s ?? '';
  }

  static String cep(String? s) {
    final d = digitos(s);
    return d.length == 8 ? _mascara(d, '#####-###') : (s ?? '');
  }
}
