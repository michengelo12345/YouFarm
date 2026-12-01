import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/brand_colors.dart';
import '../core/utils/format_utils.dart';
import '../models/animais.dart';
import '../models/plantio.dart';
import '../providers/animals_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/finance_provider.dart';
import '../providers/load_status.dart';
import '../providers/notifier_scope.dart';
import '../providers/planting_provider.dart';
import '../widgets/custom_button.dart';
import '../widgets/shimmer.dart';
import '../widgets/summary_card.dart';

/// Um alerta ou pendência exibido na Home.
class DashboardAlert {
  const DashboardAlert({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  /// Ao tocar (ex.: abrir o animal). Sem ele, o alerta é só informativo.
  final VoidCallback? onTap;
}

/// Receita e despesa de um mês, para o gráfico de barras.
class MonthlyFinance {
  const MonthlyFinance(this.label, this.receita, this.despesa);

  final String label;
  final double receita;
  final double despesa;

  double get lucro => receita - despesa;
}

/// Em que ponto está o carregamento de uma fonte de dados.
enum _Phase { loading, error, ready }

_Phase _phaseOf({required bool hasData, required LoadStatus status}) {
  if (hasData) return _Phase.ready; // mantém o conteúdo mesmo se uma atualização falhar
  if (status == LoadStatus.error) return _Phase.error;
  if (status == LoadStatus.success) return _Phase.ready;
  return _Phase.loading;
}

/// Tela "Dados gerais" (Home).
///
/// Nada aqui é fixo: os números vêm do [AnimalsProvider], [FinanceProvider] e
/// [PlantingProvider]. Cada bloco tem seu próprio estado (carregando com shimmer,
/// erro com "tentar novamente" e vazio), então uma falha de rede em uma fonte não
/// derruba as outras. Como a Home observa os providers, qualquer alteração salva em
/// outra tela (ex.: o status de um animal) aparece aqui na hora.
class HomeDashboardScreen extends StatefulWidget {
  const HomeDashboardScreen({
    super.key,
    this.onOpenSettings,
    this.onViewFinanceDetails,
    this.onNewAnimal,
    this.onNewPlanting,
    this.onRegisterIncome,
    this.onRegisterExpense,
    this.onOpenAnimal,
  });

  final VoidCallback? onOpenSettings;
  final VoidCallback? onViewFinanceDetails;

  /// Abre a lista de animais.
  final VoidCallback? onNewAnimal;

  /// Abre a tela de plantio.
  final VoidCallback? onNewPlanting;
  final VoidCallback? onRegisterIncome;
  final VoidCallback? onRegisterExpense;

  /// Abre os detalhes de um animal (recebe o id).
  final ValueChanged<int>? onOpenAnimal;

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  static const List<String> _meses = [
    'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
    'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
  ];

  static String _dataHoje() {
    final now = DateTime.now();
    return '${now.day} de ${_meses[now.month - 1]} de ${now.year}';
  }

  @override
  void initState() {
    super.initState();
    // Só depois do primeiro frame: os providers notificam ouvintes ao começar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadAll();
    });
  }

  /// Carrega as quatro fontes em paralelo. Sem [force], aproveita o que já está em
  /// memória. Nenhuma lança: cada provider guarda o próprio erro.
  Future<void> _loadAll({bool force = false}) {
    final animals = NotifierScope.read<AnimalsProvider>(context);
    final finance = NotifierScope.read<FinanceProvider>(context);
    final planting = NotifierScope.read<PlantingProvider>(context);
    return Future.wait<void>([
      animals.carregar(forcar: force),
      animals.carregarProximasVacinacoes(forcar: force),
      finance.carregar(forcar: force),
      planting.carregar(forcar: force),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final animals = NotifierScope.of<AnimalsProvider>(context);
    final finance = NotifierScope.of<FinanceProvider>(context);
    final planting = NotifierScope.of<PlantingProvider>(context);

    // Fazenda recém-criada: tudo carregou e não há nada cadastrado.
    final farmEmpty = animals.isEmpty &&
        planting.isEmpty &&
        finance.status == LoadStatus.success &&
        !finance.temDados;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _loadAll(force: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Header(
                  nome: auth.primeiroNome,
                  fazenda: auth.fazenda?.nome,
                  dateText: _dataHoje(),
                  onOpenSettings: widget.onOpenSettings,
                ),
                const SizedBox(height: 12),
                Container(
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
                      if (farmEmpty) ...[
                        _EmptyFarmCard(
                          onNewAnimal: widget.onNewAnimal,
                          onNewPlanting: widget.onNewPlanting,
                        ),
                        const SizedBox(height: 16),
                      ],
                      const _SectionTitle('Resumo da fazenda'),
                      const SizedBox(height: 8),
                      _buildSummary(animals, planting, finance),
                      const SizedBox(height: 16),
                      const _SectionTitle('Alertas e pendências'),
                      const SizedBox(height: 8),
                      _buildAlerts(animals, planting),
                      const SizedBox(height: 16),
                      _SectionTitle(
                        'Resumo financeiro (mês atual)',
                        actionLabel: 'Ver detalhes',
                        onAction: widget.onViewFinanceDetails,
                      ),
                      const SizedBox(height: 8),
                      _buildFinance(finance),
                      const SizedBox(height: 16),
                      const _SectionTitle('Ações rápidas'),
                      const SizedBox(height: 8),
                      _QuickActions(
                        onNewAnimal: widget.onNewAnimal,
                        onNewPlanting: widget.onNewPlanting,
                        onRegisterIncome: widget.onRegisterIncome,
                        onRegisterExpense: widget.onRegisterExpense,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------ Resumo (2x2) ------------------------------

  Widget _buildSummary(
    AnimalsProvider animals,
    PlantingProvider planting,
    FinanceProvider finance,
  ) {
    const tile = AppColors.inputFill;
    const versusPrevious = 'em relação ao mês anterior';

    /// Um card que se comporta conforme a fonte: shimmer, erro (toque para tentar) ou dados.
    Widget metric({
      required _Phase phase,
      required String title,
      required IconData icon,
      required VoidCallback onRetry,
      required SummaryCard Function() ready,
      Color iconColor = AppColors.primary,
    }) {
      switch (phase) {
        case _Phase.loading:
          return Shimmer(
            child: SummaryCard(
              title: title,
              value: '',
              icon: icon,
              iconColor: iconColor,
              backgroundColor: tile,
              compact: true,
              isLoading: true,
            ),
          );
        case _Phase.error:
          return SummaryCard(
            title: title,
            value: '—',
            subtitle: 'Falha ao carregar. Toque para tentar',
            icon: Icons.refresh,
            iconColor: AppColors.danger,
            backgroundColor: tile,
            compact: true,
            onTap: onRetry,
          );
        case _Phase.ready:
          return ready();
      }
    }

    final animalsPhase = _phaseOf(hasData: animals.temDados, status: animals.status);
    final plantingPhase = _phaseOf(hasData: planting.temDados, status: planting.status);
    final financePhase = _phaseOf(hasData: finance.temDados, status: finance.status);

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: metric(
                  phase: animalsPhase,
                  title: 'Animais',
                  icon: Icons.pets,
                  onRetry: animals.recarregar,
                  ready: () => SummaryCard(
                    title: 'Animais',
                    value: '${animals.totalAtivos}',
                    subtitle: animals.isEmpty ? 'Nenhum cadastrado' : 'Cabeças',
                    icon: Icons.pets,
                    backgroundColor: tile,
                    compact: true,
                    onTap: widget.onNewAnimal,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: metric(
                  phase: plantingPhase,
                  title: 'Plantações',
                  icon: Icons.eco,
                  onRetry: planting.recarregar,
                  ready: () => SummaryCard(
                    title: 'Plantações',
                    value: '${planting.totalEmCultivo}',
                    subtitle: planting.isEmpty
                        ? 'Nenhuma cadastrada'
                        : '${FormatUtils.hectares(planting.areaEmCultivo)} em cultivo',
                    icon: Icons.eco,
                    backgroundColor: tile,
                    compact: true,
                    onTap: widget.onNewPlanting,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: metric(
                  phase: financePhase,
                  title: 'Lucro do mês',
                  icon: Icons.attach_money,
                  onRetry: finance.recarregar,
                  ready: () => SummaryCard(
                    title: 'Lucro do mês',
                    value: FormatUtils.brl(finance.lucroMes),
                    icon: Icons.attach_money,
                    variation: finance.variacaoLucro,
                    variationLabel: versusPrevious,
                    backgroundColor: tile,
                    compact: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: metric(
                  phase: financePhase,
                  title: 'Gastos do mês',
                  icon: Icons.shopping_cart,
                  iconColor: AppColors.expense,
                  onRetry: finance.recarregar,
                  ready: () => SummaryCard(
                    title: 'Gastos do mês',
                    value: FormatUtils.brl(finance.despesaMes),
                    icon: Icons.shopping_cart,
                    iconColor: AppColors.expense,
                    variation: finance.variacaoGastos,
                    variationLabel: versusPrevious,
                    positiveIsGood: false, // gastar menos que no mês anterior é bom
                    backgroundColor: tile,
                    compact: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------ Alertas ------------------------------

  /// "hoje", "amanhã", "em 5 dias" ou "há 3 dias".
  static String _quando(int dias) {
    if (dias < 0) return dias == -1 ? 'há 1 dia' : 'há ${-dias} dias';
    if (dias == 0) return 'hoje';
    if (dias == 1) return 'amanhã';
    return 'em $dias dias';
  }

  /// Alertas montados com dados reais: vacinações, colheitas e animais doentes.
  List<DashboardAlert> _buildAlertList(AnimalsProvider animals, PlantingProvider planting) {
    final alerts = <DashboardAlert>[];
    final openAnimal = widget.onOpenAnimal;

    // Vacinações atrasadas
    final atrasadas = animals.vacinacoesAtrasadas;
    if (atrasadas.isNotEmpty) {
      final primeira = atrasadas.first;
      final unica = atrasadas.length == 1;
      alerts.add(DashboardAlert(
        icon: Icons.vaccines,
        color: AppColors.danger,
        title: unica
            ? 'Vacinação atrasada: ${primeira.nomeAnimal ?? 'animal'}'
            : '${atrasadas.length} vacinações atrasadas',
        subtitle: unica
            ? '${primeira.nomeMedicamento} venceu ${_quando(primeira.registro.diasParaProximaDose ?? 0)}'
            : 'Mais urgente: ${primeira.nomeAnimal ?? 'animal'} (${primeira.nomeMedicamento})',
        onTap: (unica && openAnimal != null)
            ? () => openAnimal(primeira.registro.animaisId)
            : widget.onNewAnimal,
      ));
    }

    // Vacinações a vencer
    final aVencer = animals.vacinacoesAVencer;
    if (aVencer.isNotEmpty) {
      final proxima = aVencer.first;
      final dias = proxima.registro.diasParaProximaDose ?? 0;
      final unica = aVencer.length == 1;
      alerts.add(DashboardAlert(
        icon: Icons.vaccines,
        color: AppColors.warning,
        title: unica
            ? 'Vacinação de ${proxima.nomeAnimal ?? 'animal'} vence ${_quando(dias)}'
            : '${aVencer.length} vacinações a vencer em até 30 dias',
        subtitle: unica
            ? proxima.nomeMedicamento
            : 'A próxima: ${proxima.nomeAnimal ?? 'animal'} ${_quando(dias)}',
        onTap: (unica && openAnimal != null)
            ? () => openAnimal(proxima.registro.animaisId)
            : widget.onNewAnimal,
      ));
    }

    // Colheitas próximas
    final colheitas = planting.todos
        .where((p) => p.estagio == EstagioPlantio.colheitaProxima)
        .toList()
      ..sort((a, b) => (a.diasParaColheita ?? 0).compareTo(b.diasParaColheita ?? 0));
    if (colheitas.isNotEmpty) {
      final primeira = colheitas.first;
      final dias = primeira.diasParaColheita ?? 0;
      final unica = colheitas.length == 1;
      alerts.add(DashboardAlert(
        icon: Icons.grass,
        color: AppColors.warning,
        title: unica
            ? 'Colheita de ${primeira.nomeCultura} ${_quando(dias)}'
            : '${colheitas.length} colheitas nos próximos ${Plantio.diasColheitaProxima} dias',
        subtitle: unica
            ? 'Prepare a equipe e as máquinas'
            : 'A primeira: ${primeira.nomeCultura} ${_quando(dias)}',
        onTap: widget.onNewPlanting,
      ));
    }

    // Animais doentes ou em tratamento (até 3; o resto vira um resumo)
    final atencao = animals.precisamAtencao;
    for (final Animais a in atencao.take(3)) {
      final id = a.id;
      alerts.add(DashboardAlert(
        icon: Icons.healing,
        color: a.status == StatusAnimal.doente ? AppColors.danger : AppColors.warning,
        title: '${a.nome} está ${a.status.label.toLowerCase()}',
        subtitle: [a.especie, if ((a.raca ?? '').isNotEmpty) a.raca!].join(' • '),
        onTap: (id != null && openAnimal != null) ? () => openAnimal(id) : null,
      ));
    }
    if (atencao.length > 3) {
      alerts.add(DashboardAlert(
        icon: Icons.pets,
        color: AppColors.warning,
        title: '+${atencao.length - 3} animais precisam de atenção',
        subtitle: 'Veja a lista completa de animais',
        onTap: widget.onNewAnimal,
      ));
    }
    return alerts;
  }

  Widget _buildAlerts(AnimalsProvider animals, PlantingProvider planting) {
    final animalsPhase = _phaseOf(hasData: animals.temDados, status: animals.status);
    final plantingPhase = _phaseOf(hasData: planting.temDados, status: planting.status);

    if (animalsPhase == _Phase.error) {
      return _InlineError(
        message: animals.errorMessage ?? 'Não foi possível carregar os animais.',
        onRetry: animals.recarregar,
      );
    }

    final vacinacoesPendentes = (animals.proximasStatus == LoadStatus.idle ||
            animals.proximasStatus == LoadStatus.loading) &&
        animals.vacinacoesProximas.isEmpty;
    if (animalsPhase == _Phase.loading || plantingPhase == _Phase.loading || vacinacoesPendentes) {
      return const Shimmer(
        child: Column(
          children: [
            SkeletonBox(height: 46, radius: 10),
            SizedBox(height: 6),
            SkeletonBox(height: 46, radius: 10),
          ],
        ),
      );
    }

    final tiles = <Widget>[
      for (final alert in _buildAlertList(animals, planting)) _AlertTile(alert: alert),
    ];
    // Falhas parciais: avisam sem esconder os alertas que deram certo.
    if (animals.proximasHasError) {
      tiles.add(_AlertTile(
        alert: DashboardAlert(
          icon: Icons.sync_problem,
          color: AppColors.warning,
          title: 'Não foi possível verificar as vacinações',
          subtitle: 'Toque para tentar novamente',
          onTap: () => animals.carregarProximasVacinacoes(forcar: true),
        ),
      ));
    }
    if (plantingPhase == _Phase.error) {
      tiles.add(_AlertTile(
        alert: DashboardAlert(
          icon: Icons.sync_problem,
          color: AppColors.warning,
          title: 'Não foi possível verificar as colheitas',
          subtitle: 'Toque para tentar novamente',
          onTap: planting.recarregar,
        ),
      ));
    }
    if (tiles.isEmpty) return const _AllGoodTile();
    return Column(children: tiles);
  }

  // ------------------------------ Financeiro ------------------------------

  /// Receita e despesa dos últimos 6 meses (receita = lucro + despesa).
  List<MonthlyFinance> _historico(FinanceProvider finance) {
    final lucros = finance.resumoLucros;
    final gastos = finance.resumoGastos;
    return [
      for (var i = 0; i < lucros.serie.length; i++)
        MonthlyFinance(lucros.labels[i], lucros.serie[i] + gastos.serie[i], gastos.serie[i]),
    ];
  }

  Widget _buildFinance(FinanceProvider finance) {
    switch (_phaseOf(hasData: finance.temDados, status: finance.status)) {
      case _Phase.loading:
        return const Shimmer(child: SkeletonBox(height: 104, radius: 12));
      case _Phase.error:
        return _InlineError(
          message: finance.errorMessage ?? 'Não foi possível carregar o financeiro.',
          onRetry: finance.recarregar,
        );
      case _Phase.ready:
        if (!finance.temDados) {
          return const _InlineInfo(
            icon: Icons.insights,
            message: 'Sem lançamentos nos últimos 6 meses. Registre uma receita ou despesa para ver o gráfico.',
          );
        }
        return _FinanceSummary(
          receitaMes: finance.receitaMes,
          despesaMes: finance.despesaMes,
          lucroMes: finance.lucroMes,
          historico: _historico(finance),
        );
    }
  }
}

// ---------------------------------------------------------------------------
// Cabeçalho
// ---------------------------------------------------------------------------

class _Header extends StatelessWidget {
  const _Header({
    required this.nome,
    required this.fazenda,
    required this.dateText,
    this.onOpenSettings,
  });

  final String nome;
  final String? fazenda;
  final String dateText;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final onBg = context.onBackground(AppColors.primaryDark);
    final farm = (fazenda ?? '').trim();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              Text(
                nome.isEmpty ? 'Bem-vindo! 🧑‍🌾' : 'Bem-vindo, $nome! 🧑‍🌾',
                style: theme.titleLarge?.copyWith(
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w800,
                  color: onBg,
                ),
              ),
              if (farm.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  farm,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.bodyLarge?.copyWith(fontStyle: FontStyle.italic, color: onBg),
                ),
              ],
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today, size: 12, color: AppColors.primaryDark),
                    const SizedBox(width: 6),
                    Text(dateText, style: theme.labelSmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onOpenSettings,
          tooltip: 'Configurações',
          icon: Icon(Icons.settings, color: onBg),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Blocos de seção
// ---------------------------------------------------------------------------

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionTitle(this.title, {this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.bodyLarge?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
        if (actionLabel != null)
          InkWell(
            onTap: onAction,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel!,
                  style: theme.labelSmall?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Icon(Icons.chevron_right,
                    size: 14, color: AppColors.primary),
              ],
            ),
          ),
      ],
    );
  }
}

class _FinanceSummary extends StatelessWidget {
  final double receitaMes;
  final double despesaMes;
  final double lucroMes;
  final List<MonthlyFinance> historico;

  const _FinanceSummary({
    required this.receitaMes,
    required this.despesaMes,
    required this.lucroMes,
    required this.historico,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    Widget legend(Color color, String label, double value) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 3, right: 5),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.labelSmall?.copyWith(fontSize: 9)),
                  Text(
                    FormatUtils.brl(value),
                    style: theme.labelSmall?.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                legend(AppColors.primary, 'Receita', receitaMes),
                legend(AppColors.expense, 'Despesa', despesaMes),
                legend(AppColors.primaryDark, 'Lucro', lucroMes),
              ],
            ),
          ),
          Expanded(child: _BarChart(history: historico)),
        ],
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  final List<MonthlyFinance> history;

  const _BarChart({required this.history});

  static const double _height = 84;
  static const double _barWidth = 6;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    var maxValue = 0.0;
    for (final m in history) {
      if (m.receita > maxValue) maxValue = m.receita;
      if (m.despesa > maxValue) maxValue = m.despesa;
    }
    final axisMax = (maxValue / 15000).ceil().clamp(1, 1000) * 15000.0;

    Widget bar(double value, Color color) => Container(
          width: _barWidth,
          height: (value / axisMax * _height).clamp(0, _height),
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
          ),
        );

    final ticks = [for (var i = 3; i >= 0; i--) axisMax * i / 3];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final t in ticks)
                Text(
                  t == 0 ? '0' : '${(t / 1000).round()}k',
                  style: theme.labelSmall?.copyWith(fontSize: 8),
                ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            children: [
              SizedBox(
                height: _height,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final m in history)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          bar(m.receita, AppColors.primary),
                          bar(m.despesa, AppColors.expense),
                          bar(m.lucro, AppColors.primaryDark),
                        ],
                      ),
                  ],
                ),
              ),
              const Divider(height: 4, thickness: 1),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (final m in history)
                    Text(m.label,
                        style: theme.labelSmall?.copyWith(fontSize: 8)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  final VoidCallback? onNewAnimal;
  final VoidCallback? onNewPlanting;
  final VoidCallback? onRegisterIncome;
  final VoidCallback? onRegisterExpense;

  const _QuickActions({
    this.onNewAnimal,
    this.onNewPlanting,
    this.onRegisterIncome,
    this.onRegisterExpense,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _QuickActionButton(
              icon: Icons.pets,
              label: 'Novo animal',
              onTap: onNewAnimal,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _QuickActionButton(
              icon: Icons.eco,
              label: 'Novo plantio',
              onTap: onNewPlanting,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _QuickActionButton(
              icon: Icons.trending_up,
              label: 'Registrar lucro',
              onTap: onRegisterIncome,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _QuickActionButton(
              icon: Icons.trending_down,
              iconColor: AppColors.expense,
              label: 'Registrar gasto',
              onTap: onRegisterExpense,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback? onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    this.iconColor = AppColors.primary,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.inputFill,
      borderRadius: BorderRadius.circular(12),
      elevation: 2,
      shadowColor: AppColors.shadow,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: iconColor),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: theme.labelSmall?.copyWith(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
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
// Alertas e estados
// ---------------------------------------------------------------------------

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.alert});

  final DashboardAlert alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: alert.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: alert.color.withAlpha(35),
                  ),
                  child: Icon(alert.icon, size: 15, color: alert.color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alert.title,
                        style: theme.bodyLarge?.copyWith(fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                      Text(alert.subtitle, style: theme.labelSmall?.copyWith(fontSize: 9)),
                    ],
                  ),
                ),
                if (alert.onTap != null)
                  const Icon(Icons.chevron_right, size: 16, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Estado vazio dos alertas: nada pendente.
class _AllGoodTile extends StatelessWidget {
  const _AllGoodTile();

  @override
  Widget build(BuildContext context) {
    return const _InlineInfo(
      icon: Icons.check_circle_outline,
      message: 'Tudo em dia! Nenhum alerta no momento.',
    );
  }
}

class _InlineInfo extends StatelessWidget {
  const _InlineInfo({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// Falha de rede (ou do servidor) num bloco, com botão para tentar de novo.
class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.danger.withAlpha(20),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.danger.withAlpha(80)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, size: 18, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.danger,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Tentar')),
        ],
      ),
    );
  }
}

/// Fazenda sem nenhum dado ainda: convida a cadastrar o primeiro animal ou plantio.
class _EmptyFarmCard extends StatelessWidget {
  const _EmptyFarmCard({this.onNewAnimal, this.onNewPlanting});

  final VoidCallback? onNewAnimal;
  final VoidCallback? onNewPlanting;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withAlpha(120),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sua fazenda está pronta! 🌱',
            style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Cadastre o primeiro animal ou plantio para começar a acompanhar tudo por aqui.',
            style: theme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              CustomButton(
                label: 'Cadastrar animal',
                icon: Icons.pets,
                compact: true,
                expanded: false,
                onPressed: onNewAnimal,
              ),
              CustomButton(
                label: 'Cadastrar plantio',
                icon: Icons.eco,
                compact: true,
                expanded: false,
                variant: CustomButtonVariant.outlined,
                onPressed: onNewPlanting,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
