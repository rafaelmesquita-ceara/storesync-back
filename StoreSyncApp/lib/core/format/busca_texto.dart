// Busca sem acento e sem caixa, com as posições para destacar o trecho.

const _de = 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ';
const _para = 'aaaaaeeeeiiiiooooouuuucnaaaaaeeeeiiiiooooouuuucn';

/// Minúsculas sem acento, com o mesmo tamanho do original (as posições batem).
String semAcento(String s) {
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = _de.indexOf(ch);
    b.write(i >= 0 ? _para[i] : ch.toLowerCase());
  }
  return b.toString();
}

bool contem(String texto, String q) => q.trim().isNotEmpty && semAcento(texto).contains(semAcento(q.trim()));

/// Faixas `[início, fim)` de cada ocorrência de [q] em [texto].
List<(int, int)> faixasDe(String texto, String q) {
  final alvo = semAcento(q.trim());
  if (alvo.isEmpty) return const [];
  final base = semAcento(texto);
  final r = <(int, int)>[];
  var i = base.indexOf(alvo);
  while (i >= 0) {
    r.add((i, i + alvo.length));
    i = base.indexOf(alvo, i + alvo.length);
  }
  return r;
}
