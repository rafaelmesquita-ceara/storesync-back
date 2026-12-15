import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/abrindo_page.dart';
import '../features/auth/login_page.dart';
import '../features/busca/busca_page.dart';
import '../features/caixa/ui/abrir_caixa_page.dart';
import '../features/caixa/ui/caixa_atual_page.dart';
import '../features/caixa/ui/caixa_detalhe_page.dart';
import '../features/caixa/ui/caixas_page.dart';
import '../features/caixa/ui/fechar_caixa_page.dart';
import '../features/config/config_page.dart';
import '../features/config/senha_page.dart';
import '../features/inicio/ui/inicio_page.dart';
import '../features/menu/menu_page.dart';
import '../features/vendas/data/venda.dart';
import '../features/vendas/ui/adicionar_produto_page.dart';
import '../features/vendas/ui/pagamento_page.dart';
import '../features/vendas/ui/pdv_page.dart';
import '../features/vendas/ui/venda_concluida_page.dart';
import '../features/vendas/ui/venda_detalhe_page.dart';
import '../features/vendas/ui/vendas_page.dart';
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
      GoRoute(path: '/login', parentNavigatorKey: raiz, builder: (_, _) => const LoginPage()),
      GoRoute(path: '/abrindo', parentNavigatorKey: raiz, builder: (_, _) => const AbrindoPage()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => SsShell(navigationShell: shell, vendedor: vendedor()),
        // Mesma ordem de SsAba.
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, _) => const InicioPage())]),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vendas',
                builder: (_, _) => const VendasPage(),
                routes: [
                  GoRoute(
                    path: 'nova',
                    parentNavigatorKey: raiz,
                    builder: (_, _) => const PdvPage(),
                    routes: [
                      GoRoute(
                        path: 'adicionar',
                        parentNavigatorKey: raiz,
                        builder: (_, s) => AdicionarProdutoPage(camera: s.uri.queryParameters['camera'] == '1'),
                      ),
                      GoRoute(path: 'pagamento', parentNavigatorKey: raiz, builder: (_, _) => const PagamentoPage()),
                    ],
                  ),
                  GoRoute(
                    path: 'concluida/:id',
                    parentNavigatorKey: raiz,
                    builder: (_, s) => VendaConcluidaPage(
                      id: s.pathParameters['id']!,
                      venda: s.extra is VendaDetalhe ? s.extra! as VendaDetalhe : null,
                    ),
                  ),
                  GoRoute(path: ':id', parentNavigatorKey: raiz, builder: (_, s) => VendaDetalhePage(id: s.pathParameters['id']!)),
                ],
              ),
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
          StatefulShellBranch(routes: [GoRoute(path: '/menu', builder: (_, _) => const MenuPage())]),
        ],
      ),
      GoRoute(path: '/busca', parentNavigatorKey: raiz, builder: (_, _) => const BuscaPage()),
      GoRoute(
        path: '/caixa',
        parentNavigatorKey: raiz,
        builder: (_, _) => const CaixasPage(),
        routes: [
          GoRoute(
            path: 'atual',
            parentNavigatorKey: raiz,
            builder: (_, _) => const CaixaAtualPage(),
            routes: [GoRoute(path: 'fechar', parentNavigatorKey: raiz, builder: (_, _) => const FecharCaixaPage())],
          ),
          GoRoute(path: 'abrir', parentNavigatorKey: raiz, builder: (_, _) => const AbrirCaixaPage()),
          GoRoute(path: ':id', parentNavigatorKey: raiz, builder: (_, s) => CaixaDetalhePage(id: s.pathParameters['id']!)),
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
      GoRoute(
        path: '/config',
        parentNavigatorKey: raiz,
        builder: (_, _) => const ConfigPage(),
        routes: [GoRoute(path: 'senha', parentNavigatorKey: raiz, builder: (_, _) => const SenhaPage())],
      ),
      if (kDebugMode) GoRoute(path: '/dev/componentes', parentNavigatorKey: raiz, builder: (_, _) => const CatalogoComponentes()),
    ],
  );
}
