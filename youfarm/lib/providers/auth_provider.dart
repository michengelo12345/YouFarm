import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../core/network/api_exception.dart';
import '../models/fazenda.dart';
import '../models/usuario.dart';
import '../repositories/auth_repository.dart';
import 'base_provider.dart';
import 'load_status.dart';

/// Autenticação: sessão, usuário logado e estado das operações (login,
/// cadastro, fazenda, perfil e logout).
///
/// Três grupos de estado, todos reativos (`notifyListeners`):
/// 1. **Sessão** ([isAuthenticated], [hasFarm], [usuario], [fazenda]): é o que o
///    `go_router` observa (ele usa este provider como `refreshListenable`).
/// 2. **Ações** ([status], [isLoading], [errorMessage]): login, cadastro, criação
///    de fazenda e atualização de perfil. Os métodos retornam `true`/`false` e
///    **não lançam**: a falha vira [errorMessage].
/// 3. **Carga do perfil** ([profileStatus], [profileError]): `loadProfile`.
///
/// "Ter sessão" significa ter um refresh token salvo. O access token dura 15 min
/// e é renovado pelo `AuthInterceptor`; se o servidor recusar o refresh token, o
/// interceptor emite `sessionExpired` e este provider derruba a sessão (o router
/// volta ao /login).
class AuthProvider extends BaseProvider {
  AuthProvider({required AuthRepository repository}) : _repo = repository {
    _sessionSub = repository.sessionExpired.listen((_) => _handleSessionExpired());
  }

  final AuthRepository _repo;
  StreamSubscription<void>? _sessionSub;

  // Sessão
  bool _initialized = false;
  bool _authenticated = false;
  int? _farmId;
  Usuario? _usuario;
  Fazenda? _fazenda;
  int _sessionGen = 0; // descarta respostas que chegam depois de um logout

  // Ações
  LoadStatus _status = LoadStatus.idle;
  String? _errorMessage;
  String? _errorCode;

  // Perfil
  LoadStatus _profileStatus = LoadStatus.idle;
  String? _profileError;

  // ------------------------------ Sessão ------------------------------

  /// `true` depois de [init] (chame antes do `runApp`).
  bool get isInitialized => _initialized;

  /// Existe uma sessão salva neste aparelho.
  bool get isAuthenticated => _authenticated;

  /// O token atual traz uma fazenda. Serve só para decidir a navegação:
  /// quem garante o isolamento dos dados é o servidor.
  bool get hasFarm => _farmId != null;

  /// Id da fazenda ativa (da claim do token), ou `null`. Os providers de dados
  /// observam este valor para limpar o cache quando a fazenda muda.
  int? get farmId => _farmId;

  /// Usuário logado (disponível após login/cadastro ou [loadProfile]).
  Usuario? get usuario => _usuario;

  /// Fazenda do usuário, se já carregada.
  Fazenda? get fazenda => _fazenda;

  String get nomeUsuario => _usuario?.nome ?? '';
  String get primeiroNome => _usuario?.primeiroNome ?? '';

  // ------------------------------ Ações ------------------------------

  LoadStatus get status => _status;
  bool get isLoading => _status == LoadStatus.loading;
  bool get hasError => _status == LoadStatus.error;

  /// Mensagem da última ação que falhou (ou `null`).
  String? get errorMessage => _errorMessage;

  /// Código da API da última falha (ex.: `EMAIL_IN_USE`), se houver. Permite à
  /// tela reagir a erros específicos, como voltar ao campo de e-mail.
  String? get errorCode => _errorCode;

  // ------------------------------ Perfil ------------------------------

  LoadStatus get profileStatus => _profileStatus;
  bool get isProfileLoading => _profileStatus == LoadStatus.loading;
  String? get profileError => _profileError;

  // -------------------------------------------------------------------

  /// Lê o armazenamento seguro (sem rede, então o app abre mesmo offline).
  Future<void> init() async {
    _authenticated = await _repo.hasSession();
    _farmId = _authenticated ? _farmIdFromToken(await _repo.readAccessToken()) : null;
    _initialized = true;
    notifyListeners();
  }

  /// Entra com e-mail e senha. `false` em caso de falha (veja [errorMessage]).
  Future<bool> login({required String email, required String senha}) {
    return _run(() async {
      final session = await _repo.login(email: email, senha: senha);
      await _applySession(session);
    });
  }

  /// Cria a conta.
  /// - [novaFazenda]: cria a primeira fazenda junto com a conta.
  /// - [codigoConvite]: entra numa fazenda existente.
  /// - nenhum dos dois: o router leva o usuário a /farm-select para criar a sua.
  Future<bool> register({
    required String nome,
    required String email,
    required String senha,
    String? telefone,
    String? codigoConvite,
    Fazenda? novaFazenda,
  }) {
    return _run(() async {
      final session = await _repo.register(
        nome: nome,
        email: email,
        senha: senha,
        telefone: telefone,
        codigoConvite: codigoConvite,
        novaFazenda: novaFazenda,
      );
      await _applySession(session);
    });
  }

  /// Chame depois de criar ou trocar a fazenda ativa (o repositório já guardou o
  /// novo token). Relê a fazenda do token e avisa o router e os providers.
  Future<void> syncFarm({Fazenda? fazenda}) async {
    _farmId = _farmIdFromToken(await _repo.readAccessToken());
    if (fazenda != null) {
      _fazenda = fazenda;
      final user = _usuario;
      if (user != null) _usuario = user.copyWith(fazendaIdFazenda: fazenda.idFazenda);
    }
    notifyListeners();
  }

  Future<bool> updateProfile({required String nome, String? telefone}) {
    return _run(() async {
      _usuario = await _repo.atualizarPerfil(nome: nome, telefone: telefone);
    });
  }

  /// Carrega usuário e fazenda do servidor (estado em [profileStatus]).
  Future<bool> loadProfile() async {
    if (_profileStatus == LoadStatus.loading) return false;
    final gen = _sessionGen;
    _profileStatus = LoadStatus.loading;
    _profileError = null;
    notifyListeners();
    try {
      final results = await Future.wait<Object?>([
        _repo.getCurrentUser(),
        _repo.getCurrentFazenda(),
      ]);
      if (gen != _sessionGen) return false; // saiu da conta enquanto carregava
      _usuario = results[0] as Usuario;
      _fazenda = results[1] as Fazenda?;
      _profileStatus = LoadStatus.success;
      notifyListeners();
      return true;
    } catch (e) {
      if (gen != _sessionGen) return false;
      _profileError = messageFor(e);
      _profileStatus = LoadStatus.error;
      notifyListeners();
      return false;
    }
  }

  /// Encerra a sessão (no servidor, se houver rede) e apaga os tokens locais.
  /// O logout local sempre acontece. O router volta ao /login sozinho.
  Future<void> logout() async {
    await _repo.logout();
    _resetSession();
    notifyListeners();
  }

  /// Limpa a mensagem de erro (ex.: ao abrir outra tela de formulário).
  void clearError() {
    if (_errorMessage == null && _status != LoadStatus.error) return;
    _errorMessage = null;
    _errorCode = null;
    _status = LoadStatus.idle;
    notifyListeners();
  }

  // -------------------------------------------------------------------

  /// Executa uma ação controlando loading/success/error. Ignora chamadas
  /// repetidas enquanto outra ação está em andamento (duplo toque).
  Future<bool> _run(Future<void> Function() action) async {
    if (isLoading) return false;
    _status = LoadStatus.loading;
    _errorMessage = null;
    _errorCode = null;
    notifyListeners();
    try {
      await action();
      _status = LoadStatus.success;
      notifyListeners();
      return true;
    } catch (e) {
      _status = LoadStatus.error;
      _errorMessage = messageFor(e);
      _errorCode = e is ApiException ? e.code : null;
      notifyListeners();
      return false;
    }
  }

  Future<void> _applySession(AuthSession session) async {
    _usuario = session.usuario;
    _fazenda = session.fazenda;
    _authenticated = true;
    _farmId = _farmIdFromToken(await _repo.readAccessToken());
  }

  void _handleSessionExpired() {
    _resetSession();
    notifyListeners();
  }

  void _resetSession() {
    _sessionGen++;
    _authenticated = false;
    _farmId = null;
    _usuario = null;
    _fazenda = null;
    _status = LoadStatus.idle;
    _errorMessage = null;
    _errorCode = null;
    _profileStatus = LoadStatus.idle;
    _profileError = null;
  }

  /// Lê a claim `Fazenda_idFazenda` do payload do JWT (sem validar a assinatura:
  /// é só para navegação; o servidor valida tudo).
  static int? _farmIdFromToken(String? token) {
    if (token == null) return null;
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final json = jsonDecode(payload);
      final farm = json is Map ? json['Fazenda_idFazenda'] : null;
      return farm is int ? farm : null;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    super.dispose();
  }
}

/// Disponibiliza o [AuthProvider] para toda a árvore de widgets.
class AuthScope extends InheritedNotifier<AuthProvider> {
  const AuthScope({
    super.key,
    required AuthProvider auth,
    required super.child,
  }) : super(notifier: auth);

  /// Lê e reconstrói o widget quando o estado de autenticação mudar.
  static AuthProvider of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope não encontrado. Envolva o app com AuthScope.');
    return scope!.notifier!;
  }

  /// Lê sem se inscrever (use em callbacks e no `initState`).
  static AuthProvider read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope não encontrado. Envolva o app com AuthScope.');
    return scope!.notifier!;
  }
}
