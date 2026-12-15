import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'catalogo.dart';
import 'em_breve.dart';
import 'shell.dart';

/// Rotas do app (HANDOFF §5).
///
/// As abas (Início, Vendas, Financeiro, Estoque, Menu) ficam no [StatefulShellRoute] e guardam
/// a pilha de cada uma. Detalhes, formulários e o PDV abrem no navegador raiz, por cima da barra.
GoRouter criarRouter({
  String initialLocation = '/',
  required bool Function() vendedor,
  GoRouterRedirect? redirect,
  Listenable? refreshListenable,
}) {
  final raiz = GlobalKey<NavigatorState>(debugLabel: 'raiz');

  GoRoute tela(String path, String titulo, {String? fase, List<RouteBase> routes = const []}) => GoRoute(
    path: path,
    parentNavigatorKey: raiz,
    builder: (_, _) => EmBreve(titulo: titulo, fase: fase),
    routes: routes,
  );

  StatefulShellBranch aba(String path, String titulo, {String? fase, List<RouteBase> routes = const []}) => StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (_, _) => EmBreve(titulo: titulo, raiz: true, fase: fase),
        routes: routes,
      ),
    ],
  );

  return GoRouter(
    navigatorKey: raiz,
    initialLocation: initialLocation,
    redirect: redirect,
    refreshListenable: refreshListenable,
    errorBuilder: (_, _) => const NaoEncontrada(),
    routes: [
      tela('/login', 'Entrar', fase: 'F2'),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => SsShell(navigationShell: shell, vendedor: vendedor()),
        // Mesma ordem de SsAba.
        branches: [
          aba('/', 'Início', fase: 'F2'),
          aba(
            '/vendas',
            'Vendas',
            fase: 'F4',
            routes: [
              tela(
                'nova',
                'Nova venda',
                fase: 'F4',
                routes: [tela('pagamento', 'Pagamento', fase: 'F4')],
              ),
              tela(':id', 'Venda', fase: 'F4'),
            ],
          ),
          aba(
            '/financeiro',
            'Financeiro',
            fase: 'F6',
            routes: [
              tela('titulos/novo', 'Novo título', fase: 'F6'),
              tela('titulos/:id', 'Título', fase: 'F6'),
              tela('exportar', 'Exportar', fase: 'F6'),
            ],
          ),
          aba(
            '/produtos',
            'Produtos',
            fase: 'F5',
            routes: [
              tela('novo', 'Novo produto', fase: 'F5'),
              tela(
                ':id',
                'Produto',
                fase: 'F5',
                routes: [tela('editar', 'Editar produto', fase: 'F5')],
              ),
            ],
          ),
          aba('/menu', 'Menu', fase: 'F2'),
        ],
      ),
      tela('/busca', 'Buscar', fase: 'F2'),
      tela(
        '/caixa',
        'Caixa',
        fase: 'F3',
        routes: [
          tela(
            'atual',
            'Caixa atual',
            fase: 'F3',
            routes: [tela('fechar', 'Fechar caixa', fase: 'F3')],
          ),
          tela('abrir', 'Abrir caixa', fase: 'F3'),
          tela(':id', 'Caixa', fase: 'F3'),
        ],
      ),
      tela('/categorias', 'Categorias', fase: 'F5'),
      tela(
        '/clientes',
        'Clientes',
        fase: 'F5',
        routes: [
          tela('novo', 'Novo cliente', fase: 'F5'),
          tela(
            ':id',
            'Cliente',
            fase: 'F5',
            routes: [tela('editar', 'Editar cliente', fase: 'F5')],
          ),
        ],
      ),
      tela(
        '/funcionarios',
        'Funcionários',
        fase: 'F5',
        routes: [tela(':id', 'Funcionário', fase: 'F5')],
      ),
      tela('/formas-pagamento', 'Formas de pagamento', fase: 'F5'),
      tela(
        '/comissoes',
        'Comissões',
        fase: 'F7',
        routes: [
          tela('nova', 'Nova comissão', fase: 'F7'),
          tela(':id', 'Comissão', fase: 'F7'),
        ],
      ),
      tela(
        '/usuarios',
        'Usuários',
        fase: 'F8',
        routes: [tela(':id', 'Usuário', fase: 'F8')],
      ),
      tela('/perfis', 'Perfis', fase: 'F8'),
      tela('/dashboards', 'Dashboards', fase: 'F9'),
      tela(
        '/config',
        'Configurações',
        fase: 'F2',
        routes: [tela('senha', 'Alterar senha', fase: 'F2')],
      ),
      if (kDebugMode) GoRoute(path: '/dev/componentes', parentNavigatorKey: raiz, builder: (_, _) => const CatalogoComponentes()),
    ],
  );
}
