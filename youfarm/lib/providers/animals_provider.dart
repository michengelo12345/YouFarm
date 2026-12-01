import '../models/animais.dart';
import '../models/vacinacao_item.dart';
import '../repositories/animais_repository.dart';
import '../repositories/vacinacao_repository.dart';
import 'auth_provider.dart';
import 'base_provider.dart';
import 'load_status.dart';

/// Estado dos animais da fazenda: lista, filtros por espécie/status, carregamento
/// e salvamento.
///
/// - **Carregamento** ([status], [isLoading], [errorMessage]): a lista inteira é
///   buscada uma vez e fica em memória. Depois disso, os filtros trabalham sobre
///   ela, sem rede e com resposta instantânea. Se uma atualização falhar, a lista
///   anterior é mantida ([temDados]) e [status] vira `error`, para a tela exibir
///   um aviso sem perder o conteúdo.
/// - **Salvamento** ([isSaving], [saveError]): vale para salvar e excluir. Os
///   métodos retornam `true`/`false` e não lançam.
/// - Ao sair da conta, tudo é limpo: os dados de um usuário nunca aparecem para o
///   próximo.
class AnimalsProvider extends BaseProvider {
  AnimalsProvider({
    required AnimaisRepository repository,
    required VacinacaoRepository vacinacaoRepository,
    required AuthProvider auth,
  })  : _repo = repository,
        _vacRepo = vacinacaoRepository,
        _auth = auth {
    _farmSnapshot = _auth.isAuthenticated ? _auth.farmId : null;
    _auth.addListener(_onAuthChanged);
  }

  final AnimaisRepository _repo;
  final VacinacaoRepository _vacRepo;
  final AuthProvider _auth;

  List<Animais> _todos = const [];
  LoadStatus _status = LoadStatus.idle;
  String? _errorMessage;
  bool _isSaving = false;
  String? _saveError;
  String? _especieFiltro;
  StatusAnimal? _statusFiltro;
  int _generation = 0; // descarta respostas de requisições antigas
  int? _farmSnapshot; // fazenda para a qual o cache vale

  // ------------------------------ Dados ------------------------------

  /// Todos os animais carregados, sem filtro.
  List<Animais> get todos => _todos;

  /// Animais que atendem aos filtros atuais.
  List<Animais> get animais {
    if (!temFiltro) return _todos;
    return List.unmodifiable(_todos.where((a) {
      if (_especieFiltro != null && a.especie != _especieFiltro) return false;
      if (_statusFiltro != null && a.status != _statusFiltro) return false;
      return true;
    }));
  }

  /// Animais filtrados, agrupados por espécie (espécies em ordem alfabética).
  Map<String, List<Animais>> get grupos {
    final porEspecie = <String, List<Animais>>{};
    for (final a in animais) {
      porEspecie.putIfAbsent(a.especie, () => []).add(a);
    }
    final ordenadas = porEspecie.keys.toList()..sort();
    return {for (final e in ordenadas) e: porEspecie[e]!};
  }

  /// Espécies existentes (para os botões de filtro), em ordem alfabética.
  List<String> get especies {
    final set = _todos.map((a) => a.especie).toSet().toList()..sort();
    return set;
  }

  /// Quantos animais há em cada status (considerando todos, sem filtro).
  Map<StatusAnimal, int> get contagemPorStatus {
    final contagem = <StatusAnimal, int>{};
    for (final a in _todos) {
      contagem[a.status] = (contagem[a.status] ?? 0) + 1;
    }
    return contagem;
  }

  int get total => _todos.length;
  int get totalFiltrado => animais.length;
  bool get temDados => _todos.isNotEmpty;

  /// Animal da lista carregada, ou `null` se não existir (ou ainda não carregou).
  Animais? porId(int id) {
    for (final a in _todos) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Animais que ainda fazem parte do rebanho (não vendidos nem falecidos).
  int get totalAtivos => _todos
      .where((a) => a.status != StatusAnimal.vendido && a.status != StatusAnimal.falecido)
      .length;

  /// Animais doentes ou em tratamento.
  List<Animais> get precisamAtencao => List.unmodifiable(
        _todos.where((a) => a.status == StatusAnimal.doente || a.status == StatusAnimal.emTratamento),
      );

  // ------------------------------ Filtros ------------------------------

  String? get especieFiltro => _especieFiltro;
  StatusAnimal? get statusFiltro => _statusFiltro;
  bool get temFiltro => _especieFiltro != null || _statusFiltro != null;

  /// `null` mostra todas as espécies.
  void selecionarEspecie(String? especie) {
    if (_especieFiltro == especie) return;
    _especieFiltro = especie;
    notifyListeners();
  }

  /// `null` mostra todos os status.
  void selecionarStatus(StatusAnimal? status) {
    if (_statusFiltro == status) return;
    _statusFiltro = status;
    notifyListeners();
  }

  void limparFiltros() {
    if (!temFiltro) return;
    _especieFiltro = null;
    _statusFiltro = null;
    notifyListeners();
  }

  // ------------------------------ Carregamento ------------------------------

  LoadStatus get status => _status;
  bool get isLoading => _status == LoadStatus.loading;
  bool get hasError => _status == LoadStatus.error;
  String? get errorMessage => _errorMessage;

  /// Carregou e a fazenda não tem nenhum animal.
  bool get isEmpty => _status == LoadStatus.success && _todos.isEmpty;

  /// Busca a lista no servidor. Sem [forcar], reaproveita a lista já carregada.
  Future<void> carregar({bool forcar = false}) async {
    if (_status == LoadStatus.loading) return;
    if (_status == LoadStatus.success && !forcar) return;

    final gen = _generation;
    _status = LoadStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final lista = await _repo.listarTodosAnimais();
      if (gen != _generation) return; // saiu da conta durante a requisição
      _todos = _ordenar(lista);
      _normalizarFiltros();
      _status = LoadStatus.success;
    } catch (e) {
      if (gen != _generation) return;
      _errorMessage = messageFor(e);
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  /// Recarrega do servidor (puxar para atualizar / tentar novamente).
  Future<void> recarregar() => carregar(forcar: true);

  // ------------------------------ Salvamento ------------------------------

  bool get isSaving => _isSaving;

  /// Mensagem da última tentativa de salvar/excluir que falhou (ou `null`).
  String? get saveError => _saveError;

  /// Apaga a mensagem do último erro de salvar/excluir (ex.: ao abrir ou cancelar
  /// uma edição). Só notifica se havia mensagem.
  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

  /// Cria (id nulo) ou atualiza um animal. A lista local é atualizada na hora.
  Future<bool> salvarAnimal(Animais animal) async {
    if (_isSaving) return false;
    final gen = _generation;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      final salvo = await _repo.salvarAnimal(animal);
      if (gen != _generation) return false;
      final lista = [..._todos];
      final i = lista.indexWhere((a) => a.id != null && a.id == salvo.id);
      if (i >= 0) {
        lista[i] = salvo;
      } else {
        lista.add(salvo);
      }
      _todos = _ordenar(lista);
      _normalizarFiltros();
      _isSaving = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (gen != _generation) return false;
      _saveError = messageFor(e);
      _isSaving = false;
      notifyListeners();
      return false;
    }
  }

  /// Exclui o animal no servidor e o remove da lista local.
  Future<bool> excluirAnimal(int id) async {
    if (_isSaving) return false;
    final gen = _generation;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      await _repo.excluirAnimal(id);
      if (gen != _generation) return false;
      _todos = List.unmodifiable(_todos.where((a) => a.id != id));
      _vacinacoes.remove(id);
      _proximas = List.unmodifiable(_proximas.where((v) => v.registro.animaisId != id));
      _normalizarFiltros();
      _isSaving = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (gen != _generation) return false;
      _saveError = messageFor(e);
      _isSaving = false;
      notifyListeners();
      return false;
    }
  }

  /// Apaga todos os dados em memória (logout, sessão expirada).
  void reset() {
    _generation++;
    _todos = const [];
    _vacinacoes.clear();
    _proximas = const [];
    _proximasStatus = LoadStatus.idle;
    _proximasError = null;
    _status = LoadStatus.idle;
    _errorMessage = null;
    _isSaving = false;
    _saveError = null;
    _especieFiltro = null;
    _statusFiltro = null;
    notifyListeners();
  }

  // ------------------------------ Vacinações ------------------------------

  final Map<int, _VacinacaoEstado> _vacinacoes = {};
  List<VacinacaoItem> _proximas = const [];
  LoadStatus _proximasStatus = LoadStatus.idle;
  String? _proximasError;

  /// Estado do carregamento da carteira de vacinação do animal [animalId].
  LoadStatus vacinacaoStatus(int animalId) => _vacinacoes[animalId]?.status ?? LoadStatus.idle;

  /// Carteira de vacinação do animal, da aplicação mais recente à mais antiga.
  List<VacinacaoItem> vacinacoesDe(int animalId) => _vacinacoes[animalId]?.itens ?? const [];

  String? vacinacaoError(int animalId) => _vacinacoes[animalId]?.erro;

  /// Busca a carteira de vacinação do animal. Sem [forcar], reaproveita a carregada.
  /// Se uma atualização falhar, os registros anteriores são mantidos.
  Future<void> carregarVacinacoes(int animalId, {bool forcar = false}) async {
    final atual = _vacinacoes[animalId];
    if (atual?.status == LoadStatus.loading) return;
    if (atual?.status == LoadStatus.success && !forcar) return;

    final gen = _generation;
    final anteriores = atual?.itens ?? const <VacinacaoItem>[];
    _vacinacoes[animalId] = _VacinacaoEstado(status: LoadStatus.loading, itens: anteriores);
    notifyListeners();

    try {
      final itens = await _vacRepo.listarVacinasPorAnimal(animalId);
      if (gen != _generation) return;
      _vacinacoes[animalId] = _VacinacaoEstado(
        status: LoadStatus.success,
        itens: List.unmodifiable(itens),
      );
    } catch (e) {
      if (gen != _generation) return;
      _vacinacoes[animalId] = _VacinacaoEstado(
        status: LoadStatus.error,
        itens: anteriores,
        erro: messageFor(e),
      );
    }
    notifyListeners();
  }

  /// Doses atrasadas e a vencer em até 30 dias (alimenta os alertas da Home).
  List<VacinacaoItem> get vacinacoesProximas => _proximas;

  List<VacinacaoItem> get vacinacoesAtrasadas =>
      List.unmodifiable(_proximas.where((v) => v.registro.doseAtrasada));

  List<VacinacaoItem> get vacinacoesAVencer =>
      List.unmodifiable(_proximas.where((v) => !v.registro.doseAtrasada));

  LoadStatus get proximasStatus => _proximasStatus;
  bool get proximasHasError => _proximasStatus == LoadStatus.error;
  String? get proximasError => _proximasError;

  Future<void> carregarProximasVacinacoes({bool forcar = false}) async {
    if (_proximasStatus == LoadStatus.loading) return;
    if (_proximasStatus == LoadStatus.success && !forcar) return;

    final gen = _generation;
    _proximasStatus = LoadStatus.loading;
    _proximasError = null;
    notifyListeners();

    try {
      final itens = await _vacRepo.listarProximasDoses();
      if (gen != _generation) return;
      _proximas = List.unmodifiable(itens);
      _proximasStatus = LoadStatus.success;
    } catch (e) {
      if (gen != _generation) return;
      _proximasError = messageFor(e);
      _proximasStatus = LoadStatus.error;
    }
    notifyListeners();
  }

  // ------------------------------ Internos ------------------------------

  /// Limpa o cache ao sair da conta E ao trocar de fazenda: os dados de uma
  /// fazenda nunca podem aparecer enquanto outra está ativa.
  void _onAuthChanged() {
    final farm = _auth.isAuthenticated ? _auth.farmId : null;
    if (farm == _farmSnapshot) return;
    _farmSnapshot = farm;
    final temEstado = _status != LoadStatus.idle || _todos.isNotEmpty || _isSaving;
    if (temEstado) reset();
  }

  /// Se a espécie filtrada deixou de existir (ex.: o último animal dela foi
  /// excluído), remove o filtro para a tela não ficar vazia sem explicação.
  void _normalizarFiltros() {
    final filtro = _especieFiltro;
    if (filtro != null && !_todos.any((a) => a.especie == filtro)) {
      _especieFiltro = null;
    }
  }

  List<Animais> _ordenar(List<Animais> lista) {
    final copia = [...lista];
    copia.sort((a, b) {
      final porNome = a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
      return porNome != 0 ? porNome : (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return List.unmodifiable(copia);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}

/// Carteira de vacinação de um animal: estado, registros e erro da última tentativa.
class _VacinacaoEstado {
  const _VacinacaoEstado({required this.status, required this.itens, this.erro});

  final LoadStatus status;
  final List<VacinacaoItem> itens;
  final String? erro;
}
