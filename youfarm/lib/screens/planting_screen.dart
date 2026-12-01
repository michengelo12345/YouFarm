import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/brand_colors.dart';
import '../core/utils/format_utils.dart';
import '../core/utils/validators.dart';
import '../models/plantio.dart';
import '../providers/auth_provider.dart';
import '../providers/notifier_scope.dart';
import '../providers/planting_provider.dart';
import '../widgets/app_filter_chip.dart';
import '../widgets/auth_layout.dart' show FormError;
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/summary_card.dart';

/// Aba "Plantio": culturas da fazenda com o progresso entre a data de plantio e a
/// de colheita, indicador de área, filtro por estágio e cadastro/edição em modal.
///
/// Todo o estado (carregando, erro, vazio, filtro, salvando) vem do
/// [PlantingProvider].
class PlantingScreen extends StatefulWidget {
  const PlantingScreen({super.key, this.onSwitchToAnimals});

  /// Alterna para a tela de Animais (botão na barra superior).
  final VoidCallback? onSwitchToAnimals;

  @override
  State<PlantingScreen> createState() => _PlantingScreenState();
}

class _PlantingScreenState extends State<PlantingScreen> {
  @override
  void initState() {
    super.initState();
    // Só depois do primeiro frame: o provider notifica ouvintes ao começar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) NotifierScope.read<PlantingProvider>(context).carregar(forcar: true);
    });
  }

  /// Abre o formulário: novo plantio (sem argumento) ou edição de [plantio].
  Future<void> _openForm([Plantio? plantio]) async {
    final provider = NotifierScope.read<PlantingProvider>(context);
    if (provider.isSaving) return;
    provider.clearSaveError();
    final fazendaId = AuthScope.read(context).fazenda?.idFazenda ?? 0;
    final messenger = ScaffoldMessenger.of(context);

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      builder: (_) => _PlantingFormSheet(plantio: plantio, fazendaId: fazendaId),
    );
    if (result == null) return;
    messenger.showSnackBar(SnackBar(
      content: Text(result == 'excluido' ? 'Plantio excluído' : 'Plantio salvo'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = NotifierScope.of<PlantingProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plantio'),
        actions: [
          if (widget.onSwitchToAnimals != null)
            TextButton(
              onPressed: widget.onSwitchToAnimals,
              style: TextButton.styleFrom(
                foregroundColor: context.onBackground(AppColors.primaryDark),
              ),
              child: const Text('Animais', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: p.isSaving ? null : () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Novo plantio'),
      ),
      body: _buildBody(p),
    );
  }

  Widget _buildBody(PlantingProvider p) {
    // Sem nenhum dado ainda.
    if (!p.temDados) {
      if (p.isEmpty) {
        return const _MessageCard(
          icon: Icons.eco,
          message: 'Nenhum plantio cadastrado ainda. Toque em "Novo plantio" para começar.',
        );
      }
      if (p.hasError) {
        return _MessageCard(
          icon: Icons.cloud_off,
          message: p.errorMessage ?? 'Não foi possível carregar os plantios.',
          actionLabel: 'Tentar novamente',
          onAction: p.recarregar,
        );
      }
      return const Center(child: CircularProgressIndicator(color: AppColors.textOnPrimary));
    }

    final lista = p.plantios;
    return Column(
      children: [
        if (p.isSaving || p.isLoading) const LinearProgressIndicator(),
        if (p.hasError)
          _ErrorBanner(message: p.errorMessage ?? 'Falha ao atualizar.', onRetry: p.recarregar),
        Expanded(
          child: RefreshIndicator(
            onRefresh: p.recarregar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
              children: [
                _SummaryRow(provider: p),
                const SizedBox(height: 10),
                _StageFilters(provider: p),
                const SizedBox(height: 8),
                if (lista.isEmpty)
                  _MessageCard(
                    icon: Icons.filter_alt_off,
                    message: 'Nenhum plantio neste estágio.',
                    actionLabel: 'Limpar filtro',
                    onAction: p.limparFiltro,
                  )
                else
                  for (final plantio in lista)
                    _PlantingCard(
                      plantio: plantio,
                      areaShare: p.participacaoNaArea(plantio),
                      onTap: () => _openForm(plantio),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------ Resumo e filtros ------------------------------

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.provider});

  final PlantingProvider provider;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SummaryCard(
              title: 'Área plantada',
              value: FormatUtils.hectares(provider.areaTotal),
              subtitle: '${FormatUtils.hectares(provider.areaEmCultivo)} em cultivo',
              icon: Icons.straighten,
              compact: true,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SummaryCard(
              title: 'Culturas',
              value: '${provider.total}',
              subtitle: '${provider.totalEmCultivo} em cultivo',
              icon: Icons.eco,
              compact: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _StageFilters extends StatelessWidget {
  const _StageFilters({required this.provider});

  final PlantingProvider provider;

  @override
  Widget build(BuildContext context) {
    final contagem = provider.contagemPorEstagio;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          AppFilterChip(
            label: 'Todos (${provider.total})',
            selected: provider.filtro == null,
            onSelected: provider.limparFiltro,
          ),
          for (final estagio in EstagioPlantio.values)
            // Só os estágios que existem (e o filtro atual, para poder desmarcá-lo).
            if ((contagem[estagio] ?? 0) > 0 || provider.filtro == estagio)
              AppFilterChip(
                label: '${estagio.label} (${contagem[estagio] ?? 0})',
                selected: provider.filtro == estagio,
                onSelected: () => provider.selecionarEstagio(estagio),
              ),
        ],
      ),
    );
  }
}

// ------------------------------ Card de plantio ------------------------------

class _PlantingCard extends StatelessWidget {
  const _PlantingCard({
    required this.plantio,
    required this.areaShare,
    required this.onTap,
  });

  final Plantio plantio;

  /// Fração (0 a 1) da área total ocupada por este plantio.
  final double? areaShare;
  final VoidCallback onTap;

  static Color _stageColor(EstagioPlantio e) {
    switch (e) {
      case EstagioPlantio.planejado:
        return AppColors.textSecondary;
      case EstagioPlantio.crescimento:
        return AppColors.primary;
      case EstagioPlantio.colheitaProxima:
        return AppColors.warning;
      case EstagioPlantio.colhido:
        return AppColors.success;
      case EstagioPlantio.semPrevisao:
        return AppColors.textHint;
    }
  }

  /// "Faltam 12 dias", "Colheita hoje", "Colhido há 3 dias"...
  static String _diasLabel(Plantio p, EstagioPlantio estagio) {
    if (estagio == EstagioPlantio.planejado) {
      final inicio = p.dataPlantio;
      return inicio == null ? '' : 'Plantio em ${FormatUtils.data(inicio)}';
    }
    final dias = p.diasParaColheita;
    if (dias == null) return '';
    if (dias == 0) return 'Colheita hoje';
    if (dias < 0) return dias == -1 ? 'Colhido há 1 dia' : 'Colhido há ${-dias} dias';
    return dias == 1 ? 'Falta 1 dia' : 'Faltam $dias dias';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final estagio = plantio.estagio;
    final progresso = plantio.progresso;
    final color = _stageColor(estagio);
    final plantioEm = plantio.dataPlantio;
    final colheitaEm = plantio.dataColheita;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: AppRadius.cardBorder,
          boxShadow: AppShadows.card,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: AppRadius.cardBorder,
          child: InkWell(
            borderRadius: AppRadius.cardBorder,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primaryLight,
                        child: const Icon(Icons.eco, color: AppColors.primaryDark),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plantio.nomeCultura,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Plantio ${plantioEm == null ? '—' : FormatUtils.data(plantioEm)}'
                              '  ·  Colheita ${colheitaEm == null ? '—' : FormatUtils.data(colheitaEm)}',
                              style: theme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StageChip(estagio: estagio, color: color),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (progresso != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progresso,
                        minHeight: 8,
                        backgroundColor: AppColors.primaryLight,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${(progresso * 100).round()}% do ciclo',
                          style: theme.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(_diasLabel(plantio, estagio), style: theme.labelSmall),
                      ],
                    ),
                  ] else
                    Text(
                      'Informe as datas de plantio e colheita para acompanhar o progresso.',
                      style: theme.labelSmall,
                    ),
                  const SizedBox(height: 12),
                  _AreaIndicator(area: plantio.area, share: areaShare),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  const _StageChip({required this.estagio, required this.color});

  final EstagioPlantio estagio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // O texto usa uma cor mais escura que o fundo translúcido, para manter o contraste.
    final textColor =
        estagio == EstagioPlantio.colheitaProxima ? const Color(0xFF7A5200) : AppColors.primaryDark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(40),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        estagio.label,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: textColor),
      ),
    );
  }
}

/// Área em hectares e a fatia dela na área plantada total da fazenda.
class _AreaIndicator extends StatelessWidget {
  const _AreaIndicator({required this.area, required this.share});

  final double? area;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final value = area;
    if (value == null) {
      return Row(
        children: [
          const Icon(Icons.straighten, size: 14, color: AppColors.textHint),
          const SizedBox(width: 6),
          Text('Área não informada', style: theme.labelSmall),
        ],
      );
    }
    final fraction = share;
    return Row(
      children: [
        const Icon(Icons.straighten, size: 14, color: AppColors.primary),
        const SizedBox(width: 6),
        Text(
          FormatUtils.hectares(value),
          style: theme.bodyLarge?.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        if (fraction != null) ...[
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 4,
                backgroundColor: AppColors.divider,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text('${(fraction * 100).round()}% da área', style: theme.labelSmall),
        ],
      ],
    );
  }
}

// ------------------------------ Mensagens ------------------------------

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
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
              Icon(icon, size: 36, color: AppColors.primaryDark),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: 16),
                CustomButton(label: actionLabel!, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.danger,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.textOnPrimary, fontSize: 11),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Tentar', style: TextStyle(color: AppColors.textOnPrimary)),
          ),
        ],
      ),
    );
  }
}

// ------------------------------ Formulário (modal) ------------------------------

/// Novo plantio ou edição de um existente (cultura, área, plantio e colheita).
class _PlantingFormSheet extends StatefulWidget {
  const _PlantingFormSheet({this.plantio, required this.fazendaId});

  final Plantio? plantio;
  final int fazendaId;

  @override
  State<_PlantingFormSheet> createState() => _PlantingFormSheetState();
}

class _PlantingFormSheetState extends State<_PlantingFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _culturaCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _plantioCtrl = TextEditingController();
  final _colheitaCtrl = TextEditingController();
  DateTime? _plantioEm;
  DateTime? _colheitaEm;

  bool get _editing => widget.plantio != null;

  @override
  void initState() {
    super.initState();
    final p = widget.plantio;
    if (p != null) {
      _culturaCtrl.text = p.nomeCultura;
      final area = p.area;
      if (area != null) {
        _areaCtrl.text = area == area.roundToDouble()
            ? area.toStringAsFixed(0)
            : area.toString().replaceAll('.', ',');
      }
      _plantioEm = p.dataPlantio;
      _colheitaEm = p.dataColheita;
      if (_plantioEm != null) _plantioCtrl.text = FormatUtils.data(_plantioEm!);
      if (_colheitaEm != null) _colheitaCtrl.text = FormatUtils.data(_colheitaEm!);
    }
  }

  @override
  void dispose() {
    _culturaCtrl.dispose();
    _areaCtrl.dispose();
    _plantioCtrl.dispose();
    _colheitaCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool plantio}) async {
    final hoje = DateTime.now();
    final atual = plantio ? _plantioEm : _colheitaEm;
    final initial = atual ?? (plantio ? hoje : (_plantioEm ?? hoje));

    // initialDate precisa estar dentro do intervalo: amplia-o para datas antigas ou distantes.
    var first = DateTime(hoje.year - 5);
    var last = DateTime(hoje.year + 5, 12, 31);
    if (initial.isBefore(first)) first = DateTime(initial.year);
    if (initial.isAfter(last)) last = DateTime(initial.year, 12, 31);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (plantio) {
        _plantioEm = picked;
        _plantioCtrl.text = FormatUtils.data(picked);
      } else {
        _colheitaEm = picked;
        _colheitaCtrl.text = FormatUtils.data(picked);
      }
    });
  }

  void _clearDate({required bool plantio}) {
    setState(() {
      if (plantio) {
        _plantioEm = null;
        _plantioCtrl.clear();
      } else {
        _colheitaEm = null;
        _colheitaCtrl.clear();
      }
    });
  }

  Widget _dateSuffix({required bool plantio}) {
    final hasValue = plantio ? _plantioEm != null : _colheitaEm != null;
    if (!hasValue) {
      return const Icon(Icons.calendar_today, size: 16, color: AppColors.textSecondary);
    }
    return InkWell(
      onTap: () => _clearDate(plantio: plantio),
      child: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final provider = NotifierScope.read<PlantingProvider>(context);
    final existing = widget.plantio;

    final ok = await provider.salvarPlantio(Plantio(
      idPlantio: existing?.idPlantio,
      nomeCultura: _culturaCtrl.text.trim(),
      area: Validators.parseDecimal(_areaCtrl.text),
      dataPlantio: _plantioEm,
      dataColheita: _colheitaEm,
      fotoUrl: existing?.fotoUrl,
      fazendaIdFazenda: existing?.fazendaIdFazenda ?? widget.fazendaId,
    ));
    if (ok && mounted) Navigator.of(context).pop('salvo');
  }

  Future<void> _delete() async {
    final id = widget.plantio?.idPlantio;
    if (id == null) return;
    final provider = NotifierScope.read<PlantingProvider>(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir plantio'),
        content: Text('Deseja excluir "${widget.plantio?.nomeCultura}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await provider.excluirPlantio(id);
    if (ok && mounted) Navigator.of(context).pop('excluido');
  }

  @override
  Widget build(BuildContext context) {
    final provider = NotifierScope.of<PlantingProvider>(context);
    final saving = provider.isSaving;
    final theme = Theme.of(context).textTheme;

    return Padding(
      // Sobe junto com o teclado.
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _editing ? 'Editar plantio' : 'Novo plantio',
                style: theme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 18),
              CustomTextField(
                controller: _culturaCtrl,
                label: 'Cultura',
                hint: 'Ex.: Milho',
                prefixIcon: Icons.eco_outlined,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                enabled: !saving,
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return 'Informe a cultura';
                  return text.length > 45 ? 'A cultura deve ter no máximo 45 caracteres' : null;
                },
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: _areaCtrl,
                label: 'Área (opcional)',
                hint: 'Ex.: 5,2',
                prefixIcon: Icons.straighten,
                suffix: const Text('ha', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                enabled: !saving,
                validator: Validators.optionalDecimal,
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: _plantioCtrl,
                label: 'Data de plantio (opcional)',
                hint: 'dd/mm/aaaa',
                prefixIcon: Icons.event_outlined,
                suffix: _dateSuffix(plantio: true),
                readOnly: true,
                enabled: !saving,
                onTap: () => _pickDate(plantio: true),
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: _colheitaCtrl,
                label: 'Colheita prevista (opcional)',
                hint: 'dd/mm/aaaa',
                prefixIcon: Icons.event_available_outlined,
                suffix: _dateSuffix(plantio: false),
                readOnly: true,
                enabled: !saving,
                onTap: () => _pickDate(plantio: false),
                validator: (_) {
                  final a = _plantioEm;
                  final b = _colheitaEm;
                  return (a != null && b != null && b.isBefore(a))
                      ? 'A colheita não pode ser antes do plantio'
                      : null;
                },
              ),
              FormError(message: provider.saveError),
              const SizedBox(height: 18),
              CustomButton(
                label: _editing ? 'Salvar alterações' : 'Cadastrar plantio',
                isLoading: saving,
                onPressed: _submit,
              ),
              const SizedBox(height: 8),
              if (_editing) ...[
                CustomButton(
                  label: 'Excluir plantio',
                  icon: Icons.delete_outline,
                  variant: CustomButtonVariant.danger,
                  onPressed: saving ? null : _delete,
                ),
                const SizedBox(height: 4),
              ],
              CustomButton(
                label: 'Cancelar',
                variant: CustomButtonVariant.text,
                onPressed: saving ? null : () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
