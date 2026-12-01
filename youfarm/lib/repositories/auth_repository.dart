import '../core/network/api_exception.dart';
import '../core/storage/secure_storage.dart';
import '../models/fazenda.dart';
import '../models/usuario.dart';
import 'base_repository.dart';

/// Resultado de login/cadastro: quem é o usuário e a qual fazenda pertence.
class AuthSession {
  const AuthSession({required this.usuario, this.fazenda});

  final Usuario usuario;

  /// `null` se o usuário ainda não criou nem entrou em uma fazenda.
  final Fazenda? fazenda;
}

/// Autenticação, perfil e fazenda do usuário logado.
///
/// Este repositório também cuida dos tokens: ao logar, cadastrar ou criar
/// fazenda ele grava o novo par de tokens no [SecureStorage]; ao sair, apaga.
class AuthRepository extends BaseRepository {
  AuthRepository(super.api);

  static const Map<String, String> _fieldLabels = {
    'nome': 'Nome',
    'email': 'E-mail',
    'senha': 'Senha',
    'telefone': 'Telefone',
    'funcao': 'Função',
    'datanasc': 'Data de nascimento',
    'foto_url': 'Foto',
    'codigo_convite': 'Código de convite',
    'fazenda.nome': 'Nome da fazenda',
    'fazenda.endereco': 'Endereço',
    'fazenda.tamanho': 'Tamanho',
    'endereco': 'Endereço',
    'tamanho': 'Tamanho',
  };

  static const String _tooManyAttempts =
      'Muitas tentativas de acesso. Aguarde alguns minutos e tente novamente.';

  SecureStorage get _storage => api.storage;

  /// Emite quando a sessão acaba (o servidor recusou o refresh token).
  Stream<void> get sessionExpired => api.sessionExpired;

  /// Existe uma sessão salva neste aparelho (não consulta a rede).
  Future<bool> hasSession() => _storage.hasSession();

  /// Access token atual (JWT), se houver.
  Future<String?> readAccessToken() => _storage.readAccessToken();

  /// Entra com e-mail e senha e guarda os tokens.
  Future<AuthSession> login({required String email, required String senha}) {
    return guard(
      () async {
        final res = await api.post(
          '/auth/login',
          data: <String, dynamic>{'email': email.trim(), 'senha': senha},
        );
        return _startSession(bodyMap(res));
      },
      byCode: const {'INVALID_CREDENTIALS': 'E-mail ou senha incorretos.'},
      byStatus: const {429: _tooManyAttempts},
      fieldLabels: _fieldLabels,
    );
  }

  /// Cria a conta e guarda os tokens.
  ///
  /// - [novaFazenda]: cria uma fazenda nova e vincula o usuário a ela.
  /// - [codigoConvite]: entra numa fazenda existente.
  /// - nenhum dos dois: conta sem fazenda (cadastre uma em /farm-select).
  Future<AuthSession> register({
    required String nome,
    required String email,
    required String senha,
    String? telefone,
    String? funcao,
    String? codigoConvite,
    Fazenda? novaFazenda,
  }) {
    return guard(
      () async {
        if (novaFazenda != null && _has(codigoConvite)) {
          throw invalid('Informe uma nova fazenda ou um código de convite, não os dois.');
        }
        final res = await api.post(
          '/auth/register',
          data: <String, dynamic>{
            'nome': nome.trim(),
            'email': email.trim(),
            'senha': senha,
            if (_has(telefone)) 'telefone': telefone!.trim(),
            if (_has(funcao)) 'funcao': funcao!.trim(),
            if (_has(codigoConvite)) 'codigo_convite': codigoConvite!.trim(),
            if (novaFazenda != null)
              'fazenda': <String, dynamic>{
                'nome': novaFazenda.nome.trim(),
                if (_has(novaFazenda.endereco)) 'endereco': novaFazenda.endereco!.trim(),
                if (novaFazenda.tamanho != null) 'tamanho': novaFazenda.tamanho,
              },
          },
        );
        return _startSession(bodyMap(res));
      },
      byCode: const {
        'EMAIL_IN_USE': 'Este e-mail já está cadastrado. Entre na sua conta ou use outro e-mail.',
        'INVALID_INVITE': 'Código de convite inválido, expirado ou já utilizado.',
      },
      byStatus: const {429: _tooManyAttempts},
      fieldLabels: _fieldLabels,
    );
  }

  /// Encerra a sessão. O logout local SEMPRE acontece, mesmo sem internet.
  Future<void> logout() async {
    final refresh = await _storage.readRefreshToken();
    if (refresh != null && refresh.isNotEmpty) {
      try {
        await api.post('/auth/logout', data: <String, dynamic>{'refresh_token': refresh});
      } on ApiException {
        // Sem rede ou servidor fora do ar: o aparelho é deslogado do mesmo jeito.
      }
    }
    await _storage.clear();
  }

  /// Usuário logado (GET /usuarios/me).
  Future<Usuario> getCurrentUser() {
    return guard(() async {
      final res = await api.get('/usuarios/me');
      return Usuario.fromJson(objectData(res));
    });
  }

  /// Fazenda do usuário logado, ou `null` se ele ainda não tem uma.
  Future<Fazenda?> getCurrentFazenda() {
    return guard(() async {
      final res = await api.get('/fazenda');
      final data = bodyMap(res)['data'];
      return data is Map ? Fazenda.fromJson(asMap(data)) : null;
    });
  }

  /// Atualiza os dados do perfil (nome, telefone e, opcionalmente, função).
  Future<Usuario> atualizarPerfil({
    required String nome,
    String? telefone,
    String? funcao,
  }) {
    return guard(
      () async {
        if (nome.trim().isEmpty) throw invalid('Informe seu nome.');
        final res = await api.put(
          '/usuarios/me',
          data: <String, dynamic>{
            'nome': nome.trim(),
            'telefone': (telefone ?? '').trim(),
            if (funcao != null) 'funcao': funcao.trim(),
          },
        );
        return Usuario.fromJson(objectData(res));
      },
      fieldLabels: _fieldLabels,
    );
  }

  /// Lê a resposta de login/cadastro e só então grava os tokens
  /// (se algo estiver malformado, nada é salvo pela metade).
  Future<AuthSession> _startSession(Map<String, dynamic> body) async {
    final access = body['token'];
    final refresh = body['refresh_token'];
    if (access is! String || refresh is! String) {
      throw const FormatException('Resposta sem tokens');
    }
    final usuario = Usuario.fromJson(asMap(body['usuario']));
    final fazendaRaw = body['fazenda'];
    final fazenda = fazendaRaw is Map ? Fazenda.fromJson(asMap(fazendaRaw)) : null;

    await _storage.saveTokens(accessToken: access, refreshToken: refresh);
    await _storage.saveActiveFarmId(usuario.fazendaIdFazenda);
    return AuthSession(usuario: usuario, fazenda: fazenda);
  }

  static bool _has(String? value) => value != null && value.trim().isNotEmpty;
}
