import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda o access token (JWT) e o refresh token no armazenamento seguro do
/// sistema (Keychain no iOS, Keystore no Android).
///
/// - Mantém um cache em memória: o interceptor lê o token a cada requisição e
///   acessar o Keystore toda vez seria lento.
/// - Se o armazenamento estiver corrompido (acontece no Android após restaurar
///   backup ou trocar de aparelho), ele é limpo e o usuário simplesmente faz
///   login de novo, em vez do app travar.
class SecureStorage {
  SecureStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  static const String _kAccessToken = 'youfarm.access_token';
  static const String _kRefreshToken = 'youfarm.refresh_token';
  static const String _kActiveFarm = 'youfarm.active_farm_id';

  final FlutterSecureStorage _storage;

  String? _accessCache;
  String? _refreshCache;
  bool _accessLoaded = false;
  bool _refreshLoaded = false;
  int? _activeFarmCache;
  bool _activeFarmLoaded = false;

  /// Token JWT de acesso (curta duração), ou `null` se não houver sessão.
  Future<String?> readAccessToken() async {
    if (!_accessLoaded) {
      _accessCache = await _read(_kAccessToken);
      _accessLoaded = true;
    }
    return _accessCache;
  }

  /// Refresh token (longa duração), ou `null` se não houver sessão.
  Future<String?> readRefreshToken() async {
    if (!_refreshLoaded) {
      _refreshCache = await _read(_kRefreshToken);
      _refreshLoaded = true;
    }
    return _refreshCache;
  }

  /// Id da fazenda ativa escolhida neste aparelho, ou `null`.
  ///
  /// É uma cópia de conveniência (a tela mostra a escolha na hora, até offline).
  /// A fonte de verdade é o servidor: a fazenda que vale é a do token.
  Future<int?> readActiveFarmId() async {
    if (!_activeFarmLoaded) {
      final raw = await _read(_kActiveFarm);
      _activeFarmCache = raw == null ? null : int.tryParse(raw);
      _activeFarmLoaded = true;
    }
    return _activeFarmCache;
  }

  /// Salva (ou, com `null`, apaga) a fazenda ativa escolhida.
  Future<void> saveActiveFarmId(int? id) async {
    _activeFarmCache = id;
    _activeFarmLoaded = true;
    try {
      if (id == null) {
        await _storage.delete(key: _kActiveFarm);
      } else {
        await _storage.write(key: _kActiveFarm, value: '$id');
      }
    } catch (e) {
      _log('Falha ao gravar a fazenda ativa: $e');
    }
  }

  /// `true` se existe um refresh token salvo (ou seja, o usuário já fez login).
  Future<bool> hasSession() async {
    final token = await readRefreshToken();
    return token != null && token.isNotEmpty;
  }

  /// Salva os dois tokens. Chame após login, cadastro e renovação.
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    // O cache é atualizado primeiro: mesmo que a gravação falhe, a sessão
    // continua funcionando em memória até o app ser fechado.
    _accessCache = accessToken;
    _refreshCache = refreshToken;
    _accessLoaded = true;
    _refreshLoaded = true;

    try {
      await Future.wait<void>([
        _storage.write(key: _kAccessToken, value: accessToken),
        _storage.write(key: _kRefreshToken, value: refreshToken),
      ]);
    } catch (e) {
      _log('Falha ao gravar tokens: $e');
      await _wipe();
    }
  }

  /// Apaga a sessão (logout ou sessão expirada).
  Future<void> clear() async {
    _accessCache = null;
    _refreshCache = null;
    _accessLoaded = true;
    _refreshLoaded = true;
    _activeFarmCache = null;
    _activeFarmLoaded = true;
    await _wipe();
  }

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (e) {
      _log('Armazenamento seguro ilegível, limpando: $e');
      await _wipe();
      return null;
    }
  }

  Future<void> _wipe() async {
    try {
      await _storage.deleteAll();
    } catch (e) {
      _log('Falha ao limpar armazenamento seguro: $e');
    }
  }

  void _log(String message) {
    // Nunca registra valores de tokens, apenas mensagens de erro.
    if (kDebugMode) debugPrint('[SecureStorage] $message');
  }
}
