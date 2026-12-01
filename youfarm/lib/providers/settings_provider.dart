import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'base_provider.dart';

/// Tipos de alerta que o usuário pode ligar ou desligar.
enum NotificationKind {
  /// Vacinações perto de vencer.
  vacinacao,

  /// Colheitas próximas.
  colheita,

  /// Itens do estoque acabando.
  estoque,

  /// Resumo financeiro semanal.
  financeiro,
}

/// Preferências do aplicativo neste aparelho: tema e notificações.
///
/// Tudo é salvo em `SharedPreferences` (sobrevive ao logout, pois não são dados
/// da conta) e lido na criação do provider, então o tema já nasce correto, sem
/// "piscar" o tema errado na abertura do app.
///
/// As mudanças valem na hora (otimista): o estado muda e notifica, e a gravação
/// acontece em seguida. Uma falha ao gravar não desfaz a escolha da sessão atual.
class SettingsProvider extends BaseProvider {
  SettingsProvider({required SharedPreferences prefs}) : _prefs = prefs {
    _themeMode = _readThemeMode();
    _notificationsEnabled = _prefs.getBool(_kNotifications) ?? true;
    for (final kind in NotificationKind.values) {
      _kinds[kind] = _prefs.getBool(_kindKey(kind)) ?? _defaults[kind]!;
    }
  }

  static const String _kTheme = 'youfarm.settings.theme_mode';
  static const String _kNotifications = 'youfarm.settings.notifications';

  static const Map<NotificationKind, bool> _defaults = {
    NotificationKind.vacinacao: true,
    NotificationKind.colheita: true,
    NotificationKind.estoque: true,
    NotificationKind.financeiro: false,
  };

  final SharedPreferences _prefs;
  late ThemeMode _themeMode;
  late bool _notificationsEnabled;
  final Map<NotificationKind, bool> _kinds = {};

  static String _kindKey(NotificationKind kind) => 'youfarm.settings.notify.${kind.name}';

  // ------------------------------ Tema ------------------------------

  /// Tema escolhido: acompanha o aparelho, claro ou escuro.
  ThemeMode get themeMode => _themeMode;

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    await _write(() => _prefs.setString(_kTheme, mode.name));
  }

  ThemeMode _readThemeMode() {
    final raw = _prefs.getString(_kTheme);
    for (final mode in ThemeMode.values) {
      if (mode.name == raw) return mode;
    }
    return ThemeMode.system;
  }

  // ------------------------------ Notificações ------------------------------

  /// Chave geral: desligada, nenhum alerta é enviado, qualquer que seja o tipo.
  bool get notificationsEnabled => _notificationsEnabled;

  Future<void> setNotificationsEnabled(bool value) async {
    if (value == _notificationsEnabled) return;
    _notificationsEnabled = value;
    notifyListeners();
    await _write(() => _prefs.setBool(_kNotifications, value));
  }

  /// Preferência do tipo [kind] (independe da chave geral).
  bool isKindEnabled(NotificationKind kind) => _kinds[kind] ?? _defaults[kind]!;

  /// O alerta do tipo [kind] deve ser enviado: chave geral ligada E tipo ligado.
  bool shouldNotify(NotificationKind kind) => _notificationsEnabled && isKindEnabled(kind);

  Future<void> setKindEnabled(NotificationKind kind, bool value) async {
    if (isKindEnabled(kind) == value) return;
    _kinds[kind] = value;
    notifyListeners();
    await _write(() => _prefs.setBool(_kindKey(kind), value));
  }

  // ------------------------------ Internos ------------------------------

  Future<void> _write(Future<bool> Function() operation) async {
    try {
      final ok = await operation();
      if (!ok && kDebugMode) debugPrint('[SettingsProvider] não foi possível gravar a preferência');
    } catch (e) {
      if (kDebugMode) debugPrint('[SettingsProvider] erro ao gravar a preferência: $e');
    }
  }
}
