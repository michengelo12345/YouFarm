import '../models/fazenda.dart';
import '../repositories/fazenda_repository.dart';
import 'auth_provider.dart';
import 'base_provider.dart';
import 'load_status.dart';

/// Fazendas do usuário e escolha da fazenda ativa.
///
/// - **Lista** ([fazendas], [status], [errorMessage]): carregada do servidor.
///   Se uma atualização falhar, a lista anterior é mantida ([temDados]).
/// - **Fazenda ativa** ([activeFarmId]): a escolha é gravada no armazenamento
///   seguro (junto do novo token) e o [AuthProvider] é avisado, então o router e
///   os providers de dados (animais, finanças) reagem à troca e limpam o cache.
/// - **Ações** ([isSaving], [switchingId], [actionError]): [selecionar] e
///   [cadastrar] retornam `true`/`false` e não lançam.
/// - Ao sair da conta, tudo é limpo.
class FarmProvider extends BaseProvider {
  FarmProvider({
    required FazendaRepository repository,
    required AuthProvider auth,
  })  : _repo = repository,
        _auth = auth {
    _auth.addListener(_onAuthChanged);
  }

  final FazendaRepository _repo;
  final AuthProvider _auth;

  List<Fazenda> _fazendas = const [];
  LoadStatus _status = LoadStatus.idle;
  String? _errorMessage;
  int? _activeFarmId;
  bool _isSaving = false;
  int? _switchingId;
  String? _actionError;
  int _generation = 0; // descarta respostas de requisições antigas

  // ------------------------------ Lista ------------------------------

  List<Fazenda> get fazendas => _fazendas;
  bool get temDados => _fazendas.isNotEmpty;

  /// Carregou e o usuário não tem nenhuma fazenda.
  bool get isEmpty => _status == LoadStatus.success && _fazendas.isEmpty;

  LoadStatus get status => _status;
  bool get isLoading => _status == LoadStatus.loading;
  bool get hasError => _status == LoadStatus.error;
  String? get errorMessage => _errorMessage;

  // ------------------------------ Fazenda ativa ------------------------------

  /// Id da fazenda ativa. Antes da lista chegar usa a claim do token, que já
  /// reflete a escolha atual.
  int? get activeFarmId => _activeFarmId ?? _auth.farmId;

  /// Fazenda ativa, se estiver na lista carregada.
  Fazenda? get activeFarm {
    final id = activeFarmId;
    if (id == null) return null;
    for (final f in _fazendas) {
      if (f.idFazenda == id) return f;
    }
    return null;
  }

  bool isActive(Fazenda fazenda) => fazenda.idFazenda != null && fazenda.idFazenda == activeFarmId;

  // ------------------------------ Ações ------------------------------

  /// Cadastrando uma fazenda ou trocando a ativa.
  bool get isSaving => _isSaving;

  /// Id da fazenda que está sendo ativada agora (para o card mostrar o indicador).
  int? get switchingId => _switchingId;

  bool get isBusy => _isSaving || _switchingId != null;

  /// Mensagem da última ação que falhou (ou `null`).
  String? get actionError => _actionError;

  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    notifyListeners();
  }

  // ------------------------------ Carregamento ------------------------------

  /// Busca as fazendas no servidor. Sem [forcar], reaproveita a lista já carregada.
  Future<void> carregar({bool forcar = false}) async {
    if (_status == LoadStatus.loading) return;
    if (_status == LoadStatus.success && !forcar) return;

    final gen = _generation;
    _status = LoadStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      // Mostra de imediato a escolha guardada neste aparelho, enquanto a lista chega.
      _activeFarmId ??= await _repo.lerFazendaAtivaSalva();
      final resultado = await _repo.listarFazendas();
      if (gen != _generation) return; // saiu da conta durante a requisição

      _fazendas = List.unmodifiable(resultado.fazendas);
      _activeFarmId = resultado.ativaId; // o servidor é a fonte de verdade
      await _repo.salvarFazendaAtiva(_activeFarmId);
      _status = LoadStatus.success;
    } catch (e) {
      if (gen != _generation) return;
      _errorMessage = messageFor(e);
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> recarregar() => carregar(forcar: true);

  // ------------------------------ Escolher e cadastrar ------------------------------

  /// Torna [fazenda] a ativa. A escolha é gravada no armazenamento seguro, o
  /// [AuthProvider] é atualizado e o router/providers reagem.
  Future<bool> selecionar(Fazenda fazenda) async {
    final id = fazenda.idFazenda;
    if (id == null || isBusy) return false;
    if (id == activeFarmId && id == _auth.farmId) return true; // já é a ativa

    final gen = _generation;
    _switchingId = id;
    _actionError = null;
    notifyListeners();

    try {
      final ativa = await _repo.ativarFazenda(id);
      if (gen != _generation) return false;
      _activeFarmId = id;
      await _auth.syncFarm(fazenda: ativa);
      _switchingId = null;
      notifyListeners();
      return true;
    } catch (e) {
      if (gen != _generation) return false;
      _actionError = messageFor(e);
      _switchingId = null;
      notifyListeners();
      return false;
    }
  }

  /// Cadastra uma fazenda nova, que passa a ser a ativa.
  Future<bool> cadastrar({required String nome, String? endereco, double? tamanho}) async {
    if (isBusy) return false;

    final gen = _generation;
    _isSaving = true;
    _actionError = null;
    notifyListeners();

    try {
      final nova = await _repo.cadastrarFazenda(nome: nome, endereco: endereco, tamanho: tamanho);
      if (gen != _generation) return false;
      _activeFarmId = nova.idFazenda;
      // Só atualiza a lista local se ela já estava completa; senão a próxima
      // visita à tela a carrega inteira.
      if (_status == LoadStatus.success) {
        _fazendas = _ordenar([..._fazendas, nova]);
      }
      await _auth.syncFarm(fazenda: nova);
      _isSaving = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (gen != _generation) return false;
      _actionError = messageFor(e);
      _isSaving = false;
      notifyListeners();
      return false;
    }
  }

  /// Apaga todos os dados em memória (logout, sessão expirada).
  void reset() {
    _generation++;
    _fazendas = const [];
    _status = LoadStatus.idle;
    _errorMessage = null;
    _activeFarmId = null;
    _isSaving = false;
    _switchingId = null;
    _actionError = null;
    notifyListeners();
  }

  // ------------------------------ Internos ------------------------------

  void _onAuthChanged() {
    final temEstado = _status != LoadStatus.idle || _fazendas.isNotEmpty || isBusy;
    if (!_auth.isAuthenticated && temEstado) reset();
  }

  List<Fazenda> _ordenar(List<Fazenda> lista) {
    final copia = [...lista];
    copia.sort((a, b) {
      final porNome = a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
      return porNome != 0 ? porNome : (a.idFazenda ?? 0).compareTo(b.idFazenda ?? 0);
    });
    return List.unmodifiable(copia);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
