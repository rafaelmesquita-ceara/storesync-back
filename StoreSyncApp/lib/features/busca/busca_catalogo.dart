import '../../core/auth/usuario.dart';
import '../../ui/icons.dart';

/// Uma tela ou ação que a busca global encontra pelo nome.
class ItemNavegavel {
  const ItemNavegavel(this.rotulo, this.icone, this.rota, {this.grupo = '', this.modulo, this.nivel = Nivel.ver});

  final String rotulo;
  final SsIconData icone;
  final String rota;

  /// Onde fica ("Cadastros", "Menu").
  final String grupo;
  final Modulo? modulo;
  final Nivel nivel;

  bool permitido(Usuario u) => modulo == null || u.pode(modulo!, nivel);
}

const telasDaBusca = [
  ItemNavegavel('Início', SsIcons.inicio, '/', grupo: 'Barra'),
  ItemNavegavel('Vendas', SsIcons.vendas, '/vendas', grupo: 'Barra', modulo: Modulo.vendas),
  ItemNavegavel('Financeiro', SsIcons.financeiro, '/financeiro', grupo: 'Barra', modulo: Modulo.financeiro),
  ItemNavegavel('Caixa', SsIcons.caixaMenu, '/caixa', grupo: 'Menu', modulo: Modulo.caixa),
  ItemNavegavel('Produtos', SsIcons.produto, '/produtos', grupo: 'Cadastros', modulo: Modulo.cadastros),
  ItemNavegavel('Categorias', SsIcons.categoria, '/categorias', grupo: 'Cadastros', modulo: Modulo.cadastros),
  ItemNavegavel('Clientes', SsIcons.clientes, '/clientes', grupo: 'Cadastros', modulo: Modulo.cadastros),
  ItemNavegavel('Funcionários', SsIcons.funcionarios, '/funcionarios', grupo: 'Cadastros', modulo: Modulo.cadastros),
  ItemNavegavel('Formas de pagamento', SsIcons.formasPagamento, '/formas-pagamento', grupo: 'Cadastros', modulo: Modulo.cadastros),
  ItemNavegavel('Comissões', SsIcons.comissoes, '/comissoes', grupo: 'Menu', modulo: Modulo.comissoes),
  ItemNavegavel('Dashboards', SsIcons.dashboards, '/dashboards', grupo: 'Menu', modulo: Modulo.dashboards),
  ItemNavegavel('Usuários e perfis', SsIcons.usuariosPerfis, '/usuarios', grupo: 'Menu', modulo: Modulo.usuarios),
  ItemNavegavel('Configurações', SsIcons.configuracoes, '/config', grupo: 'Menu'),
  ItemNavegavel('Alterar minha senha', SsIcons.cadeado, '/config/senha', grupo: 'Configurações'),
];

/// Ações; "Abrir/Fechar caixa" depende do caixa estar aberto.
List<ItemNavegavel> acoesDaBusca({required bool caixaAberto}) => [
      const ItemNavegavel('Nova venda', SsIcons.vender, '/vendas/nova', modulo: Modulo.vendas, nivel: Nivel.tudo),
      if (caixaAberto) ...[
        const ItemNavegavel('Fechar caixa', SsIcons.caixa, '/caixa/atual/fechar', modulo: Modulo.caixa, nivel: Nivel.tudo),
        const ItemNavegavel('Sangria ou suprimento', SsIcons.caixa, '/caixa/atual', modulo: Modulo.caixa, nivel: Nivel.tudo),
      ] else
        const ItemNavegavel('Abrir caixa', SsIcons.caixa, '/caixa/abrir', modulo: Modulo.caixa, nivel: Nivel.tudo),
      const ItemNavegavel('Novo produto', SsIcons.produto, '/produtos/novo', modulo: Modulo.cadastros, nivel: Nivel.tudo),
      const ItemNavegavel('Novo cliente', SsIcons.clienteNovo, '/clientes/novo', modulo: Modulo.cadastros, nivel: Nivel.tudo),
      const ItemNavegavel('Novo título', SsIcons.financeiro, '/financeiro/titulos/novo', modulo: Modulo.financeiro, nivel: Nivel.tudo),
      const ItemNavegavel('Exportar relatório financeiro', SsIcons.baixar, '/financeiro/exportar', modulo: Modulo.financeiro),
      const ItemNavegavel('Nova comissão', SsIcons.comissoes, '/comissoes/nova', modulo: Modulo.comissoes, nivel: Nivel.tudo),
    ];

/// Raízes das abas: abrem com `go` (trocam a aba); o resto empilha.
const raizesDeAba = {'/', '/vendas', '/financeiro', '/produtos', '/menu'};
