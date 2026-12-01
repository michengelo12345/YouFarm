import 'package:flutter/foundation.dart';

/// Configuração do app lida em tempo de compilação.
///
/// A URL da API é injetada com `--dart-define`, nunca fica fixa no código:
///
/// ```
/// flutter run --dart-define=API_URL=https://api.seudominio.com
/// flutter build apk --release --dart-define=API_URL=https://api.seudominio.com
/// ```
///
/// Aceita a URL com ou sem `/api` no final; o resultado sempre termina em `/api`.
class AppConfig {
  AppConfig._();

  static const String _apiUrl = String.fromEnvironment('API_URL');

  /// Nome exibido do app.
  static const String appName = 'YouFarm';

  /// Versão exibida em Configurações. Informe na compilação para acompanhar o
  /// pubspec: `--dart-define=APP_VERSION=1.0.0`.
  static const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

  /// Servidor ao qual o app está conectado (apenas o host, sem caminho).
  static String get apiHost {
    try {
      return Uri.parse(apiBaseUrl).host;
    } catch (_) {
      return '—';
    }
  }

  /// Tempo máximo para estabelecer a conexão.
  static const Duration connectTimeout = Duration(seconds: 15);

  /// Tempo máximo para enviar o corpo da requisição.
  static const Duration sendTimeout = Duration(seconds: 30);

  /// Tempo máximo para receber a resposta.
  static const Duration receiveTimeout = Duration(seconds: 30);

  /// Só em debug: o emulador Android enxerga o PC em 10.0.2.2.
  static String get _debugFallback =>
      defaultTargetPlatform == TargetPlatform.android
          ? 'http://10.0.2.2:3000'
          : 'http://localhost:3000';

  /// URL base da API, sem barra final e terminando em `/api`.
  ///
  /// Lança [StateError] se `API_URL` estiver ausente (em release) ou for inválida.
  /// Em release exige `https://`, para que tokens nunca trafeguem em texto puro.
  static String get apiBaseUrl {
    var url = _apiUrl.trim();

    if (url.isEmpty) {
      if (!kDebugMode) {
        throw StateError(
          'API_URL não definida. Compile com --dart-define=API_URL=https://sua-api',
        );
      }
      url = _debugFallback;
    }

    url = url.replaceAll(RegExp(r'/+$'), '');

    final uri = Uri.tryParse(url);
    final validScheme = uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    if (uri == null || !validScheme || uri.host.isEmpty) {
      throw StateError('API_URL inválida: "$url". Use o formato https://host[:porta]');
    }
    if (kReleaseMode && uri.scheme != 'https') {
      throw StateError('Em release, API_URL deve usar https://. Recebido: "$url"');
    }

    return url.endsWith('/api') ? url : '$url/api';
  }

  /// Chame no início do `main()` para falhar cedo se a configuração estiver errada.
  static void ensureValid() {
    final url = apiBaseUrl; // dispara as validações
    if (kDebugMode) debugPrint('[AppConfig] API: $url');
  }
}
