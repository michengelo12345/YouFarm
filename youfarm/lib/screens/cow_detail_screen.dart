import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_routes.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/format_utils.dart';
import '../core/utils/validators.dart';
import '../models/animais.dart';
import '../models/vacinacao_item.dart';
import '../providers/animals_provider.dart';
import '../providers/load_status.dart';
import '../providers/notifier_scope.dart';
import '../widgets/auth_layout.dart' show FormError;
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/shimmer.dart';

/// Detalhes de um animal: dados editáveis e carteira de vacinação.
///
/// Recebe só o [animalId]; todo o resto vem do [AnimalsProvider]:
/// - o animal, da lista em memória (carregada na hora se necessário);
/// - a carteira de vacinação, buscada na API;
/// - salvar e excluir chamam a API e atualizam a lista compartilhada, então a Home
///   e a lista de animais refletem a mudança sem recarregar.
///
/// Estados: carregando (shimmer), erro de rede (com "tentar novamente"),
/// animal não encontrado e, na carteira de vacinação, lista vazia.
class CowDetailScreen extends StatefulWidget {
  const CowDetailScreen({super.key, required this.animalId, this.onDeleted});

  final int animalId;

  /// Chamado depois de excluir o animal (o router volta à lista).
  final VoidCallback? onDeleted;

  @override
  State<CowDetailScreen> createState() => _CowDetailScreenState();
}

class _CowDetailScreenState extends State<CowDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nomeCtrl = TextEditingController();
  final _especieCtrl = TextEditingController();
  final _racaCtrl = TextEditingController();
  final _pesoCtrl = TextEditingController();
  final _compraCtrl = TextEditingController();
  final _obsCtrl = TextEditingController();

  StatusAnimal _status = StatusAnimal.saudavel;
  DateTime? _dataCompra;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    // Se o animal já está na lista em memória, preenche antes do primeiro frame
    // (ainda não há campos na tela, então não notifica ninguém).
    final cached = NotifierScope.read<AnimalsProvider>(context).porId(widget.animalId);
    if (cached != null) _fill(cached);
    // As chamadas que notificam ouvintes só depois do primeiro frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _especieCtrl.dispose();
    _racaCtrl.dispose();
    _pesoCtrl.dispose();
    _compraCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  static String _decimalText(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString().replaceAll('.', ',');

  static String? _nullIfEmpty(String text) {
    final t = text.trim();
    return t.isEmpty ? null : t;
  }

  /// Copia os dados do animal para os campos. Não use durante o `build`.
  void _fill(Animais a) {
    _nomeCtrl.text = a.nome;
    _especieCtrl.text = a.especie;
    _racaCtrl.text = a.raca ?? '';
    _pesoCtrl.text = a.peso == null ? '' : _decimalText(a.peso!);
    _dataCompra = a.dataCompra;
    _compraCtrl.text = a.dataCompra == null ? '' : FormatUtils.data(a.dataCompra!);
    _obsCtrl.text = a.observacoes ?? '';
    _status = a.status;
  }

  /// Carrega o animal (da lista) e a carteira de vacinação.
  Future<void> _load({bool force = false}) async {
    final animals = NotifierScope.read<AnimalsProvider>(context);
    await animals.carregar(forcar: force);
    final animal = animals.porId(widget.animalId);
    if (!mounted || animal == null) return;
    if (!_editing) setState(() => _fill(animal));
    await animals.carregarVacinacoes(widget.animalId, forcar: true);
  }

  Future<void> _pickDate() async {
    if (!_editing) return;
    final hoje = DateTime.now();
    final initial = _dataCompra ?? hoje;
    var first = DateTime(1990);
    var last = hoje;
    if (initial.isBefore(first)) first = DateTime(initial.year);
    if (initial.isAfter(last)) last = initial;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dataCompra = picked;
      _compraCtrl.text = FormatUtils.data(picked);
    });
  }

  void _clearDate() {
    setState(() {
      _dataCompra = null;
      _compraCtrl.clear();
    });
  }

  void _startEditing() {
    NotifierScope.read<AnimalsProvider>(context).clearSaveError();
    setState(() => _editing = true);
  }

  void _cancelEditing(Animais animal) {
    NotifierScope.read<AnimalsProvider>(context).clearSaveError();
    setState(() {
      _editing = false;
      _fill(animal);
    });
  }

  /// Salva na API. Em caso de sucesso a lista compartilhada já vem atualizada.
  Future<void> _save(Animais original) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final animals = NotifierScope.read<AnimalsProvider>(context);
    final messenger = ScaffoldMessenger.of(context);

    // Monta um Animais novo (e não copyWith): assim campos esvaziados são limpos no servidor.
    final atualizado = Animais(
      id: original.id,
      nome: _nomeCtrl.text.trim(),
      especie: _especieCtrl.text.trim(),
      dataNasc: original.dataNasc,
      dataCompra: _dataCompra,
      raca: _nullIfEmpty(_racaCtrl.text),
      peso: Validators.parseDecimal(_pesoCtrl.text),
      status: _status,
      fotoUrl: original.fotoUrl,
      observacoes: _nullIfEmpty(_obsCtrl.text),
      fazendaIdFazenda: original.fazendaIdFazenda,
    );

    final ok = await animals.salvarAnimal(atualizado);
    if (!mounted) return;
    if (ok) {
      final salvo = animals.porId(widget.animalId);
      setState(() {
        _editing = false;
        if (salvo != null) _fill(salvo);
      });
      messenger.showSnackBar(const SnackBar(content: Text('Alterações salvas')));
    }
    // Em caso de falha, a edição continua aberta e o erro aparece acima do botão Salvar.
  }

  Future<void> _delete(Animais animal) async {
    final id = animal.id;
    if (id == null) return;
    final animals = NotifierScope.read<AnimalsProvider>(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir animal'),
        content: Text('Deseja excluir "${animal.nome}"? A carteira de vacinação também será apagada.'),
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

    final ok = await animals.excluirAnimal(id);
    if (!mounted) return;
    if (ok) {
      messenger.showSnackBar(const SnackBar(content: Text('Animal excluído')));
      final callback = widget.onDeleted;
      if (callback != null) {
        callback();
      } else if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.animals);
      }
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text(animals.saveError ?? 'Não foi possível excluir o animal.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final animals = NotifierScope.of<AnimalsProvider>(context);
    final animal = animals.porId(widget.animalId);

    return Scaffold(
      appBar: AppBar(title: Text(animal?.nome ?? 'Detalhes do animal')),
      body: _buildBody(animals, animal),
    );
  }

  Widget _buildBody(AnimalsProvider animals, Animais? animal) {
    if (animal == null) {
      if (animals.hasError) {
        return _StateCard(
          icon: Icons.cloud_off,
          message: animals.errorMessage ?? 'Não foi possível carregar o animal.',
          actionLabel: 'Tentar novamente',
          onAction: () => _load(force: true),
        );
      }
      if (animals.status == LoadStatus.success) {
        return _StateCard(
          icon: Icons.search_off,
          message: 'Animal não encontrado. Ele pode ter sido excluído.',
          actionLabel: 'Voltar para os animais',
          onAction: () => context.go(AppRoutes.animals),
        );
      }
      return const _DetailSkeleton();
    }

    final id = widget.animalId;
    final saving = animals.isSaving;

    return RefreshIndicator(
      onRefresh: () => _load(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: AppRadius.cardBorder,
              boxShadow: AppShadows.card,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PhotoHeader(url: animal.fotoUrl),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _StatusBadge(status: animal.status)),
                      TextButton(
                        onPressed: saving
                            ? null
                            : (_editing ? () => _cancelEditing(animal) : _startEditing),
                        child: Text(
                          _editing ? 'Cancelar' : 'Editar',
                          style: TextStyle(
                            color: _editing ? AppColors.danger : AppColors.primaryDark,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  CustomTextField(
                    controller: _nomeCtrl,
                    label: 'Nº / identificação',
                    prefixIcon: Icons.badge_outlined,
                    textInputAction: TextInputAction.next,
                    enabled: _editing && !saving,
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Informe a identificação';
                      return t.length > 45 ? 'No máximo 45 caracteres' : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _especieCtrl,
                    label: 'Espécie',
                    prefixIcon: Icons.pets,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    enabled: _editing && !saving,
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return 'Informe a espécie';
                      return t.length > 45 ? 'No máximo 45 caracteres' : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: _racaCtrl,
                          label: 'Raça',
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          enabled: _editing && !saving,
                          validator: (v) =>
                              (v ?? '').trim().length > 45 ? 'No máximo 45 caracteres' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomTextField(
                          controller: _pesoCtrl,
                          label: 'Peso',
                          suffix: const Text(
                            'kg',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textInputAction: TextInputAction.next,
                          enabled: _editing && !saving,
                          validator: (v) {
                            final base = Validators.optionalDecimal(v);
                            if (base != null) return base;
                            final n = Validators.parseDecimal(v);
                            return (n != null && n > 99999.99) ? 'Peso muito alto' : null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _StatusField(
                    value: _status,
                    enabled: _editing && !saving,
                    onChanged: (s) => setState(() => _status = s),
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _compraCtrl,
                    label: 'Data de compra',
                    hint: 'dd/mm/aaaa',
                    prefixIcon: Icons.event_outlined,
                    suffix: _dataCompra != null && _editing
                        ? InkWell(
                            onTap: _clearDate,
                            child: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
                          )
                        : const Icon(Icons.calendar_today, size: 16, color: AppColors.textSecondary),
                    readOnly: true,
                    enabled: _editing && !saving,
                    onTap: _pickDate,
                  ),
                  const SizedBox(height: 12),
                  CustomTextField(
                    controller: _obsCtrl,
                    label: 'Observações',
                    maxLines: 3,
                    maxLength: 255,
                    textCapitalization: TextCapitalization.sentences,
                    enabled: _editing && !saving,
                  ),
                  const SizedBox(height: 8),
                  _VaccinationSection(
                    status: animals.vacinacaoStatus(id),
                    items: animals.vacinacoesDe(id),
                    error: animals.vacinacaoError(id),
                    onRetry: () => animals.carregarVacinacoes(id, forcar: true),
                  ),
                  if (_editing) ...[
                    FormError(message: animals.saveError),
                    const SizedBox(height: 16),
                    CustomButton(
                      label: 'Salvar informações',
                      icon: Icons.save_outlined,
                      isLoading: saving,
                      onPressed: () => _save(animal),
                    ),
                  ],
                  const SizedBox(height: 12),
                  CustomButton(
                    label: 'Excluir animal',
                    icon: Icons.delete_outline,
                    variant: CustomButtonVariant.danger,
                    onPressed: saving ? null : () => _delete(animal),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------ Componentes ------------------------------

class _PhotoHeader extends StatelessWidget {
  const _PhotoHeader({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.primaryLight,
      alignment: Alignment.center,
      child: const Icon(Icons.pets, size: 48, color: AppColors.primary),
    );
    final photo = (url ?? '').trim();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 160,
        width: double.infinity,
        child: photo.isEmpty
            ? placeholder
            : Image.network(
                photo,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => placeholder,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : placeholder,
              ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final StatusAnimal status;

  static Color _color(StatusAnimal s) {
    switch (s) {
      case StatusAnimal.saudavel:
        return AppColors.success;
      case StatusAnimal.doente:
        return AppColors.danger;
      case StatusAnimal.emTratamento:
        return AppColors.warning;
      case StatusAnimal.vendido:
      case StatusAnimal.falecido:
      case StatusAnimal.desconhecido:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(status);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(35),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          status.label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColors.primaryDark,
          ),
        ),
      ),
    );
  }
}

/// Lista de status com rótulo acima, no mesmo padrão dos demais campos.
class _StatusField extends StatelessWidget {
  const _StatusField({required this.value, required this.enabled, required this.onChanged});

  final StatusAnimal value;
  final bool enabled;
  final ValueChanged<StatusAnimal> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = StatusAnimal.values.where((s) => s != StatusAnimal.desconhecido).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            'Status',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        DropdownButtonFormField<StatusAnimal>(
          value: options.contains(value) ? value : null,
          isExpanded: true,
          items: [
            for (final s in options) DropdownMenuItem(value: s, child: Text(s.label)),
          ],
          onChanged: enabled
              ? (s) {
                  if (s != null) onChanged(s);
                }
              : null,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.health_and_safety_outlined, size: 20),
            filled: true,
            fillColor: enabled ? AppColors.inputFill : AppColors.inputFill.withAlpha(140),
            border: OutlineInputBorder(
              borderRadius: AppRadius.inputBorder,
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}

/// Carteira de vacinação: carregando (shimmer), erro, vazia ou com registros.
class _VaccinationSection extends StatelessWidget {
  const _VaccinationSection({
    required this.status,
    required this.items,
    required this.error,
    required this.onRetry,
  });

  final LoadStatus status;
  final List<VacinacaoItem> items;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final loadingFirst = items.isEmpty && (status == LoadStatus.idle || status == LoadStatus.loading);

    Widget content;
    if (loadingFirst) {
      content = const Shimmer(
        child: Column(
          children: [
            SkeletonBox(height: 52, radius: 10),
            SizedBox(height: 6),
            SkeletonBox(height: 52, radius: 10),
          ],
        ),
      );
    } else if (items.isEmpty && status == LoadStatus.error) {
      content = _InlineError(
        message: error ?? 'Não foi possível carregar as vacinações.',
        onRetry: onRetry,
      );
    } else if (items.isEmpty) {
      content = Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.inputFill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          'Nenhuma vacinação registrada.',
          textAlign: TextAlign.center,
          style: theme.bodyMedium,
        ),
      );
    } else {
      content = Column(
        children: [
          for (final item in items) _VaccinationTile(item: item),
          if (status == LoadStatus.error)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _InlineError(
                message: error ?? 'Não foi possível atualizar as vacinações.',
                onRetry: onRetry,
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Vacinações / Medicamentos',
          style: theme.bodyLarge?.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        content,
      ],
    );
  }
}

class _VaccinationTile extends StatelessWidget {
  const _VaccinationTile({required this.item});

  final VacinacaoItem item;

  (String, Color) _badge() {
    final dias = item.registro.diasParaProximaDose;
    if (dias == null) return ('Dose única', AppColors.textSecondary);
    if (dias < 0) return ('Atrasada há ${-dias} d', AppColors.danger);
    if (dias == 0) return ('Vence hoje', AppColors.danger);
    if (dias <= 30) return ('Em $dias d', const Color(0xFFB7791F));
    return ('Em dia', AppColors.success);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final reg = item.registro;
    final (badgeText, badgeColor) = _badge();

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.vaccines, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.nomeMedicamento,
                  style: theme.bodyLarge?.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Aplicada em ${FormatUtils.data(reg.dataAplicacao)}'
                  '${reg.proximaDose == null ? '' : ' • Próxima: ${FormatUtils.data(reg.proximaDose!)}'}',
                  style: theme.labelSmall,
                ),
                if ((reg.observacoes ?? '').isNotEmpty) Text(reg.observacoes!, style: theme.labelSmall),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor.withAlpha(35),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badgeText,
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: badgeColor),
            ),
          ),
        ],
      ),
    );
  }
}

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

/// Mensagem em tela cheia (erro de rede ou animal inexistente).
class _StateCard extends StatelessWidget {
  const _StateCard({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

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
              const SizedBox(height: 16),
              CustomButton(label: actionLabel, onPressed: onAction),
            ],
          ),
        ),
      ),
    );
  }
}

/// Esqueleto da tela enquanto o animal carrega.
class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: AppRadius.cardBorder,
          boxShadow: AppShadows.card,
        ),
        child: const Shimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkeletonBox(height: 160, radius: 12),
              SizedBox(height: 16),
              SkeletonBox(height: 44, radius: 10),
              SizedBox(height: 12),
              SkeletonBox(height: 44, radius: 10),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: SkeletonBox(height: 44, radius: 10)),
                  SizedBox(width: 10),
                  Expanded(child: SkeletonBox(height: 44, radius: 10)),
                ],
              ),
              SizedBox(height: 12),
              SkeletonBox(height: 44, radius: 10),
              SizedBox(height: 16),
              SkeletonBox(height: 52, radius: 10),
              SizedBox(height: 6),
              SkeletonBox(height: 52, radius: 10),
            ],
          ),
        ),
      ),
    );
  }
}
