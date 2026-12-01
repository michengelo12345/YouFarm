import 'package:dio/dio.dart';

import '../storage/secure_storage.dart';
import 'api_exception.dart';

enum _RefreshOutcome {
  /// Tokens renovados e salvos.
  refreshed,

  /// O refresh token é inválido/expirou: a sessão acabou, o usuário precisa logar.
  sessionExpired,

  /// Falha temporária (sem internet, 5xx, 429...): a sessão continua válida.
  failed,
}

/// Interceptor de autenticação do YouFarm.
///
/// 1. **Requisição:** adiciona `Authorization: Bearer <access token>`.
///    Não envia o token para `/auth/login`, `/auth/register`, `/auth/refresh`
///    e `/auth/logout` (rotas públicas), nem quando a requisição traz
///    `extra: {AuthInterceptor.skipAuthKey: true}`.
///
/// 2. **Erro 401:** chama `POST /auth/refresh`, salva os novos tokens e repete a
///    requisição original, uma única vez.
///    - Várias requisições que falham juntas compartilham UMA só renovação. Isso
///      é obrigatório: o servidor rotaciona o refresh token a cada uso e trata
///      reuso como roubo, revogando a sessão inteira.
///    - Se o refresh token foi rejeitado, apaga a sessão e avisa
///      [onSessionExpired] (o app deve levar o usuário ao login).
///    - Se a renovação falhar por problema temporário (offline, 5xx), a sessão
///      é mantida e o erro original segue para quem chamou.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required Dio dio,
    required SecureStorage storage,
    required void Function() onSessionExpired,
    Dio? refreshDio,
  })  : _dio = dio,
        _storage = storage,
        _onSessionExpired = onSessionExpired,
        // Instância "limpa" (sem interceptors) para renovar o token sem recursão.
        _refreshDio = refreshDio ??
            Dio(BaseOptions(
              baseUrl: dio.options.baseUrl,
              connectTimeout: dio.options.connectTimeout,
              sendTimeout: dio.options.sendTimeout,
              receiveTimeout: dio.options.receiveTimeout,
              contentType: Headers.jsonContentType,
              responseType: ResponseType.json,
              followRedirects: false,
              headers: const {'Accept': 'application/json'},
            ));

  /// Use em `Options(extra: {AuthInterceptor.skipAuthKey: true})` para não
  /// anexar o token nem tentar renovar a sessão numa requisição específica.
  static const String skipAuthKey = 'skipAuth';

  static const String _retriedKey = 'authRetried';

  /// Rotas públicas da API: nunca recebem o token e um 401 nelas não dispara renovação.
  static const List<String> _publicSuffixes = [
    '/auth/login',
    '/auth/register',
    '/auth/refresh',
    '/auth/logout',
  ];

  /// Códigos de 401 em que renovar a sessão faz sentido.
  /// (INVALID_CREDENTIALS, por exemplo, é "senha atual incorreta": renovar não ajuda.)
  static const Set<String> _refreshableCodes = {
    'TOKEN_EXPIRED',
    'TOKEN_OUTDATED',
    'INVALID_TOKEN',
    'UNAUTHENTICATED',
  };

  final Dio _dio;
  final Dio _refreshDio;
  final SecureStorage _storage;
  final void Function() _onSessionExpired;

  /// Renovação em andamento, compartilhada por todas as requisições que falharem.
  Future<_RefreshOutcome>? _refreshInFlight;

  bool _skipsAuth(RequestOptions options) {
    if (options.extra[skipAuthKey] == true) return true;
    final path = options.uri.path;
    return _publicSuffixes.any((suffix) => path.endsWith(suffix));
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_skipsAuth(options)) {
      final token = await _storage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;

    final isUnauthorized =
        err.type == DioExceptionType.badResponse && err.response?.statusCode == 401;
    final alreadyRetried = options.extra[_retriedKey] == true;

    if (!isUnauthorized || alreadyRetried || _skipsAuth(options) || !_shouldRefresh(err)) {
      handler.next(err);
      return;
    }

    // Se outra requisição já renovou o token enquanto esta estava em voo, basta
    // repetir com o token atual (não gasta outra renovação).
    final usedHeader = options.headers['Authorization'];
    final current = await _storage.readAccessToken();
    String? newToken;

    if (current != null && current.isNotEmpty && usedHeader != 'Bearer $current') {
      newToken = current;
    } else {
      final outcome = await _refreshTokens();
      if (outcome != _RefreshOutcome.refreshed) {
        handler.next(err);
        return;
      }
      newToken = await _storage.readAccessToken();
    }

    if (newToken == null || newToken.isEmpty) {
      handler.next(err);
      return;
    }

    try {
      final response = await _dio.fetch<dynamic>(_cloneForRetry(options, newToken));
      handler.resolve(response);
    } on DioException catch (retryError) {
      handler.reject(retryError);
    }
  }

  bool _shouldRefresh(DioException err) {
    final code = ApiException.errorCodeOf(err.response?.data);
    return code == null || _refreshableCodes.contains(code);
  }

  RequestOptions _cloneForRetry(RequestOptions options, String token) {
    final data = options.data;
    return options.copyWith(
      headers: <String, dynamic>{
        ...options.headers,
        'Authorization': 'Bearer $token',
      },
      extra: <String, dynamic>{...options.extra, _retriedKey: true},
      // Um FormData só pode ser enviado uma vez; é preciso clonar para repetir.
      data: data is FormData ? data.clone() : data,
    );
  }

  /// Garante uma única renovação por vez; quem chegar durante ela aguarda o mesmo resultado.
  Future<_RefreshOutcome> _refreshTokens() {
    return _refreshInFlight ??=
        _performRefresh().whenComplete(() => _refreshInFlight = null);
  }

  Future<_RefreshOutcome> _performRefresh() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      await _expireSession();
      return _RefreshOutcome.sessionExpired;
    }

    try {
      final response = await _refreshDio.post<dynamic>(
        '/auth/refresh',
        data: <String, dynamic>{'refresh_token': refreshToken},
      );

      final body = response.data;
      final access = body is Map ? body['token'] : null;
      final refresh = body is Map ? body['refresh_token'] : null;
      if (access is! String || refresh is! String || access.isEmpty || refresh.isEmpty) {
        return _RefreshOutcome.failed;
      }

      await _storage.saveTokens(accessToken: access, refreshToken: refresh);
      return _RefreshOutcome.refreshed;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // 400/401/403: o servidor rejeitou o refresh token (inválido, expirado, reusado ou revogado).
      if (status == 400 || status == 401 || status == 403) {
        await _expireSession();
        return _RefreshOutcome.sessionExpired;
      }
      // Offline, timeout, 429, 5xx: a sessão pode continuar válida; não apaga nada.
      return _RefreshOutcome.failed;
    }
  }

  Future<void> _expireSession() async {
    await _storage.clear();
    _onSessionExpired();
  }
}
