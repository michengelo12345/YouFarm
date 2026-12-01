import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/secure_storage.dart';
import 'api_exception.dart';
import 'auth_interceptor.dart';

/// Cliente HTTP do YouFarm (Dio já configurado).
///
/// - URL base e timeouts vindos de [AppConfig].
/// - Header `Authorization` e renovação automática de token ([AuthInterceptor]).
/// - Todo erro sai como [ApiException]: os métodos [get], [post], [put] e [delete]
///   lançam [ApiException] diretamente; quem usar [dio] cru recebe um
///   `DioException` cujo `error` é uma [ApiException].
///
/// ```dart
/// final api = ApiClient(storage: SecureStorage());
/// final res = await api.get('/animais', queryParameters: {'limit': 20});
/// final lista = res.data['data'] as List;
/// ```
class ApiClient {
  ApiClient({
    required SecureStorage storage,
    String? baseUrl,
    Dio? dio,
  })  : _storage = storage,
        dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl ?? AppConfig.apiBaseUrl,
              connectTimeout: AppConfig.connectTimeout,
              sendTimeout: AppConfig.sendTimeout,
              receiveTimeout: AppConfig.receiveTimeout,
              contentType: Headers.jsonContentType,
              responseType: ResponseType.json,
              // Não segue redirecionamentos: evita enviar o token para outro host.
              followRedirects: false,
              headers: const {'Accept': 'application/json'},
            )) {
    if (kDebugMode) this.dio.interceptors.add(_SafeLogInterceptor());
    this.dio.interceptors.add(
      AuthInterceptor(
        dio: this.dio,
        storage: _storage,
        onSessionExpired: _notifySessionExpired,
      ),
    );
    // Precisa vir DEPOIS do AuthInterceptor, que depende do erro 401 original.
    this.dio.interceptors.add(_ApiErrorInterceptor());
  }

  /// Instância do Dio, caso precise de algo fora dos atalhos abaixo (ex.: upload).
  final Dio dio;

  final SecureStorage _storage;

  final StreamController<void> _sessionExpired = StreamController<void>.broadcast();

  /// Emite quando a sessão acaba (refresh token rejeitado). O app deve limpar o
  /// estado do usuário e navegar para a tela de login.
  Stream<void> get sessionExpired => _sessionExpired.stream;

  SecureStorage get storage => _storage;

  void _notifySessionExpired() {
    if (!_sessionExpired.isClosed) _sessionExpired.add(null);
  }

  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _send(() => dio.get<dynamic>(
          path,
          queryParameters: queryParameters,
          options: options,
          cancelToken: cancelToken,
        ));
  }

  Future<Response<dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _send(() => dio.post<dynamic>(
          path,
          data: data,
          queryParameters: queryParameters,
          options: options,
          cancelToken: cancelToken,
        ));
  }

  Future<Response<dynamic>> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _send(() => dio.put<dynamic>(
          path,
          data: data,
          queryParameters: queryParameters,
          options: options,
          cancelToken: cancelToken,
        ));
  }

  Future<Response<dynamic>> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) {
    return _send(() => dio.delete<dynamic>(
          path,
          data: data,
          queryParameters: queryParameters,
          options: options,
          cancelToken: cancelToken,
        ));
  }

  Future<Response<dynamic>> _send(Future<Response<dynamic>> Function() request) async {
    try {
      return await request();
    } on DioException catch (e) {
      // Preserva o stack trace original ao trocar o tipo da exceção.
      Error.throwWithStackTrace(ApiException.fromDioException(e), e.stackTrace);
    }
  }

  /// Libera recursos. Chame ao encerrar o app (ou nos testes).
  Future<void> dispose() async {
    dio.close();
    await _sessionExpired.close();
  }
}

/// Converte qualquer erro do Dio em um [DioException] cujo `error` é [ApiException].
class _ApiErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.error is ApiException) {
      handler.next(err);
      return;
    }
    handler.next(DioException(
      requestOptions: err.requestOptions,
      response: err.response,
      type: err.type,
      error: ApiException.fromDioException(err),
      stackTrace: err.stackTrace,
      message: err.message,
    ));
  }
}

/// Log só em debug. Registra método, caminho, status e duração.
/// NUNCA registra headers, query string nem corpo (tokens e senhas).
class _SafeLogInterceptor extends Interceptor {
  static const String _startKey = 'logStartedAt';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    _log(response.requestOptions, response.statusCode?.toString() ?? '-');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _log(err.requestOptions, err.response?.statusCode?.toString() ?? err.type.name);
    handler.next(err);
  }

  void _log(RequestOptions options, String result) {
    final started = options.extra[_startKey];
    final elapsed = started is int
        ? '${DateTime.now().millisecondsSinceEpoch - started}ms'
        : '-';
    debugPrint('[API] ${options.method} ${options.uri.path} -> $result ($elapsed)');
  }
}
