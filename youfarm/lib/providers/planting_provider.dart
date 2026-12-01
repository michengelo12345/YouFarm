import '../models/plantio.dart';
import '../repositories/plantio_repository.dart';
import 'auth_provider.dart';
import 'base_provider.dart';
import 'load_status.dart';

/// Estado dos plantios da fazenda ativa: lista, filtro por estágio, totais de
/// área, carregamento e salvamento.
///
/// - **Carregamento** ([status], [isLoading], [errorMessage]): a lista inteira é
///   buscada uma vez; os filtros trabalham sobre ela, sem rede. Se uma atualização
///   falhar, a lista anterior é mantida ([temDados]).
/// - **Salvamento** ([isSaving], [saveError]): vale para salvar e excluir. Os
///   métodos retornam `true`/`false` e não lançam.
/// - O estágio de cada plantio depende da data de hoje ([clock]).
/// - Ao sair da conta ou trocar de fazenda, tudo é limpo.
class PlantingProvider extends BaseProvider {
  PlantingProvider({
    required PlantioRepository repository,
    required AuthProvider auth,
    DateTime Function()? clock,
  })  : _repo = repository,
        _auth = auth,
        _clock = clock ?? DateTime.now {
    _farmSnapshot = _auth.isAuthenticated ? _auth.farmId : null;
    _auth.addListener(_onAuthChanged);
  }

  final PlantioRepository _repo;
  final AuthProvider _auth;
  final DateTime Function() _clock;

  List<Plantio> _todos = const [];
  LoadStatus _status = LoadStatus.idle;
  String? _errorMessage;
  bool _isSaving = false;
  String? _saveError;
  EstagioPlantio? _filtro;
  int _generation = 0; // descarta respostas de requisições antigas
  int? _farmSnapshot; // fazenda para a qual o cache vale

  // ------------------------------ Dados ------------------------------

  /// Todos os plantios carregados, sem filtro.
  List<Plantio> get todos => _todos;

  /// Plantios que atendem ao filtro de estágio.
  List<Plantio> get plantios {
    final filtro = _filtro;
    if (filtro == null) return _todos;
    final hoje = _clock();
    return List.unmodifiable(_todos.where((p) => p.estagioEm(hoje) == filtro));
  }

  int get total => _todos.length;
  bool get temDados => _todos.isNotEmpty;

  /// Soma das áreas informadas, em hectares (todos os plantios).
  double get areaTotal => _todos.fold(0.0, (soma, p) => soma + (p.area ?? 0));

  /// Plantios ainda não colhidos.
  List<Plantio> get emCultivo {
    final hoje = _clock();
    return _todos.where((p) => p.estagioEm(hoje) != EstagioPlantio.colhido).toList();
  }

  int get totalEmCultivo => emCultivo.length;

  /// Área dos plantios ainda não colhidos, em hectares.
  double get areaEmCultivo => emCultivo.fold(0.0, (soma, p) => soma + (p.area ?? 0));

  /// Quantos plantios há em cada estágio (considerando todos, sem filtro).
  Map<EstagioPlantio, int> get contagemPorEstagio {
    final hoje = _clock();
    final contagem = <EstagioPlantio, int>{};
    for (final p in _todos) {
      final e = p.estagioEm(hoje);
      contagem[e] = (contagem[e] ?? 0) + 1;
    }
    return contagem;
  }

  /// Fração (0 a 1) da área total que este plantio ocupa. `null` sem área.
  double? participacaoNaArea(Plantio plantio) {
    final area = plantio.area;
    final soma = areaTotal;
    if (area == null || soma <= 0) return null;
    return (area / soma).clamp(0.0, 1.0).toDouble();
  }

  // ------------------------------ Filtro ------------------------------

  EstagioPlantio? get filtro => _filtro;
  bool get temFiltro => _filtro != null;

  /// `null` mostra todos os estágios.
  void selecionarEstagio(EstagioPlantio? estagio) {
    if (_filtro == estagio) return;
    _filtro = estagio;
    notifyListeners();
  }

  void limparFiltro() => selecionarEstagio(null);

  // ------------------------------ Carregamento ------------------------------

  LoadStatus get status => _status;
  bool get isLoading => _status == LoadStatus.loading;
  bool get hasError => _status == LoadStatus.error;
  String? get errorMessage => _errorMessage;

  /// Carregou e a fazenda não tem nenhum plantio.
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
      final lista = await _repo.listarTodosPlantios();
      if (gen != _generation) return; // saiu da conta ou trocou de fazenda
      _todos = _ordenar(lista);
      _status = LoadStatus.success;
    } catch (e) {
      if (gen != _generation) return;
      _errorMessage = messageFor(e);
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<void> recarregar() => carregar(forcar: true);

  // ------------------------------ Salvamento ------------------------------

  bool get isSaving => _isSaving;

  /// Mensagem da última tentativa de salvar/excluir que falhou (ou `null`).
  String? get saveError => _saveError;

  void clearSaveError() {
    if (_saveError == null) return;
    _saveError = null;
    notifyListeners();
  }

  /// Cria (id nulo) ou atualiza um plantio. A lista local é atualizada na hora.
  Future<bool> salvarPlantio(Plantio plantio) async {
    if (_isSaving) return false;
    final gen = _generation;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      final salvo = await _repo.salvarPlantio(plantio);
      if (gen != _generation) return false;
      final lista = [..._todos];
      final i = lista.indexWhere((p) => p.idPlantio != null && p.idPlantio == salvo.idPlantio);
      if (i >= 0) {
        lista[i] = salvo;
      } else {
        lista.add(salvo);
      }
      _todos = _ordenar(lista);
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

  /// Exclui o plantio no servidor e o remove da lista local.
  Future<bool> excluirPlantio(int id) async {
    if (_isSaving) return false;
    final gen = _generation;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      await _repo.excluirPlantio(id);
      if (gen != _generation) return false;
      _todos = List.unmodifiable(_todos.where((p) => p.idPlantio != id));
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

  /// Apaga todos os dados em memória (logout, sessão expirada, troca de fazenda).
  void reset() {
    _generation++;
    _todos = const [];
    _status = LoadStatus.idle;
    _errorMessage = null;
    _isSaving = false;
    _saveError = null;
    _filtro = null;
    notifyListeners();
  }

  // ------------------------------ Internos ------------------------------

  /// Limpa o cache ao sair da conta E ao trocar de fazenda.
  void _onAuthChanged() {
    final farm = _auth.isAuthenticated ? _auth.farmId : null;
    if (farm == _farmSnapshot) return;
    _farmSnapshot = farm;
    final temEstado = _status != LoadStatus.idle || _todos.isNotEmpty || _isSaving;
    if (temEstado) reset();
  }

  /// Mais recentes primeiro; plantios sem data de plantio vão para o fim.
  List<Plantio> _ordenar(List<Plantio> lista) {
    final copia = [...lista];
    copia.sort((a, b) {
      final da = a.dataPlantio;
      final db = b.dataPlantio;
      if (da == null && db != null) return 1;
      if (da != null && db == null) return -1;
      final porData = (da != null && db != null) ? db.compareTo(da) : 0;
      return porData != 0 ? porData : (b.idPlantio ?? 0).compareTo(a.idPlantio ?? 0);
    });
    return List.unmodifiable(copia);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
