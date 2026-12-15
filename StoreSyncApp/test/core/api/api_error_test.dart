import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storesync_app/core/api/api_error.dart';

void main() {
  group('ApiError.fromProblem', () {
    test('ProblemDetails com code, field e extensões', () {
      final e = ApiError.fromProblem(409, {
        'title': 'Conflito',
        'status': 409,
        'detail': 'Já existe um produto com este código.',
        'instance': '/api/products',
        'code': 'duplicate',
        'field': 'reference',
        'conflictId': 'abc',
        'conflictName': 'Bermuda',
      });

      expect(e.status, 409);
      expect(e.code, 'duplicate');
      expect(e.field, 'reference');
      expect(e.message, 'Já existe um produto com este código.');
      expect(e.extras['conflictId'], 'abc');
      expect(e.extras['conflictName'], 'Bermuda');
      expect(e.extras.containsKey('title'), isFalse);
    });

    test('erro de validação do ASP.NET usa o primeiro campo de errors', () {
      final e = ApiError.fromProblem(400, {
        'title': 'One or more validation errors occurred.',
        'status': 400,
        'errors': {
          r'$.price': ['The JSON value could not be converted to System.Decimal.'],
        },
        'code': 'validation',
      });

      expect(e.code, 'validation');
      expect(e.field, 'price');
      expect(e.message, 'Verifique os dados informados.');
    });

    test('corpo em texto puro vira mensagem', () {
      final e = ApiError.fromProblem(500, 'Erro interno');
      expect(e.code, 'server_error');
      expect(e.message, 'Erro interno');
    });

    test('sem corpo usa mensagem padrão por status', () {
      expect(ApiError.fromProblem(404, null).message, 'Registro não encontrado.');
      expect(ApiError.fromProblem(403, null).code, 'forbidden');
    });
  });

  group('ApiError.fromDio', () {
    RequestOptions ro() => RequestOptions(path: '/api/x');

    test('sem resposta (rede) vira network', () {
      final e = ApiError.fromDio(DioException(
          requestOptions: ro(), type: DioExceptionType.connectionError));
      expect(e.code, ApiError.network);
      expect(e.isNetwork, isTrue);
      expect(e.message, contains('conexão'));
    });

    test('timeout vira network', () {
      final e = ApiError.fromDio(DioException(
          requestOptions: ro(), type: DioExceptionType.receiveTimeout));
      expect(e.isNetwork, isTrue);
    });

    test('com resposta usa o corpo', () {
      final e = ApiError.fromDio(DioException(
        requestOptions: ro(),
        type: DioExceptionType.badResponse,
        response: Response(
          requestOptions: ro(),
          statusCode: 409,
          data: {'detail': 'Cliente bloqueado.', 'code': 'client_blocked'},
        ),
      ));
      expect(e.code, 'client_blocked');
      expect(e.status, 409);
    });
  });
}
