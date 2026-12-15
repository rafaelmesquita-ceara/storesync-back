// Respostas reais da API (capturadas do backend local e encurtadas).

Map<String, Object?> funcionario({String nome = 'Marcos Andrade', double? meta, double taxa = 0}) => {
      'employeeId': '5c109def-66eb-4e07-8799-d1364f95e8ae',
      'name': nome,
      'cpf': '00000000000',
      'role': 'admin',
      'commissionRate': taxa,
      'dailyGoal': meta,
      'createdAt': '2026-12-14T00:16:53.548828',
    };

const _tudo = {'vendas': 2, 'caixa': 2, 'financeiro': 2, 'cadastros': 2, 'comissoes': 2, 'dashboards': 2, 'usuarios': 2};
const permissoesVendedor = {'vendas': 2, 'caixa': 1, 'financeiro': 0, 'cadastros': 1, 'comissoes': 0, 'dashboards': 0, 'usuarios': 0};

Map<String, Object?> me({
  String login = 'marcos',
  String profileId = 'admin',
  String profileName = 'Dono · admin',
  Map<String, int> permissions = _tudo,
  Map<String, Object?>? employee,
  bool semFuncionario = false,
}) =>
    {
      'userId': '9252ed3c-fe2c-46a5-97ab-4b812984e365',
      'login': login,
      'password': null,
      'employeeId': semFuncionario ? null : '5c109def-66eb-4e07-8799-d1364f95e8ae',
      'employee': semFuncionario ? null : (employee ?? funcionario()),
      'profileId': profileId,
      'profileName': profileName,
      'active': true,
      'permissions': permissions,
      'token': null,
      'refreshToken': null,
      'refreshTokenExpiresAt': null,
    };

Map<String, Object?> meVendedor() => me(
      login: 'julia',
      profileId: 'vendedor',
      profileName: 'Vendedor',
      permissions: permissoesVendedor,
      employee: funcionario(nome: 'Júlia Lima', meta: 2000, taxa: 3.5),
    );

Map<String, Object?> loginOk({String token = 'A1', String refresh = 'R1'}) => {
      ...me(),
      'permissions': null,
      'token': token,
      'refreshToken': refresh,
      'refreshTokenExpiresAt': '2027-01-13T19:38:10',
    };

Map<String, Object?> venda({
  String ref = '01027',
  String? cliente = 'Ana Souza',
  double total = 245,
  int status = 2,
  String hora = '14:32:00',
  int itens = 2,
  String? formas = 'Pix + Dinheiro',
}) =>
    {
      'saleId': 'sale-$ref',
      'referencia': ref,
      'employeeId': '5c109def-66eb-4e07-8799-d1364f95e8ae',
      'employee': funcionario(),
      'clientId': cliente == null ? null : 'cli-$ref',
      'client': cliente == null ? null : {'clientId': 'cli-$ref', 'reference': 'CLI00054', 'name': cliente, 'status': 1, 'statusLabel': 'Ativo'},
      'discount': 0.0,
      'addition': 0.0,
      'totalAmount': total,
      'status': status,
      'saleDate': '2026-12-14T$hora',
      'createdAt': '2026-12-14T$hora',
      'troco': 0.0,
      'caixaId': '3b025575-8752-41fb-84a9-9ea3fd733640',
      'items': null,
      'payments': null,
      'itemsCount': itens,
      'paymentMethodsLabel': formas,
      'statusLabel': switch (status) { 1 => 'Aberta', 2 => 'Finalizada', _ => 'Cancelada' },
    };

Map<String, Object?> inicioLoja({double? meta = 5000, double? delta = 12.4}) => {
      'tipo': 'loja',
      'loja': {
        'vendasHoje': 3482.90,
        'vendasOntemMesmoHorario': 3098.0,
        'deltaPercent': delta,
        'meta': meta,
        'vendas': 27,
        'ticketMedio': 128.99,
        'itens': 64,
        'aReceberHoje': 1240.0,
        'aReceberHojeCount': 3,
        'aPagarVencido': 380.0,
        'aPagarVencidoCount': 1,
        'aPagarVencidoDias': 2,
        'ultimasVendas': [
          venda(),
          venda(ref: '01026', cliente: null, total: 89.9, status: 1, hora: '14:05:00', formas: null),
          venda(ref: '01025', cliente: 'João Pereira', total: 412, status: 3, hora: '13:41:00', formas: 'Crédito'),
        ],
      },
      'vendedor': null,
    };

Map<String, Object?> inicioVendedor() => {
      'tipo': 'vendedor',
      'loja': null,
      'vendedor': {
        'employeeId': '5c109def-66eb-4e07-8799-d1364f95e8ae',
        'nome': 'Júlia Lima',
        'vendasHoje': 9,
        'totalHoje': 1284.40,
        'meta': 2000.0,
        'vendasMes': 10060.0,
        'comissaoTaxa': 3.5,
        'comissaoPrevia': 352.10,
        'vendasAbertas': [venda(ref: '01026', cliente: null, total: 89.9, status: 1, formas: null)],
        'acabandoNoEstoque': [
          {'title': 'Calça jeans 42', 'caption': null, 'value': 0, 'valueText': '0 un.', 'tag': 'zerado', 'id': 'p1'},
          {'title': 'Boné aba curva', 'caption': null, 'value': 2, 'valueText': '2 un.', 'tag': 'baixo', 'id': 'p2'},
        ],
      },
    };

Map<String, Object?> caixaAberto() => {
      'caixaId': '3b025575-8752-41fb-84a9-9ea3fd733640',
      'referencia': 'CAIXA-14122026-0812',
      'valorAbertura': 100.0,
      'valorFechamento': null,
      'totalVendas': 0.0,
      'totalSangrias': 0.0,
      'totalSuprimentos': 0.0,
      'status': 1,
      'dataAbertura': '2026-12-14T08:12:10.126373',
      'dataFechamento': null,
      'totalDinheiroLiquido': 1020.0,
      'saldoEsperado': 1120.0,
      'totaisPorFormaPagamento': <Object>[],
      'statusLabel': 'Aberto',
    };

Map<String, Object?> buscaCa() => {
      'query': 'ca',
      'products': [
        {
          'productId': 'p1',
          'reference': '7891000123456',
          'name': 'Camiseta básica P',
          'price': 49.90,
          'costPrice': 20.0,
          'stockQuantity': 12,
          'minStock': null,
        },
        {'productId': 'p2', 'reference': '7891000999', 'name': 'Calça jeans 42', 'price': 159.90, 'costPrice': 60.0, 'stockQuantity': 0},
      ],
      'clients': [
        {'clientId': 'c1', 'reference': 'CLI00042', 'name': 'Camila Duarte', 'phone': '(88) 99812-4410', 'status': 1, 'statusLabel': 'Ativo'},
      ],
      'sales': <Object>[],
    };

// ── Caixa (F3) ─────────────────────────────────────────────────────────

Map<String, Object?> forma(String nome, int tipo, double total, int qtd) => {
      'paymentMethodId': 'pm-$nome',
      'name': nome,
      'type': tipo,
      'total': total,
      'quantidade': qtd,
    };

Map<String, Object?> movimentacao(int tipo, String descricao, double valor, String quando) => {
      'movimentacaoCaixaId': 'mov-$quando',
      'caixaId': 'cx',
      'tipo': tipo,
      'descricao': descricao,
      'valor': valor,
      'createdAt': quando,
      'tipoLabel': tipo == 1 ? 'Sangria' : 'Suprimento',
    };

Map<String, Object?> vendaDoCaixa(String id, double total, {int status = 2}) => {
      'saleId': id,
      'referencia': 'V$id',
      'totalAmount': total,
      'status': status,
      'saleDate': '2026-12-14T10:00:00',
    };

/// GET /api/caixa/{id} do caixa aberto: valor inicial 200, dinheiro 1.040, suprimento 100, sangria 220.
Map<String, Object?> caixaAtual() => {
      ...caixaAberto(),
      'valorAbertura': 200.0,
      'totalDinheiroLiquido': 1040.0,
      'saldoEsperado': 1120.0,
      'vendas': [
        vendaDoCaixa('1', 2000.0),
        vendaDoCaixa('2', 1482.90),
        vendaDoCaixa('3', 99.0, status: 3),
      ],
      'movimentacoes': [
        movimentacao(2, 'Moedas para troco', 100.0, '2026-12-14T10:02:00'),
        movimentacao(1, 'Depósito no banco', 220.0, '2026-12-14T14:10:00'),
      ],
      'totaisPorFormaPagamento': [
        forma('Dinheiro', 1, 1040.0, 9),
        forma('Pix', 4, 1612.90, 10),
        forma('Débito', 2, 480.0, 5),
        forma('Crédito', 3, 350.0, 3),
      ],
    };

/// GET /api/caixa/{id} de um caixa fechado com falta de R$ 12,50.
Map<String, Object?> caixaFechado() => {
      'caixaId': 'b1170cc8-4272-4ef2-92a6-94367e236cb0',
      'referencia': 'CAIXA-12122026-0803',
      'valorAbertura': 200.0,
      'valorFechamento': 1480.0,
      'totalVendas': 4120.30,
      'totalSangrias': 120.0,
      'totalSuprimentos': 100.0,
      'valorFaltante': 12.5,
      'valorSobra': null,
      'status': 2,
      'dataAbertura': '2026-12-12T08:03:00',
      'dataFechamento': '2026-12-12T19:02:00',
      'vendas': [vendaDoCaixa('9', 4120.30)],
      'movimentacoes': [
        movimentacao(2, 'Moedas para troco', 100.0, '2026-12-12T09:30:00'),
        movimentacao(1, 'Pagamento do frete', 120.0, '2026-12-12T16:40:00'),
      ],
      'totalDinheiroLiquido': 1312.5,
      'saldoEsperado': 1492.5,
      'totaisPorFormaPagamento': [
        forma('Pix', 4, 1890.30, 12),
        forma('Dinheiro', 1, 1312.50, 10),
      ],
      'observacaoFechamento': 'Troco dado a mais numa venda da tarde.',
      'statusLabel': 'Fechado',
    };

/// Item da lista GET /api/caixa (sem movimentações; totalVendas ao vivo no aberto).
Map<String, Object?> caixaDaLista({
  required String id,
  required String abertura,
  String? fechamento,
  double vendas = 0,
  double? falta,
  double? sobra,
  double? contado,
}) =>
    {
      'caixaId': id,
      'referencia': 'CAIXA-$id',
      'valorAbertura': 200.0,
      'valorFechamento': contado ?? (fechamento == null ? null : 200.0),
      'totalVendas': vendas,
      'totalSangrias': 0.0,
      'totalSuprimentos': 0.0,
      'valorFaltante': falta,
      'valorSobra': sobra,
      'status': fechamento == null ? 1 : 2,
      'dataAbertura': abertura,
      'dataFechamento': fechamento,
      'vendas': null,
      'movimentacoes': null,
      'totalDinheiroLiquido': null,
      'saldoEsperado': null,
      'totaisPorFormaPagamento': null,
      'observacaoFechamento': null,
      'statusLabel': fechamento == null ? 'Aberto' : 'Fechado',
    };

Map<String, Object?> pagina(List<Object?> items, {int? total}) =>
    {'items': items, 'totalCount': total ?? items.length, 'limit': 30, 'offset': 0};
