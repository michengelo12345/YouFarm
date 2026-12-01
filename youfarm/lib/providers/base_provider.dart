import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';

/// Base dos providers do YouFarm.
///
/// - Ignora notificações depois do `dispose`: respostas de rede que chegam
///   tarde não causam o erro "ChangeNotifier usado após dispose".
/// - Converte qualquer erro em mensagem pronta para a interface.
abstract class BaseProvider extends ChangeNotifier {
  bool _disposed = false;

  /// O provider já foi descartado.
  bool get isDisposed => _disposed;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Mensagem amigável para [error]. `ApiException` já traz texto em português
  /// (os repositórios o ajustam por contexto); qualquer outra coisa vira uma
  /// mensagem genérica, e o detalhe técnico vai só para o log de debug.
  @protected
  String messageFor(Object error) {
    if (error is ApiException) return error.fullMessage;
    if (kDebugMode) debugPrint('[$runtimeType] erro inesperado: $error');
    return 'Ocorreu um erro inesperado. Tente novamente.';
  }
}
