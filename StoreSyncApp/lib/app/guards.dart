import '../core/auth/session.dart';
import '../core/auth/usuario.dart';

/// Módulo que uma rota exige (pelo menos Ver). Nulo = livre para quem está logado.
Modulo? moduloDaRota(String path) {
  String raiz(String p) => '/${p.split('/').where((s) => s.isNotEmpty).firstOrNull ?? ''}';
  return switch (raiz(path)) {
    '/vendas' => Modulo.vendas,
    '/financeiro' => Modulo.financeiro,
    '/caixa' => Modulo.caixa,
    '/produtos' || '/categorias' || '/clientes' || '/funcionarios' || '/formas-pagamento' => Modulo.cadastros,
    '/comissoes' => Modulo.comissoes,
    '/dashboards' => Modulo.dashboards,
    '/usuarios' || '/perfis' => Modulo.usuarios,
    _ => null,
  };
}

/// Redirecionamento do go_router conforme a sessão.
///
/// - Abrindo/offline → `/abrindo`; sem sessão → `/login` (guardando o destino em `de`).
/// - Logado em `/login` ou `/abrindo` → destino guardado ou Início.
/// - Módulo com Nada → Início (o item já some do menu; isto cobre links diretos).
String? redirecionar(Sessao sessao, Uri uri) {
  final path = uri.path;
  final publica = path == '/login' || path == '/abrindo';
  final de = publica ? uri.queryParameters['de'] : (uri.toString() == '/' ? null : uri.toString());
  String com(String rota) => de == null ? rota : Uri(path: rota, queryParameters: {'de': de}).toString();

  switch (sessao) {
    case SessaoAbrindo() || SessaoOffline():
      return path == '/abrindo' ? null : com('/abrindo');
    case SemSessao():
      return path == '/login' ? null : com('/login');
    case SessaoAtiva(:final usuario):
      if (publica) return de ?? '/';
      final m = moduloDaRota(path);
      if (m != null && !usuario.pode(m)) return '/';
      return null;
  }
}
