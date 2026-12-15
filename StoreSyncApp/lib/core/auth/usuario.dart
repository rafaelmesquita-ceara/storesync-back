import 'package:flutter/foundation.dart';

import '../json.dart';

/// Módulos com permissão por perfil (mesmos nomes do backend, `AccessModules`).
enum Modulo {
  vendas('Vendas e PDV'),
  caixa('Caixa'),
  financeiro('Financeiro'),
  cadastros('Cadastros'),
  comissoes('Comissões'),
  dashboards('Dashboards'),
  usuarios('Usuários e perfis');

  const Modulo(this.rotulo);
  final String rotulo;
}

/// Nada (0), Ver (1) ou Tudo (2).
enum Nivel { nada, ver, tudo }

/// Usuário logado, com o acesso efetivo vindo de `/api/users/me`.
@immutable
class Usuario {
  const Usuario({
    required this.userId,
    required this.login,
    required this.profileId,
    required this.profileName,
    required this.permissoes,
    this.employeeId,
    this.nomeFuncionario,
    this.metaDiaria,
    this.taxaComissao = 0,
  });

  factory Usuario.fromJson(Map<String, Object?> j) {
    final emp = j['employee'] as Map<String, Object?>?;
    final perms = (j['permissions'] as Map<String, Object?>?) ?? const {};
    return Usuario(
      userId: j['userId']! as String,
      login: (j['login'] as String?) ?? '',
      profileId: (j['profileId'] as String?) ?? '',
      profileName: (j['profileName'] as String?) ?? '',
      employeeId: j['employeeId'] as String?,
      nomeFuncionario: emp?['name'] as String?,
      metaDiaria: emp == null ? null : dbl(emp['dailyGoal']),
      taxaComissao: emp == null ? 0 : (dbl(emp['commissionRate']) ?? 0),
      permissoes: {
        for (final m in Modulo.values) m: Nivel.values[((perms[m.name] as num?)?.toInt() ?? 0).clamp(0, 2)],
      },
    );
  }

  final String userId;
  final String login;
  final String profileId;
  final String profileName;
  final String? employeeId;
  final String? nomeFuncionario;

  /// Meta diária do vendedor (cadastro do funcionário).
  final double? metaDiaria;
  final double taxaComissao;
  final Map<Modulo, Nivel> permissoes;

  String get nome => (nomeFuncionario?.trim().isNotEmpty ?? false) ? nomeFuncionario!.trim() : login;

  String get primeiroNome {
    final p = nome.split(RegExp(r'\s+')).first;
    return p.isEmpty ? p : p[0].toUpperCase() + p.substring(1);
  }

  /// "Dono · admin" → "Dono".
  String get perfil => profileName.split(' · ').first;

  bool get isAdmin => profileId == 'admin';

  Nivel nivel(Modulo m) => permissoes[m] ?? Nivel.nada;

  bool pode(Modulo m, [Nivel n = Nivel.ver]) => nivel(m).index >= n.index;

  /// Visão de vendedor: sem o financeiro da loja (barra mostra Estoque).
  bool get vendedor => !pode(Modulo.financeiro);
}
