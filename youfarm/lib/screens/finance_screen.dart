import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/brand_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/format_utils.dart';
import '../models/finance_summary.dart';
import '../models/financeiro.dart';
import '../providers/auth_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/load_status.dart';
import '../providers/notifier_scope.dart';
import '../widgets/custom_button.dart';
import '../widgets/shimmer.dart';

/// Tela de Lucros / Gastos conectada ao [FinanceProvider].
///
/// Nada é fixo: os lançamentos vêm da API pelo provider. Estados:
/// - **carregando** (sem dados ainda): esqueleto com shimmer;
/// - **erro de rede** (sem dados): mensagem com "Tentar novamente";
/// - **erro ao atualizar** (com dados): mantém a tela e avisa numa mensagem;
/// - **vazio**: totais zerados e "Nenhum lançamento neste mês.".
///
/// Registrar uma receita ou despesa chama a API e atualiza o provider, então os
/// totais e os gráficos (aqui e na Home) se atualizam sozinhos.
class FinanceScreen extends StatefulWidget {
  const FinanceScreen({
    super.key,
    required this.mode,
    this.onSwitchMode,
    this.onOpenSettings,
  });

  final FinanceMode mode;
  final VoidCallback? onSwitchMode;
  final VoidCallback? onOpenSettings;

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  @override
  void initState() {
    super.initState();
    // Só depois do primeiro frame: o provider notifica ouvintes ao começar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _carregar();
    });
  }

  /// Atualiza ao entrar na aba. Se já havia dados e a atualização falhar, mantém
  /// os dados e avisa com uma mensagem.
  Future<void> _carregar() async {
    final provider = NotifierScope.read<FinanceProvider>(context);
    final messenger = ScaffoldMessenger.of(context);
    await provider.carregar(forcar: true);
    if (!mounted) return;
    if (provider.hasError && provider.temDados) {
      messenger.showSnackBar(SnackBar(
        content: Text(provider.errorMessage ?? 'Não foi possível atualizar.'),
      ));
    }
  }

  Future<void> _novoLancamento() async {
    final provider = NotifierScope.read<FinanceProvider>(context);
    final fazendaId = AuthScope.read(context).fazenda?.idFazenda ?? 0;
    final tipo = widget.mode == FinanceMode.lucros ? TipoFinanceiro.receita : TipoFinanceiro.despesa;

    final novo = await showDialog<Financeiro>(
      context: context,
      builder: (_) => _NovoLancamentoDialog(tipo: tipo, fazendaId: fazendaId),
    );
    if (novo == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.adicionarLancamento(novo);
    messenger.showSnackBar(SnackBar(
      content: Text(
        ok ? 'Lançamento registrado' : (provider.saveError ?? 'Não foi possível salvar.'),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final fin = NotifierScope.of<FinanceProvider>(context);
    final titulo = widget.mode == FinanceMode.lucros ? 'Lucros' : 'Gastos';

    if (!fin.temDados) {
      if (fin.hasError) {
        return Scaffold(
          appBar: AppBar(title: Text(titulo)),
          body: _MessageCard(
            message: fin.errorMessage ?? 'Não foi possível carregar os lançamentos.',
            actionLabel: 'Tentar novamente',
            onAction: fin.recarregar,
          ),
        );
      }
      if (fin.status != LoadStatus.success) {
        return Scaffold(
          appBar: AppBar(title: Text(titulo)),
          body: const _FinanceSkeleton(),
        );
      }
      // sucesso sem lançamentos: a própria tela mostra os totais zerados
    }

    return FinanceView(
      mode: widget.mode,
      summary: fin.resumoPara(widget.mode),
      busy: fin.isLoading || fin.isSaving,
      onRefresh: fin.recarregar,
      onNew: fin.isSaving ? null : _novoLancamento,
      onSwitchMode: widget.onSwitchMode,
      onOpenSettings: widget.onOpenSettings,
    );
  }
}

/// Visual da tela de Lucros / Gastos, a partir de um [FinanceSummary] pronto:
/// resumo do mês, ações, gráficos dos últimos 6 meses (donut + linhas, via
/// `fl_chart`) e lista de lançamentos. Não busca dados: quem alimenta é o
/// [FinanceScreen].
class FinanceView extends StatelessWidget {
  const FinanceView({
    super.key,
    required this.mode,
    required this.summary,
    this.busy = false,
    this.onRefresh,
    this.onNew,
    this.onReports,
    this.onExportPdf,
    this.onHistory,
    this.onOpenSettings,
    this.onSwitchMode,
  });

  final FinanceMode mode;
  final FinanceSummary summary;

  /// Mostra uma barra de progresso fina sob o título (atualizando ou salvando).
  final bool busy;

  /// Puxar para atualizar. Sem ele, a tela não tem esse gesto.
  final Future<void> Function()? onRefresh;
  final VoidCallback? onNew;
  final VoidCallback? onReports;
  final VoidCallback? onExportPdf;
  final VoidCallback? onHistory;
  final VoidCallback? onOpenSettings;

  /// Alterna entre as telas de Lucros e Gastos (botão no topo).
  final VoidCallback? onSwitchMode;

  bool get _isLucros => mode == FinanceMode.lucros;

  @override
  Widget build(BuildContext context) {
    final stats = summary;
    final lineColor = _isLucros ? AppColors.primary : AppColors.expense;

    return Scaffold(
      appBar: AppBar(
        bottom: busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
        actions: [
          if (onSwitchMode != null)
            TextButton(
              onPressed: onSwitchMode,
              child: Text(
                _isLucros ? 'Ver gastos' : 'Ver lucros',
                style: TextStyle(
                  color: context.onBackground(AppColors.primaryDark),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          IconButton(
            onPressed: onOpenSettings,
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: _refreshable(
        SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
        child: Column(
          children: [
            _SummaryCard(stats: stats, isLucros: _isLucros),
            const SizedBox(height: 10),
            _ActionsGrid(
              newLabel: _isLucros ? 'Nova venda' : 'Novo gasto',
              onNew: onNew,
              onReports: onReports,
              onExportPdf: onExportPdf,
              onHistory: onHistory,
            ),
            const SizedBox(height: 10),
            _ChartsCard(
              title: _isLucros
                  ? 'Lucro nos últimos 06 meses'
                  : 'Gastos nos últimos 06 meses',
              stats: stats,
              lineColor: lineColor,
              palette: _isLucros ? _greens : _reds,
            ),
            const SizedBox(height: 10),
            _EntriesCard(
              title: _isLucros ? 'Lucros' : 'Gastos',
              itens: stats.itens,
              color: lineColor,
              sinal: _isLucros ? '+' : '-',
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _refreshable(Widget child) {
    final refresh = onRefresh;
    return refresh == null ? child : RefreshIndicator(onRefresh: refresh, child: child);
  }

  static const List<Color> _greens = [
    Color(0xFF2E9D70),
    Color(0xFF1B4332),
    Color(0xFF7ED3A8),
    Color(0xFFF4B400),
    Color(0xFF3DBE7F),
  ];

  static const List<Color> _reds = [
    Color(0xFFC62828),
    Color(0xFF8E1B1B),
    Color(0xFFEF7C7C),
    Color(0xFFF4B400),
    Color(0xFFAD5A5A),
  ];
}

// ---------------------------------------------------------------------------
// Card de resumo do mês
// ---------------------------------------------------------------------------

class _SummaryCard extends StatelessWidget {
  final FinanceSummary stats;
  final bool isLucros;

  const _SummaryCard({required this.stats, required this.isLucros});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final valueColor = isLucros ? AppColors.income : AppColors.expense;
    final v = stats.variacao;
    final good = v == null ? true : (isLucros ? v >= 0 : v <= 0);
    final varColor = good ? AppColors.income : AppColors.expense;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isLucros ? 'Lucro líquido deste mês' : 'Gasto total deste mês',
            style: theme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    FormatUtils.brl(stats.atual),
                    style: theme.headlineMedium?.copyWith(
                      fontStyle: FontStyle.normal,
                      fontWeight: FontWeight.w800,
                      color: valueColor,
                    ),
                  ),
                ),
              ),
              Icon(
                isLucros ? Icons.trending_up : Icons.trending_down,
                size: 30,
                color: valueColor,
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (v == null)
            Text('Sem dados do mês anterior', style: theme.labelSmall)
          else
            Row(
              children: [
                Icon(
                  v >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 12,
                  color: varColor,
                ),
                const SizedBox(width: 4),
                Text(
                  '${v >= 0 ? '+' : '-'}${v.abs().toStringAsFixed(0)}% em relação ao mês anterior',
                  style: theme.labelSmall?.copyWith(
                    color: varColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          const Divider(height: 18),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  icon: Icons.arrow_upward,
                  color: AppColors.income,
                  label: 'Receita total',
                  value: FormatUtils.brl(stats.receitaMes),
                ),
              ),
              Expanded(
                child: _MiniStat(
                  icon: Icons.arrow_downward,
                  color: AppColors.expense,
                  label: 'Gastos totais',
                  value: FormatUtils.brl(stats.despesaMes),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _MiniStat({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withAlpha(30),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.labelSmall),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: theme.bodyLarge
                      ?.copyWith(fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Grade de ações (2x2)
// ---------------------------------------------------------------------------

class _ActionsGrid extends StatelessWidget {
  final String newLabel;
  final VoidCallback? onNew;
  final VoidCallback? onReports;
  final VoidCallback? onExportPdf;
  final VoidCallback? onHistory;

  const _ActionsGrid({
    required this.newLabel,
    this.onNew,
    this.onReports,
    this.onExportPdf,
    this.onHistory,
  });

  @override
  Widget build(BuildContext context) {
    Widget row(Widget a, Widget b) => Row(
          children: [
            Expanded(child: a),
            const SizedBox(width: 8),
            Expanded(child: b),
          ],
        );

    return Column(
      children: [
        row(
          _ActionButton(Icons.add_circle, newLabel, onNew),
          _ActionButton(Icons.pie_chart, 'Relatórios', onReports),
        ),
        const SizedBox(height: 8),
        row(
          _ActionButton(Icons.picture_as_pdf, 'Exportar PDF', onExportPdf),
          _ActionButton(Icons.history, 'Histórico', onHistory),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _ActionButton(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      elevation: 2,
      shadowColor: AppColors.shadow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: AppColors.primaryDark),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Gráficos (fl_chart): donut + linhas
// ---------------------------------------------------------------------------

class _ChartsCard extends StatelessWidget {
  final String title;
  final FinanceSummary stats;
  final Color lineColor;
  final List<Color> palette;

  const _ChartsCard({
    required this.title,
    required this.stats,
    required this.lineColor,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final cats = stats.porCategoria.entries.toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              title,
              style: theme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w800,
                fontStyle: FontStyle.italic,
                color: lineColor,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 150,
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  child: _CategoryDonut(categorias: cats, palette: palette),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TrendLineChart(
                    serie: stats.serie,
                    labels: stats.labels,
                    color: lineColor,
                  ),
                ),
              ],
            ),
          ),
          if (cats.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (var i = 0; i < cats.length; i++)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette[i % palette.length],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(cats[i].key,
                          style: theme.labelSmall?.copyWith(fontSize: 9)),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CategoryDonut extends StatelessWidget {
  final List<MapEntry<String, double>> categorias;
  final List<Color> palette;

  const _CategoryDonut({required this.categorias, required this.palette});

  @override
  Widget build(BuildContext context) {
    final sections = categorias.isEmpty
        ? [
            PieChartSectionData(
              value: 1,
              color: AppColors.divider,
              radius: 16,
              showTitle: false,
            ),
          ]
        : [
            for (var i = 0; i < categorias.length; i++)
              PieChartSectionData(
                value: categorias[i].value,
                color: palette[i % palette.length],
                radius: 16,
                showTitle: false,
              ),
          ];

    return PieChart(
      PieChartData(
        sections: sections,
        sectionsSpace: 2,
        centerSpaceRadius: 24,
        borderData: FlBorderData(show: false),
        pieTouchData: PieTouchData(enabled: false),
      ),
    );
  }
}

class _TrendLineChart extends StatelessWidget {
  final List<double> serie;
  final List<String> labels;
  final Color color;

  const _TrendLineChart({
    required this.serie,
    required this.labels,
    required this.color,
  });

  /// Passo "redondo" (1, 2, 2,5, 5 × 10ⁿ) para o eixo Y.
  static double _niceStep(double raw) {
    final p = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final m in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
      if (m * p >= raw) return m * p;
    }
    return 10 * p;
  }

  @override
  Widget build(BuildContext context) {
    final lo = math.min(0.0, serie.reduce(math.min));
    var hi = math.max(0.0, serie.reduce(math.max));
    if (hi == lo) hi = lo + 1;

    final step = _niceStep((hi - lo) / 4);
    final minY = (lo / step).floor() * step;
    final maxY = (hi / step).ceil() * step;

    const labelStyle = TextStyle(fontSize: 8, color: AppColors.textSecondary);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (serie.length - 1).toDouble(),
        minY: minY,
        maxY: maxY,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: AppColors.divider, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: step,
              getTitlesWidget: (value, meta) => Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  FormatUtils.compacto(value),
                  textAlign: TextAlign.right,
                  style: labelStyle,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 20,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (value != i.toDouble() || i < 0 || i >= labels.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(labels[i], style: labelStyle),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          handleBuiltInTouches: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.primaryDark,
            getTooltipItems: (spots) => [
              for (final s in spots)
                LineTooltipItem(
                  FormatUtils.brl(s.y),
                  const TextStyle(
                    color: AppColors.textOnPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < serie.length; i++)
                FlSpot(i.toDouble(), serie[i]),
            ],
            isCurved: true,
            curveSmoothness: 0.25,
            preventCurveOverShooting: true,
            color: color,
            barWidth: 2.5,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: color.withAlpha(30),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Lista de lançamentos do mês
// ---------------------------------------------------------------------------

class _EntriesCard extends StatelessWidget {
  final String title;
  final List<Financeiro> itens;
  final Color color;
  final String sinal;

  const _EntriesCard({
    required this.title,
    required this.itens,
    required this.color,
    required this.sinal,
  });

  static IconData _iconFor(Financeiro f) {
    final t = '${f.descricao} ${f.categoria ?? ''}'.toLowerCase();
    if (t.contains('vacina')) return Icons.vaccines;
    if (t.contains('leite')) return Icons.local_drink;
    if (t.contains('ração') || t.contains('racao')) return Icons.inventory_2;
    if (t.contains('salário') || t.contains('salario')) return Icons.groups;
    if (t.contains('soja') || t.contains('milho') || t.contains('colheita')) {
      return Icons.grass;
    }
    if (t.contains('gado') || t.contains('animal')) return Icons.pets;
    return Icons.receipt_long;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w800,
              fontStyle: FontStyle.italic,
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          if (itens.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text('Nenhum lançamento neste mês.',
                    style: theme.bodyMedium),
              ),
            )
          else
            for (final f in itens)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withAlpha(30),
                      ),
                      child: Icon(_iconFor(f), size: 16, color: color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.descricao,
                            style: theme.bodyLarge?.copyWith(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${f.categoria ?? 'Sem categoria'} • ${FormatUtils.diaMes(f.data)}',
                            style: theme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '$sinal ${FormatUtils.brl(f.valor)}',
                      style: theme.bodyLarge?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

// ------------------------------ Estados ------------------------------

/// Esqueleto da tela enquanto os lançamentos carregam.
class _FinanceSkeleton extends StatelessWidget {
  const _FinanceSkeleton();

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      child: Shimmer(
        child: Column(
          children: [
            _card(
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 120, height: 10),
                  SizedBox(height: 10),
                  SkeletonBox(width: 180, height: 28),
                  SizedBox(height: 10),
                  SkeletonBox(width: 150, height: 10),
                  SizedBox(height: 18),
                  SkeletonBox(height: 28),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                Expanded(child: SkeletonBox(height: 44, radius: 12)),
                SizedBox(width: 8),
                Expanded(child: SkeletonBox(height: 44, radius: 12)),
              ],
            ),
            const SizedBox(height: 8),
            const Row(
              children: [
                Expanded(child: SkeletonBox(height: 44, radius: 12)),
                SizedBox(width: 8),
                Expanded(child: SkeletonBox(height: 44, radius: 12)),
              ],
            ),
            const SizedBox(height: 10),
            _card(child: const SkeletonBox(height: 170, radius: 12)),
            const SizedBox(height: 10),
            _card(
              child: const Column(
                children: [
                  SkeletonBox(height: 34, radius: 10),
                  SizedBox(height: 8),
                  SkeletonBox(height: 34, radius: 10),
                  SizedBox(height: 8),
                  SkeletonBox(height: 34, radius: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Falha de rede em tela cheia, com botão para tentar novamente.
class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadius.cardBorder,
            boxShadow: AppShadows.card,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 36, color: AppColors.primaryDark),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              CustomButton(label: actionLabel, onPressed: onAction),
            ],
          ),
        ),
      ),
    );
  }
}

/// Formulário de novo lançamento (receita ou despesa).
class _NovoLancamentoDialog extends StatefulWidget {
  const _NovoLancamentoDialog({required this.tipo, required this.fazendaId});

  final TipoFinanceiro tipo;
  final int fazendaId;

  @override
  State<_NovoLancamentoDialog> createState() => _NovoLancamentoDialogState();
}

class _NovoLancamentoDialogState extends State<_NovoLancamentoDialog> {
  final _formKey = GlobalKey<FormState>();
  final _descricaoCtrl = TextEditingController();
  final _valorCtrl = TextEditingController();
  final _categoriaCtrl = TextEditingController();
  DateTime _data = DateTime.now();

  @override
  void dispose() {
    _descricaoCtrl.dispose();
    _valorCtrl.dispose();
    _categoriaCtrl.dispose();
    super.dispose();
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _pickDate() async {
    final hoje = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: DateTime(hoje.year - 5),
      lastDate: DateTime(hoje.year + 1, 12, 31),
    );
    if (picked != null) setState(() => _data = picked);
  }

  String? _validarValor(String? v) {
    final n = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
    return (n == null || n <= 0) ? 'Informe um valor maior que zero' : null;
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final categoria = _categoriaCtrl.text.trim();
    Navigator.of(context).pop(Financeiro(
      tipo: widget.tipo,
      descricao: _descricaoCtrl.text.trim(),
      categoria: categoria.isEmpty ? null : categoria,
      valor: double.parse(_valorCtrl.text.trim().replaceAll(',', '.')),
      data: DateTime(_data.year, _data.month, _data.day),
      fazendaIdFazenda: widget.fazendaId, // o servidor ignora e usa a fazenda do token
    ));
  }

  @override
  Widget build(BuildContext context) {
    final receita = widget.tipo == TipoFinanceiro.receita;
    return AlertDialog(
      title: Text(receita ? 'Nova receita' : 'Nova despesa'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _descricaoCtrl,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Descrição',
                  hintText: receita ? 'Ex.: Venda de leite' : 'Ex.: Compra de ração',
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe a descrição' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _valorCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Valor (R\$)'),
                validator: _validarValor,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _categoriaCtrl,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(labelText: 'Categoria (opcional)'),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Data'),
                  child: Row(
                    children: [
                      Expanded(child: Text(_fmt(_data))),
                      const Icon(Icons.calendar_today, size: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(minimumSize: const Size(100, 40)),
          child: const Text('Registrar'),
        ),
      ],
    );
  }
}
