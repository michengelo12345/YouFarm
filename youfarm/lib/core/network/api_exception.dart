import 'package:dio/dio.dart';

/// Categorias de erro, para a interface decidir o que mostrar ou fazer.
enum ApiErrorType {
  /// Sem internet ou servidor inacessível.
  network,

  /// A conexão ou a resposta demorou demais.
  timeout,

  /// Certificado TLS inválido.
  badCertificate,

  /// Requisição cancelada pelo app.
  cancelled,

  /// 400: dados inválidos (veja [ApiException.fieldErrors]).
  validation,

  /// 401: sessão inválida ou expirada.
  unauthorized,

  /// 403: sem permissão (ex.: usuário ainda sem fazenda).
  forbidden,

  /// 404
  notFound,

  /// 409: conflito (e-mail já cadastrado, registro em uso...).
  conflict,

  /// 429: muitas requisições.
  rateLimited,

  /// 5xx
  server,

  /// Qualquer outro caso.
  unknown,
}

/// Erro de um campo específico, vindo da validação da API.
class ApiFieldError {
  const ApiFieldError({required this.field, required this.message});

  final String field;
  final String message;

  @override
  String toString() => '$field: $message';
}

/// Exceção única que as telas e repositórios precisam tratar.
///
/// A API responde erros como:
/// `{ "error": { "code": "...", "message": "...", "details": [{ "field": "...", "message": "..." }] } }`
class ApiException implements Exception {
  const ApiException({
    required this.type,
    required this.message,
    this.statusCode,
    this.code,
    this.fieldErrors = const [],
    this.messageHasDetails = false,
  });

  final ApiErrorType type;

  /// Mensagem em português, pronta para mostrar ao usuário.
  final String message;

  final int? statusCode;

  /// Código da API (ex.: `EMAIL_IN_USE`, `FAZENDA_REQUIRED`, `TOKEN_EXPIRED`).
  final String? code;

  final List<ApiFieldError> fieldErrors;

  /// `true` quando [message] já inclui o texto dos campos com erro (os
  /// repositórios montam mensagens como "Nome é obrigatório"). Evita repetir os
  /// detalhes em [fullMessage].
  final bool messageHasDetails;

  bool get isNetworkProblem =>
      type == ApiErrorType.network || type == ApiErrorType.timeout;

  /// O usuário precisa criar uma fazenda ou usar um convite antes de continuar.
  bool get isFazendaRequired => code == 'FAZENDA_REQUIRED';

  /// Mensagem principal + detalhes por campo, pronta para exibir em formulários.
  String get fullMessage => (fieldErrors.isEmpty || messageHasDetails)
      ? message
      : '$message\n${fieldErrors.join('\n')}';

  /// Cópia com outra mensagem (mantém tipo, status, código e campos).
  ApiException withMessage(String newMessage, {bool hasDetails = false}) {
    return ApiException(
      type: type,
      message: newMessage,
      statusCode: statusCode,
      code: code,
      fieldErrors: fieldErrors,
      messageHasDetails: hasDetails,
    );
  }

  /// Mensagem de um campo específico, se a API informou.
  String? messageForField(String field) {
    for (final e in fieldErrors) {
      if (e.field == field) return e.message;
    }
    return null;
  }

  /// Extrai `error.code` do corpo de uma resposta de erro da API.
  static String? errorCodeOf(dynamic body) {
    if (body is Map && body['error'] is Map) {
      final code = (body['error'] as Map)['code'];
      if (code is String) return code;
    }
    return null;
  }

  static const ApiException _timeoutError = ApiException(
    type: ApiErrorType.timeout,
    message: 'O servidor demorou para responder. Tente novamente.',
  );

  static const ApiException _unknownError = ApiException(
    type: ApiErrorType.unknown,
    message: 'Não foi possível completar a operação. Tente novamente.',
  );

  /// Converte qualquer [DioException] em [ApiException].
  /// Se o erro já foi convertido antes, devolve o mesmo objeto.
  factory ApiException.fromDioException(DioException e) {
    final existing = e.error;
    if (existing is ApiException) return existing;

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return _timeoutError;
      case DioExceptionType.connectionError:
        return const ApiException(
          type: ApiErrorType.network,
          message: 'Sem conexão com a internet. Verifique sua rede e tente novamente.',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          type: ApiErrorType.badCertificate,
          message: 'Não foi possível validar a segurança da conexão com o servidor.',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          type: ApiErrorType.cancelled,
          message: 'Requisição cancelada.',
        );
      case DioExceptionType.badResponse:
        return ApiException.fromResponse(e.response);
      case DioExceptionType.unknown:
        return _unknownError;
      // Qualquer tipo que o Dio acrescente no futuro (como `transformTimeout`, das
      // versões mais novas) cai aqui. Comparar pelo NOME, em vez de citar a constante,
      // evita depender de ela existir na versão instalada: o `switch` compila em
      // qualquer Dio 5.x, e tipos de tempo esgotado continuam tratados como tal.
      default:
        return e.type.name.toLowerCase().contains('timeout') ? _timeoutError : _unknownError;
    }
  }

  /// Converte uma resposta HTTP de erro em [ApiException].
  factory ApiException.fromResponse(Response<dynamic>? response) {
    final status = response?.statusCode;
    final body = response?.data;

    String? code;
    String? serverMessage;
    final fields = <ApiFieldError>[];

    if (body is Map && body['error'] is Map) {
      final error = body['error'] as Map;
      if (error['code'] is String) code = error['code'] as String;
      if (error['message'] is String) serverMessage = error['message'] as String;
      final details = error['details'];
      if (details is List) {
        for (final item in details) {
          if (item is Map && item['field'] is String && item['message'] is String) {
            fields.add(ApiFieldError(
              field: item['field'] as String,
              message: item['message'] as String,
            ));
          }
        }
      }
    }

    final ApiErrorType type;
    final String fallback;
    if (status == 400 || status == 422) {
      type = ApiErrorType.validation;
      fallback = 'Verifique os dados informados.';
    } else if (status == 401) {
      type = ApiErrorType.unauthorized;
      fallback = 'Sua sessão expirou. Faça login novamente.';
    } else if (status == 403) {
      type = ApiErrorType.forbidden;
      fallback = 'Você não tem permissão para realizar esta ação.';
    } else if (status == 404) {
      type = ApiErrorType.notFound;
      fallback = 'Registro não encontrado.';
    } else if (status == 409) {
      type = ApiErrorType.conflict;
      fallback = 'Esta operação entra em conflito com dados existentes.';
    } else if (status == 429) {
      type = ApiErrorType.rateLimited;
      fallback = 'Muitas tentativas. Aguarde um pouco e tente novamente.';
    } else if (status != null && status >= 500) {
      type = ApiErrorType.server;
      fallback = 'Erro no servidor. Tente novamente em instantes.';
    } else {
      type = ApiErrorType.unknown;
      fallback = 'Não foi possível completar a operação. Tente novamente.';
    }

    return ApiException(
      type: type,
      // Em erros 5xx nunca exibimos texto vindo do servidor.
      message: (type == ApiErrorType.server ? null : serverMessage) ?? fallback,
      statusCode: status,
      code: code,
      fieldErrors: fields,
    );
  }

  @override
  String toString() =>
      'ApiException(${type.name}${statusCode != null ? ', $statusCode' : ''}'
      '${code != null ? ', $code' : ''}): $message';
}