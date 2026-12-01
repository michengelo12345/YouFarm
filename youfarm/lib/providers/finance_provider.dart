import '../models/finance_summary.dart';
import '../models/financeiro.dart';
import '../repositories/financeiro_repository.dart';
import 'auth_provider.dart';
import 'base_provider.dart';
import 'load_status.dart';

/// Estado financeiro da fazenda: lançamentos (receitas e despesas), totais do
/// mês e dados dos gráficos.
///
/// Mantém os lançamentos dos **6 meses** que terminam no mês de referência
/// ([mes]). A cada mudança (carregar, adicionar, trocar de mês) os resumos de
/// [FinanceMode.lucros] e [FinanceMode.gastos] são recalculados e os ouvintes
/// notificados, então os gráficos se atualizam sozinhos.
///
/// - **Carregamento** ([status], [isLoading], [errorMessage]): se uma atualização
///   falhar, os lançamentos anteriores são mantidos ([temDados]).
/// - **Salvamento** ([isSaving], [saveError]): [adicionarLancamento] retorna
///   `true`/`false` e não lança.
/// - Ao sair da conta, tudo é limpo.
class FinanceProvider extends BaseProvider {
  FinanceProvider({
    required FinanceiroRepository repository,
    required AuthProvider auth,
    DateTime Function()? clock,
  })  : _repo = repository,
        _auth = auth,
        _clock = clock ?? DateTime.now {
    _mes = _primeiroDia(_clock());
    _recalcular();
    _farmSnapshot = _auth.isAuthenticated ? _auth.farmId : null;
    _auth.addListener(_onAuthChanged);
  }

  final FinanceiroRepository _repo;
  final AuthProvider _auth;
  final DateTime Function() _clock;

  late DateTime _mes;
  late FinanceSummary _resumoLucros;
  late FinanceSummary _resumoGastos;
  List<Financeiro> _lancamentos = const [];
  LoadStatus _status = LoadStatus.idle;
  String? _errorMessage;
  bool _isSaving = false;
  String? _saveError;
  int _generation = 0; // descarta respostas de requisições antigas
  int? _farmSnapshot; // fazenda para a qual o cache vale

  // ------------------------------ Dados ------------------------------

  /// Mês de referência ("este mês" nos totais): sempre o dia 1.
  DateTime get mes => _mes;

  /// O mês de referência é o mês atual.
  bool get ehMesAtual => _mes == _primeiroDia(_clock());

  /// Lançamentos da janela de 6 meses, do mais recente para o mais antigo.
  List<Financeiro> get lancamentos => _lancamentos;

  bool get temDados => _lancamentos.isNotEmpty;

  /// Resumo (série, totais, categorias e lista do mês) para a visão pedida.
  FinanceSummary resumoPara(FinanceMode modo) {
    return modo == FinanceMode.lucros ? _resumoLucros : _resumoGastos;
  }

  FinanceSummary get resumoLucros => _resumoLucros;
  FinanceSummary get resumoGastos => _resumoGastos;

  // ------------------------------ Totais do mês ------------------------------

  double get receitaMes => _resumoLucros.receitaMes;
  double get despesaMes => _resumoLucros.despesaMes;
  double get lucroMes => _resumoLucros.lucroMes;

  /// Variação % do lucro sobre o mês anterior (`null` sem base de comparação).
  double? get variacaoLucro => _resumoLucros.variacao;

  /// Variação % dos gastos sobre o mês anterior (`null` sem base de comparação).
  double? get variacaoGastos => _resumoGastos.variacao;

  // ------------------------------ Carregamento ------------------------------

  LoadStatus get status => _status;
  bool get isLoading => _status == LoadStatus.loading;
  bool get hasError => _status == LoadStatus.error;
  String? get errorMessage => _errorMessage;

  /// Busca os lançamentos no servidor. Sem [forcar], reaproveita os já carregados.
  Future<void> carregar({bool forcar = false}) async {
    if (_status == LoadStatus.loading) return;
    if (_status == LoadStatus.success && !forcar) return;

    final gen = _generation;
    _status = LoadStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final lista = await _repo.listarTodosLancamentos(de: _inicioJanela, ate: _fimJanela);
      if (gen != _generation) return; // saiu da conta ou trocou de mês
      _lancamentos = _ordenar(lista);
      _recalcular();
      _status = LoadStatus.success;
    } catch (e) {
      if (gen != _generation) return;
      _errorMessage = messageFor(e);
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  /// Recarrega do servidor.
  Future<void> recarregar() => carregar(forcar: true);

  /// Muda o mês de referência e recarrega a janela de 6 meses.
  /// Não passa do mês atual.
  Future<void> selecionarMes(DateTime mes) {
    final atual = _primeiroDia(_clock());
    var novo = _primeiroDia(mes);
    if (novo.isAfter(atual)) novo = atual;
    if (novo == _mes) return Future.value();

    _generation++; // invalida a requisição do mês anterior que ainda esteja em voo
    _mes = novo;
    _lancamentos = const [];
    _status = LoadStatus.idle;
    _errorMessage = null;
    _recalcular();
    notifyListeners();
    return carregar(forcar: true);
  }

  Future<void> mesAnterior() => selecionarMes(DateTime(_mes.year, _mes.month - 1, 1));
  Future<void> proximoMes() => selecionarMes(DateTime(_mes.year, _mes.month + 1, 1));

  // ------------------------------ Salvamento ------------------------------

  bool get isSaving => _isSaving;

  /// Mensagem da última tentativa de salvar que falhou (ou `null`).
  String? get saveError => _saveError;

  /// Registra uma receita ou despesa. Em caso de sucesso o lançamento entra na
  /// lista (se estiver dentro da janela), os totais e os gráficos são
  /// recalculados e a interface é notificada.
  Future<bool> adicionarLancamento(Financeiro lancamento) async {
    if (_isSaving) return false;
    final gen = _generation;
    _isSaving = true;
    _saveError = null;
    notifyListeners();

    try {
      final salvo = await _repo.adicionarLancamento(lancamento);
      if (gen != _generation) return false;
      if (!salvo.data.isBefore(_inicioJanela) && !salvo.data.isAfter(_fimJanela)) {
        _lancamentos = _ordenar([..._lancamentos, salvo]);
        _recalcular();
      }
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
    _lancamentos = const [];
    _mes = _primeiroDia(_clock());
    _status = LoadStatus.idle;
    _errorMessage = null;
    _isSaving = false;
    _saveError = null;
    _recalcular();
    notifyListeners();
  }

  // ------------------------------ Internos ------------------------------

  /// Primeiro dia do mês mais antigo da janela (5 meses antes do mês de referência).
  DateTime get _inicioJanela => DateTime(_mes.year, _mes.month - 5, 1);

  /// Último dia do mês de referência.
  DateTime get _fimJanela => DateTime(_mes.year, _mes.month + 1, 0);

  static DateTime _primeiroDia(DateTime d) => DateTime(d.year, d.month, 1);

  void _recalcular() {
    _resumoLucros = FinanceSummary.compute(_lancamentos, FinanceMode.lucros, _mes);
    _resumoGastos = FinanceSummary.compute(_lancamentos, FinanceMode.gastos, _mes);
  }

  List<Financeiro> _ordenar(List<Financeiro> lista) {
    final copia = [...lista];
    copia.sort((a, b) {
      final porData = b.data.compareTo(a.data);
      return porData != 0 ? porData : (b.idFinanceiro ?? 0).compareTo(a.idFinanceiro ?? 0);
    });
    return List.unmodifiable(copia);
  }

  /// Limpa o cache ao sair da conta E ao trocar de fazenda: os dados de uma
  /// fazenda nunca podem aparecer enquanto outra está ativa.
  void _onAuthChanged() {
    final farm = _auth.isAuthenticated ? _auth.farmId : null;
    if (farm == _farmSnapshot) return;
    _farmSnapshot = farm;
    final temEstado = _status != LoadStatus.idle || _lancamentos.isNotEmpty || _isSaving;
    if (temEstado) reset();
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }
}
