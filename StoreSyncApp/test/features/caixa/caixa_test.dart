import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:storesync_app/features/caixa/data/caixa.dart';

import '../../fixtures.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('Caixa.fromJson', () {
    test('caixa aberto: soma movimentações, vendas finalizadas e Pix/cartões', () {
      final c = Caixa.fromJson(caixaAtual());
      expect(c.aberto, isTrue);
      expect(c.valorAbertura, 200);
      expect(c.dinheiroLiquido, 1040);
      expect(c.saldoEsperado, 1120);
      // Com o caixa aberto os totais da tabela estão zerados: vale o que veio nas movimentações.
      expect(c.sangrias, 220);
      expect(c.suprimentos, 100);
      // Venda cancelada não conta.
      expect(c.quantidadeVendas, 2);
      expect(c.totalVendas, closeTo(3482.90, 0.001));
      expect(c.pixECartoes, closeTo(2442.90, 0.001));
      expect(c.diferenca, isNull);
      // Mais recente primeiro.
      expect(c.movimentacoes.map((m) => m.descricao), ['Depósito no banco', 'Moedas para troco']);
      expect(c.movimentacoes.first.tipo, TipoMovimentacao.sangria);
      // Formas do maior para o menor.
      expect(c.formas.map((f) => f.nome), ['Pix', 'Dinheiro', 'Débito', 'Crédito']);
    });

    test('caixa fechado: diferença = sobra − falta e observação', () {
      final c = Caixa.fromJson(caixaFechado());
      expect(c.aberto, isFalse);
      expect(c.fechamento, DateTime(2026, 12, 12, 19, 2));
      expect(c.valorFechamento, 1480);
      expect(c.diferenca, -12.5);
      expect(c.observacao, 'Troco dado a mais numa venda da tarde.');
    });

    test('item da lista sem vendas/movimentações usa os totais da API', () {
      final c = Caixa.fromJson(caixaDaLista(id: 'x', abertura: '2026-12-10T08:00:00', fechamento: '2026-12-10T19:10:00', vendas: 3315.70, sobra: 5));
      expect(c.totalVendas, 3315.70);
      expect(c.quantidadeVendas, isNull);
      expect(c.movimentacoes, isEmpty);
      expect(c.diferenca, 5);
    });
  });

  group('textos', () {
    final agora = DateTime(2026, 12, 14, 17, 47);

    test('título pelo dia de abertura', () {
      expect(Caixa.fromJson(caixaAtual()).titulo(agora: agora), 'Caixa de hoje');
      expect(Caixa.fromJson(caixaFechado()).titulo(agora: agora), 'Caixa de 12/12');
      final ontem = Caixa.fromJson(caixaDaLista(id: 'o', abertura: '2026-12-13T08:00:00'));
      expect(ontem.titulo(agora: agora), 'Caixa de ontem');
    });

    test('período: aberto até agora ou abertura – fechamento', () {
      expect(Caixa.fromJson(caixaAtual()).periodo, '08:12 – agora');
      expect(Caixa.fromJson(caixaFechado()).periodo, '08:03 – 19:02');
    });

    test('tempo aberto', () {
      expect(tempoAberto(DateTime(2026, 12, 14, 8, 12), agora: agora), '9 h 35 min');
      expect(tempoAberto(DateTime(2026, 12, 14, 17, 30), agora: agora), '17 min');
      expect(tempoAberto(DateTime(2026, 12, 14, 15, 47), agora: agora), '2 h');
    });

    test('situação da diferença', () {
      expect(SituacaoDiferenca.de(0), SituacaoDiferenca.bateu);
      expect(SituacaoDiferenca.de(0.004), SituacaoDiferenca.bateu);
      expect(SituacaoDiferenca.de(-15), SituacaoDiferenca.falta);
      expect(SituacaoDiferenca.de(5), SituacaoDiferenca.sobra);
      expect(SituacaoDiferenca.falta.rotulo, 'Falta na gaveta');
      expect(SituacaoDiferenca.bateu.rotulo, 'Bateu certinho');
    });
  });

  group('FiltroCaixas', () {
    test('mês vira from/to; status e com diferença', () {
      final f = FiltroCaixas(mes: DateTime(2026, 12));
      expect(f.query(), {'from': '2026-12-01', 'to': '2026-12-31'});
      expect(f.copyWith(status: StatusFiltroCaixa.aberto).query(), {'from': '2026-12-01', 'to': '2026-12-31', 'status': 1});
      expect(f.copyWith(status: StatusFiltroCaixa.comDiferenca).query()['comDiferenca'], true);
      expect(FiltroCaixas(mes: DateTime(2026, 2)).query()['to'], '2026-02-28');
      expect(const FiltroCaixas().query(), isEmpty);
    });
  });
}
