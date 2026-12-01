import '../core/utils/format_utils.dart';
import 'financeiro.dart';

/// Qual visão financeira está sendo exibida.
enum FinanceMode { lucros, gastos }

/// Números prontos para a tela de Lucros/Gastos, calculados a partir dos
/// lançamentos: série dos 6 últimos meses (gráfico de linhas), totais do mês,
/// variação sobre o mês anterior, categorias (gráfico de rosca) e a lista do mês.
///
/// - Modo `lucros`: a série é receita menos despesa de cada mês; a lista e as
///   categorias mostram as receitas do mês.
/// - Modo `gastos`: a série é a despesa de cada mês; a lista e as categorias
///   mostram as despesas do mês.
class FinanceSummary {
  final List<double> serie; // 6 valores, do mais antigo ao mais recente
  final List<String> labels;
  final double receitaMes;
  final double despesaMes;
  final Map<String, double> porCategoria;
  final List<Financeiro> itens;

  const FinanceSummary({
    required this.serie,
    required this.labels,
    required this.receitaMes,
    required this.despesaMes,
    required this.porCategoria,
    required this.itens,
  });

  /// Receita menos despesa do mês de referência.
  double get lucroMes => receitaMes - despesaMes;

  /// Valor do mês de referência na série (lucro ou gasto, conforme o modo).
  double get atual => serie.last;
  double get anterior => serie[serie.length - 2];

  /// Variação % sobre o mês anterior (`null` se o anterior for zero).
  double? get variacao =>
      anterior == 0 ? null : (atual - anterior) / anterior.abs() * 100;

  factory FinanceSummary.compute(
      List<Financeiro> all, FinanceMode mode, DateTime ref) {
    int key(DateTime d) => d.year * 12 + d.month;
    double soma(TipoFinanceiro t, int k) => all
        .where((f) => f.tipo == t && key(f.data) == k)
        .fold(0.0, (s, f) => s + f.valor);

    final serie = <double>[];
    final labels = <String>[];
    for (var i = 5; i >= 0; i--) {
      final m = DateTime(ref.year, ref.month - i, 1);
      final r = soma(TipoFinanceiro.receita, key(m));
      final d = soma(TipoFinanceiro.despesa, key(m));
      serie.add(mode == FinanceMode.lucros ? r - d : d);
      labels.add(FormatUtils.mesesAbreviados[m.month - 1]);
    }

    final kAtual = key(ref);
    final tipoLista = mode == FinanceMode.lucros
        ? TipoFinanceiro.receita
        : TipoFinanceiro.despesa;
    final itens = all
        .where((f) => f.tipo == tipoLista && key(f.data) == kAtual)
        .toList()
      ..sort((a, b) => b.data.compareTo(a.data));

    final porCategoria = <String, double>{};
    for (final f in itens) {
      final c = (f.categoria ?? '').isEmpty ? 'Outros' : f.categoria!;
      porCategoria[c] = (porCategoria[c] ?? 0) + f.valor;
    }

    return FinanceSummary(
      serie: serie,
      labels: labels,
      receitaMes: soma(TipoFinanceiro.receita, kAtual),
      despesaMes: soma(TipoFinanceiro.despesa, kAtual),
      porCategoria: porCategoria,
      itens: itens,
    );
  }
}
