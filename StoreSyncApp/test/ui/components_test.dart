import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/api_error.dart';
import 'package:storesync_app/theme/ss_theme.dart';
import 'package:storesync_app/ui/ui.dart';

import '../helpers.dart';

void main() {
  group('SsButton', () {
    testWidgets('primário chama onPressed', (t) async {
      var n = 0;
      await pumpUi(t, SsButton.primary(label: 'Pagamento', onPressed: () => n++));
      await t.tap(find.text('Pagamento'));
      expect(n, 1);
    });

    testWidgets('desabilitado sem onPressed', (t) async {
      await pumpUi(t, const SsButton.primary(label: 'Salvar', onPressed: null));
      await t.tap(find.text('Salvar'));
      expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    });

    testWidgets('carregando mostra spinner e não aceita toque', (t) async {
      var n = 0;
      await pumpUi(t, SsButton.primary(label: 'Carregando', loading: true, onPressed: () => n++));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await t.tap(find.text('Carregando'));
      expect(n, 0);
    });

    testWidgets('destrutivo usa texto danger', (t) async {
      await pumpUi(t, SsButton.destructive(label: 'Cancelar venda', onPressed: () {}));
      final texto = t.widget<Text>(find.text('Cancelar venda'));
      final cor = DefaultTextStyle.of(t.element(find.text('Cancelar venda'))).style.color;
      expect(texto.style?.color ?? cor, SsColors.dark.danger);
    });

    testWidgets('mostra atalho de teclado quando informado', (t) async {
      await pumpUi(t, SsButton.primary(label: 'Vender', shortcut: 'F2', onPressed: () {}));
      expect(find.text('F2'), findsOneWidget);
    });
  });

  group('Campos', () {
    testWidgets('SsTextField mostra rótulo acima e erro embaixo', (t) async {
      await pumpUi(t, const SsTextField(label: 'CPF/CNPJ', errorText: 'Já existe um cliente com este CPF.'));
      expect(find.text('CPF/CNPJ'), findsOneWidget);
      expect(find.text('Já existe um cliente com este CPF.'), findsOneWidget);
      final rotulo = t.widget<Text>(find.text('CPF/CNPJ'));
      expect(rotulo.style?.color, SsColors.dark.danger);
    });

    testWidgets('SsMoneyField formata e devolve o valor', (t) async {
      double? valor;
      await pumpUi(t, SsMoneyField(label: 'Preço de venda', onChanged: (v) => valor = v));
      expect(find.text('R\$'), findsOneWidget);
      await t.enterText(find.byType(TextField), '124990');
      await t.pump();
      expect(find.text('1.249,90'), findsOneWidget);
      expect(valor, 1249.90);
    });

    testWidgets('SsDocumentField alterna PF/PJ e aplica a máscara', (t) async {
      await pumpUi(t, const SsDocumentField(label: 'CPF/CNPJ'));
      await t.enterText(find.byType(TextField), '12345678901');
      await t.pump();
      expect(find.text('123.456.789-01'), findsOneWidget);
      await t.tap(find.text('Pessoa jurídica · CNPJ'));
      await t.pump();
      await t.enterText(find.byType(TextField), '12345678000199');
      await t.pump();
      expect(find.text('12.345.678/0001-99'), findsOneWidget);
    });

    testWidgets('SsSelectField abre sheet e escolhe', (t) async {
      String? escolhido;
      await pumpUi(
        t,
        StatefulBuilder(
          builder: (c, set) => SsSelectField<String>(
            label: 'Categoria',
            value: escolhido,
            hint: 'Escolha',
            options: const [SsOption('a', 'Vestuário'), SsOption('b', 'Acessórios')],
            onChanged: (v) => set(() => escolhido = v),
          ),
        ),
      );
      await t.tap(find.text('Escolha'));
      await t.pumpAndSettle();
      await t.tap(find.text('Acessórios'));
      await t.pumpAndSettle();
      expect(escolhido, 'b');
      expect(find.text('Acessórios'), findsOneWidget);
    });

    testWidgets('SsDateField mostra a data formatada', (t) async {
      await pumpUi(t, SsDateField(label: 'Vencimento', value: DateTime(2026, 12, 20), onChanged: (_) {}));
      expect(find.text('20/12/2026'), findsOneWidget);
    });

    testWidgets('SsSearchField avisa a busca depois de parar de digitar', (t) async {
      final buscas = <String>[];
      await pumpUi(t, SsSearchField(hint: 'Buscar produtos', onChanged: buscas.add));
      await t.enterText(find.byType(TextField), 'cam');
      await t.pump(const Duration(milliseconds: 100));
      await t.enterText(find.byType(TextField), 'camisa');
      expect(buscas, isEmpty);
      await t.pump(const Duration(milliseconds: 400));
      expect(buscas, ['camisa']);
    });

    testWidgets('SsSearchField sem onScan não mostra câmera', (t) async {
      await pumpUi(t, SsSearchField(hint: 'Buscar', onChanged: (_) {}));
      expect(find.bySemanticsLabel('Ler código de barras'), findsNothing);
    });
  });

  group('Chips, segmentado e badge', () {
    testWidgets('SsFilterChip alterna', (t) async {
      var sel = false;
      await pumpUi(t, StatefulBuilder(
        builder: (c, set) => SsFilterChip(label: 'Abertas · 3', selected: sel, onTap: () => set(() => sel = !sel)),
      ));
      await t.tap(find.text('Abertas · 3'));
      await t.pump();
      expect(sel, isTrue);
    });

    testWidgets('SsSegmented troca o valor', (t) async {
      var v = 'pagar';
      await pumpUi(t, StatefulBuilder(
        builder: (c, set) => SsSegmented<String>(
          options: const [SsOption('pagar', 'A pagar'), SsOption('receber', 'A receber')],
          value: v,
          onChanged: (x) => set(() => v = x),
        ),
      ));
      await t.tap(find.text('A receber'));
      await t.pump();
      expect(v, 'receber');
    });

    testWidgets('SsBadge por tom', (t) async {
      await pumpUi(t, const Wrap(children: [
        SsBadge('Finalizada', tone: SsTone.success),
        SsBadge('Bloqueado', tone: SsTone.dangerOutline),
      ]));
      expect(t.widget<Text>(find.text('Finalizada')).style?.color, SsColors.dark.success);
      expect(t.widget<Text>(find.text('Bloqueado')).style?.color, SsColors.dark.danger);
    });

    testWidgets('SsBadge tem a largura do texto, mesmo num pai que estica', (t) async {
      await pumpUi(t, const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SsBadge('Paga')]));
      expect(t.getSize(find.byType(SsBadge)).width, lessThan(100));
    });
  });

  group('Lista e indicadores', () {
    testWidgets('SsListItem com iniciais, valor e badge', (t) async {
      var n = 0;
      await pumpUi(t, SsListItem(
        leading: const SsAvatar.initials('Ana Souza'),
        title: 'Ana Souza',
        subtitle: '#1027 · 14:32 · Pix + Dinheiro',
        value: 'R\$ 245,00',
        status: const SsBadgeText('Finalizada', tone: SsTone.success),
        onTap: () => n++,
      ));
      expect(find.text('AS'), findsOneWidget);
      expect(find.text('R\$ 245,00'), findsOneWidget);
      await t.tap(find.text('Ana Souza'));
      expect(n, 1);
    });

    test('iniciais', () {
      expect(SsAvatar.iniciais('Ana Souza'), 'AS');
      expect(SsAvatar.iniciais('marcos de andrade lima'), 'ML');
      expect(SsAvatar.iniciais('root'), 'RO');
      expect(SsAvatar.iniciais(''), '?');
      // Palavras sem letra (códigos) não entram.
      expect(SsAvatar.iniciais('Ana Souza 912435'), 'AS');
      expect(SsAvatar.iniciais('José Ação 064025'), 'JA');
      expect(SsAvatar.iniciais('123'), '12');
    });

    testWidgets('SsKpiCard com variação', (t) async {
      await pumpUi(t, const SsKpiCard(
        label: 'Faturamento do mês',
        value: 'R\$ 48.920,40',
        delta: SsDelta(8.2),
        caption: 'vs. novembro: R\$ 45.212,00',
      ));
      expect(find.text('↑ 8,2%'), findsOneWidget);
      expect(find.text('vs. novembro: R\$ 45.212,00'), findsOneWidget);
    });

    testWidgets('SsDelta: queda boa fica verde quando goodWhen=down', (t) async {
      await pumpUi(t, const Column(children: [SsDelta(-5), SsDelta(-5, goodWhenDown: true), SsDelta(null)]));
      final textos = t.widgetList<Text>(find.text('↓ 5%')).toList();
      expect(textos[0].style?.color, SsColors.dark.danger);
      expect(textos[1].style?.color, SsColors.dark.success);
      expect(find.text('—'), findsOneWidget);
    });

    testWidgets('SsBarChart destaca a maior barra', (t) async {
      await pumpUi(t, const SizedBox(
        height: 160,
        child: SsBarChart(bars: [SsBar('Seg', 10), SsBar('Ter', 30), SsBar('Qua', 20)], showValues: true),
      ));
      expect(find.text('Ter'), findsOneWidget);
      final barras = t.widgetList<SsBarChartBar>(find.byType(SsBarChartBar)).toList();
      expect(barras.where((b) => b.destaque).single.bar.label, 'Ter');
    });

    testWidgets('SsBarChart dentro de lista rolável tem altura própria', (t) async {
      await pumpUi(t, ListView(children: const [SsBarChart(bars: [SsBar('Seg', 10), SsBar('Ter', 30)], height: 120)]));
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byType(SsBarChart)).height, 120);
    });
  });

  group('Diálogos, sheet e toast', () {
    testWidgets('confirmação devolve true no botão de ação', (t) async {
      await pumpUi(t, const SizedBox());
      final r = showSsConfirm(ctx(t),
          title: 'Cancelar a venda #1027?',
          message: 'Os 3 itens voltam para o estoque.',
          confirmLabel: 'Cancelar venda',
          cancelLabel: 'Manter venda');
      await t.pumpAndSettle();
      expect(find.text('Os 3 itens voltam para o estoque.'), findsOneWidget);
      await t.tap(find.text('Cancelar venda'));
      await t.pumpAndSettle();
      expect(await r, isTrue);
    });

    testWidgets('confirmação devolve false em Manter', (t) async {
      await pumpUi(t, const SizedBox());
      final r = showSsConfirm(ctx(t), title: 'Excluir?', confirmLabel: 'Excluir', cancelLabel: 'Manter');
      await t.pumpAndSettle();
      await t.tap(find.text('Manter'));
      await t.pumpAndSettle();
      expect(await r, isFalse);
    });

    testWidgets('bloqueio explica e oferece a saída', (t) async {
      await pumpUi(t, const SizedBox());
      var saiu = false;
      unawaited(showSsBlocked(ctx(t),
          title: 'Não dá para excluir',
          message: 'A categoria tem 12 produtos.',
          actionLabel: 'Ver produtos',
          onAction: () => saiu = true));
      await t.pumpAndSettle();
      expect(find.text('A categoria tem 12 produtos.'), findsOneWidget);
      await t.tap(find.text('Ver produtos'));
      await t.pumpAndSettle();
      expect(saiu, isTrue);
    });

    testWidgets('sheet com título e conteúdo', (t) async {
      await pumpUi(t, const SizedBox());
      unawaited(showSsSheet<void>(ctx(t), title: 'Desconto no item', subtitle: '2 × R\$ 49,90', builder: (_) => const Text('corpo')));
      await t.pumpAndSettle();
      expect(find.text('Desconto no item'), findsOneWidget);
      expect(find.text('corpo'), findsOneWidget);
    });

    testWidgets('toast com ação', (t) async {
      await pumpUi(t, const SizedBox());
      var viu = false;
      showSsToast(ctx(t), 'Cliente salvo', actionLabel: 'Ver', onAction: () => viu = true);
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Cliente salvo'), findsOneWidget);
      await t.tap(find.text('Ver'));
      expect(viu, isTrue);
    });
  });

  group('Estados', () {
    testWidgets('vazio com ação', (t) async {
      var n = 0;
      await pumpUi(t, SsEmptyState(
        icon: SsIcons.clienteNovo,
        title: 'Nenhum cliente',
        message: 'Cadastre para vincular às vendas.',
        actionLabel: 'Novo cliente',
        onAction: () => n++,
      ));
      await t.tap(find.text('Novo cliente'));
      expect(n, 1);
    });

    testWidgets('erro de rede com tentar novamente', (t) async {
      var n = 0;
      await pumpUi(t, SsErrorState(
        error: ApiError(status: 0, code: ApiError.network, message: 'Sem conexão'),
        onRetry: () => n++,
      ));
      expect(find.text('Não carregou'), findsOneWidget);
      await t.tap(find.text('Tentar novamente'));
      expect(n, 1);
    });

    testWidgets('skeleton desenha linhas', (t) async {
      await pumpUi(t, const SsSkeletonList(count: 3));
      expect(find.byType(SsSkeletonRow), findsNWidgets(3));
    });
  });

  group('Outros', () {
    testWidgets('SsStepper marca etapas concluídas', (t) async {
      await pumpUi(t, const SsStepper(labels: ['Período', 'Prévia', 'Pronto'], current: 1));
      expect(find.text('2 · Prévia'), findsOneWidget);
    });

    testWidgets('SsCashStatus aberto e fechado', (t) async {
      await pumpUi(t, const Column(children: [SsCashStatus(aberto: true), SsCashStatus(aberto: false)]));
      expect(find.text('Caixa aberto'), findsOneWidget);
      expect(find.text('Caixa fechado'), findsOneWidget);
    });

    testWidgets('SsTopBar com voltar e subtítulo', (t) async {
      var voltou = false;
      await pumpUi(t, SsTopBar(title: 'Venda #1027', subtitle: 'Finalizada · 14:32', onBack: () => voltou = true));
      expect(find.text('Finalizada · 14:32'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Voltar'));
      expect(voltou, isTrue);
    });

    test('SVG do ícone usa a cor e o traço', () {
      final s = SsIcon.svg(SsIcons.buscar, const Color(0xFFEBC75A), 1.6);
      expect(s, contains('stroke="#ebc75a"'));
      expect(s, contains('stroke-width="1.6"'));
      final f = SsIcon.svg(SsIcons.maisVertical, const Color(0xFF000000), 1.5);
      expect(f, contains('fill="#000000"'));
    });
  });
}
