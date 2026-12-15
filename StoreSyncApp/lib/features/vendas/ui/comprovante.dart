import '../../../core/format/formatters.dart';
import '../data/venda.dart';
import '../data/venda_resumo.dart';

/// Comprovante em texto para compartilhar (WhatsApp, e-mail). Não é documento fiscal.
String textoComprovante(VendaDetalhe v) {
  const linha = '------------------------------';
  final b = StringBuffer()
    ..writeln('StoreSync · Venda #${v.referencia}')
    ..writeln([Fmt.data(v.data), Fmt.hora(v.data), ?v.funcionario].join(' · '));
  if (v.clienteId != null) b.writeln('Cliente: ${v.nomeCliente}');
  if (v.status == StatusVenda.cancelada) b.writeln('VENDA CANCELADA');
  b.writeln(linha);
  for (final i in v.itens) {
    b.writeln('${i.quantidade} × ${i.nome}');
    final extras = [
      if (i.desconto > 0.005) 'desc. −${Fmt.moeda(i.desconto)}',
      if (i.acrescimo > 0.005) 'acrés. +${Fmt.moeda(i.acrescimo)}',
    ];
    b.writeln('   ${Fmt.moeda(i.preco)} un.${extras.isEmpty ? '' : ' · ${extras.join(' · ')}'} = ${Fmt.moeda(i.total)}');
  }
  b
    ..writeln(linha)
    ..writeln('Subtotal: ${Fmt.moeda(v.subtotal)}');
  if (v.descontos > 0.005) b.writeln('Descontos: −${Fmt.moeda(v.descontos)}');
  if (v.acrescimos > 0.005) b.writeln('Acréscimos: +${Fmt.moeda(v.acrescimos)}');
  b.writeln('Total: ${Fmt.moeda(v.total)}');
  if (v.pagamentos.isNotEmpty) {
    b.writeln(linha);
    for (final p in v.pagamentos) {
      b.writeln('${p.nome}: ${Fmt.moeda(p.valor)}');
    }
    if (v.troco > 0.005) b.writeln('Troco: ${Fmt.moeda(v.troco)}');
  }
  b
    ..writeln(linha)
    ..write('Obrigado pela preferência!');
  return b.toString();
}
