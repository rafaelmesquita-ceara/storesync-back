import 'package:dio/dio.dart';

/// Erro da API no formato do app.
///
/// O back-end responde ProblemDetails quando recebe `Accept: application/problem+json`:
/// `{ title, status, detail, instance, code, field?, ...extensões }`.
/// Erros de model binding do ASP.NET trazem `errors: { campo: [mensagens] }`.
class ApiError implements Exception {
  ApiError({
    required this.status,
    required this.code,
    required this.message,
    this.field,
    Map<String, Object?>? extras,
  }) : extras = extras ?? const {};

  /// Sem resposta do servidor (sem internet, servidor fora, timeout).
  static const network = 'network';

  /// Status HTTP; 0 quando não houve resposta.
  final int status;

  /// Código estável do back-end (`duplicate`, `in_use`, `client_blocked`, ...).
  final String code;

  /// Mensagem para o usuário, em pt-BR.
  final String message;

  /// Campo do formulário (camelCase) quando o erro é de um campo.
  final String? field;

  /// Extensões do ProblemDetails (`conflictId`, `residualReference`, ...).
  final Map<String, Object?> extras;

  bool get isNetwork => code == network;
  bool get isUnauthorized => status == 401;
  bool get isForbidden => status == 403;
  bool get isNotFound => status == 404;

  static const _padrao = {'title', 'status', 'detail', 'instance', 'type', 'code', 'field', 'errors', 'traceId'};

  factory ApiError.fromProblem(int status, Object? body) {
    if (body is Map) {
      final map = body.map((k, v) => MapEntry(k.toString(), v));
      final extras = <String, Object?>{
        for (final e in map.entries)
          if (!_padrao.contains(e.key)) e.key: e.value,
      };

      String? field = map['field'] as String?;
      String? message = map['detail'] as String?;

      final errors = map['errors'];
      if (errors is Map && errors.isNotEmpty) {
        field ??= _campo(errors.keys.first.toString());
        message ??= 'Verifique os dados informados.';
      }

      return ApiError(
        status: status,
        code: (map['code'] as String?) ?? _codigo(status),
        message: (message == null || message.isEmpty) ? _mensagem(status) : message,
        field: field,
        extras: extras,
      );
    }

    final texto = body is String ? body.trim() : '';
    return ApiError(
      status: status,
      code: _codigo(status),
      message: texto.isNotEmpty ? texto : _mensagem(status),
    );
  }

  factory ApiError.fromDio(DioException e) {
    if (e.error is ApiError) return e.error as ApiError;
    final r = e.response;
    if (r == null) {
      return ApiError(
        status: 0,
        code: network,
        message: 'Sem conexão com o servidor. Verifique a internet e tente novamente.',
      );
    }
    return ApiError.fromProblem(r.statusCode ?? 0, r.data);
  }

  /// `$.price` → `price`; `Product.Price` → `price`.
  static String _campo(String chave) {
    final semPrefixo = chave.replaceFirst(RegExp(r'^\$\.?'), '');
    final ultimo = semPrefixo.split('.').last;
    if (ultimo.isEmpty) return chave;
    return ultimo[0].toLowerCase() + ultimo.substring(1);
  }

  static String _codigo(int status) => switch (status) {
        400 => 'validation',
        401 => 'unauthorized',
        403 => 'forbidden',
        404 => 'not_found',
        409 => 'conflict',
        _ => 'server_error',
      };

  static String _mensagem(int status) => switch (status) {
        400 => 'Verifique os dados informados.',
        401 => 'Sessão expirada. Entre novamente.',
        403 => 'Você não tem permissão para isso.',
        404 => 'Registro não encontrado.',
        409 => 'Não foi possível concluir: conflito com outro registro.',
        _ => 'Algo deu errado no servidor. Tente novamente.',
      };

  @override
  String toString() => 'ApiError($status, $code, $message${field != null ? ', field: $field' : ''})';
}
