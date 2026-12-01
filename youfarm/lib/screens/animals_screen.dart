import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/brand_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/validators.dart';
import '../models/animais.dart';
import '../providers/animals_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/load_status.dart';
import '../providers/notifier_scope.dart';
import '../widgets/app_filter_chip.dart';

/// Aba "Animais": lista agrupada por espécie, filtros por espécie e status,
/// cadastro de animal e atualização por arrastar. Todo o estado (carregando,
/// erro, vazio, filtros) vem do [AnimalsProvider].
class AnimalsScreen extends StatefulWidget {
  const AnimalsScreen({super.key, this.onSwitchToPlanting, this.onOpenAnimal});

  /// Alterna para a tela de Plantio (botão na barra superior).
  final VoidCallback? onSwitchToPlanting;

  /// Abre os detalhes de um animal (recebe o id).
  final ValueChanged<int>? onOpenAnimal;

  @override
  State<AnimalsScreen> createState() => _AnimalsScreenState();
}

class _AnimalsScreenState extends State<AnimalsScreen> {
  @override
  void initState() {
    super.initState();
    // Só depois do primeiro frame: o provider notifica ouvintes ao começar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) NotifierScope.read<AnimalsProvider>(context).carregar();
    });
  }

  Future<void> _addAnimal() async {
    final data = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const _AddAnimalDialog(),
    );
    if (data == null || !mounted) return;

    final provider = NotifierScope.read<AnimalsProvider>(context);
    final fazendaId = AuthScope.read(context).fazenda?.idFazenda ?? 0;
    final messenger = ScaffoldMessenger.of(context);

    final ok = await provider.salvarAnimal(Animais(
      nome: data['nome']!,
      especie: data['especie']!,
      raca: data['raca'],
      fazendaIdFazenda: fazendaId, // o servidor ignora e usa a fazenda do token
    ));
    messenger.showSnackBar(SnackBar(
      content: Text(ok ? 'Animal cadastrado' : (provider.saveError ?? 'Não foi possível salvar.')),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = NotifierScope.of<AnimalsProvider>(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Animais'),
        actions: [
          if (widget.onSwitchToPlanting != null)
            TextButton(
              onPressed: widget.onSwitchToPlanting,
              style: TextButton.styleFrom(
                foregroundColor: context.onBackground(AppColors.primaryDark),
              ),
              child: const Text('Plantio', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: p.isSaving ? null : _addAnimal,
        icon: const Icon(Icons.add),
        label: const Text('Novo animal'),
      ),
      body: _buildBody(p),
    );
  }

  Widget _buildBody(AnimalsProvider p) {
    // Sem nenhum dado ainda.
    if (!p.temDados) {
      if (p.status == LoadStatus.success) {
        return const _MessageCard(
          icon: Icons.pets,
          message: 'Nenhum animal cadastrado ainda. Toque em "Novo animal" para começar.',
        );
      }
      if (p.hasError) {
        return _MessageCard(
          icon: Icons.cloud_off,
          message: p.errorMessage ?? 'Não foi possível carregar os animais.',
          actionLabel: 'Tentar novamente',
          onAction: p.recarregar,
        );
      }
      return const Center(child: CircularProgressIndicator(color: AppColors.textOnPrimary));
    }

    final grupos = p.grupos;
    return Column(
      children: [
        if (p.isSaving || p.isLoading) const LinearProgressIndicator(),
        if (p.hasError)
          _ErrorBanner(message: p.errorMessage ?? 'Falha ao atualizar.', onRetry: p.recarregar),
        _FiltersBar(provider: p),
        Expanded(
          child: RefreshIndicator(
            onRefresh: p.recarregar,
            child: grupos.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      _MessageCard(
                        icon: Icons.filter_alt_off,
                        message: 'Nenhum animal com esses filtros.',
                        actionLabel: 'Limpar filtros',
                        onAction: p.limparFiltros,
                      ),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 90),
                    children: [
                      for (final entry in grupos.entries)
                        _SpeciesCard(
                          especie: entry.key,
                          animals: entry.value,
                          onOpenAnimal: widget.onOpenAnimal,
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

/// Botões de filtro por espécie e por status.
class _FiltersBar extends StatelessWidget {
  const _FiltersBar({required this.provider});

  final AnimalsProvider provider;

  @override
  Widget build(BuildContext context) {
    final statuses = StatusAnimal.values.where((s) => s != StatusAnimal.desconhecido);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AppFilterChip(
                  label: 'Todas',
                  selected: provider.especieFiltro == null,
                  onSelected: () => provider.selecionarEspecie(null),
                ),
                for (final e in provider.especies)
                  AppFilterChip(
                    label: e,
                    selected: provider.especieFiltro == e,
                    onSelected: () => provider.selecionarEspecie(e),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AppFilterChip(
                  label: 'Todos os status',
                  selected: provider.statusFiltro == null,
                  onSelected: () => provider.selecionarStatus(null),
                ),
                for (final s in statuses)
                  AppFilterChip(
                    label: s.label,
                    selected: provider.statusFiltro == s,
                    onSelected: () => provider.selecionarStatus(s),
                  ),
              ],
            ),
          ),
        ],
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

class _SpeciesCard extends StatelessWidget {
  const _SpeciesCard({required this.especie, required this.animals, this.onOpenAnimal});

  final String especie;
  final List<Animais> animals;
  final ValueChanged<int>? onOpenAnimal;

  static Color _statusColor(StatusAnimal s) {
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
    final theme = Theme.of(context).textTheme;
    final healthy = animals.where((a) => a.status == StatusAnimal.saudavel).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.cardBorder,
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          leading: const CircleAvatar(
            backgroundColor: AppColors.primaryLight,
            child: Icon(Icons.pets, color: AppColors.primaryDark, size: 20),
          ),
          title: Text(
            especie,
            style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            '${animals.length} ${animals.length == 1 ? 'animal' : 'animais'} • $healthy saudáveis',
            style: theme.bodyMedium,
          ),
          children: [
            for (final a in animals)
              ListTile(
                dense: true,
                onTap: (a.id != null && onOpenAnimal != null) ? () => onOpenAnimal!(a.id!) : null,
                title: Text(a.nome, style: theme.bodyLarge),
                subtitle: Text(
                  [
                    if ((a.raca ?? '').isNotEmpty) a.raca!,
                    if (a.idadeEmAnos != null) '${a.idadeEmAnos} anos',
                  ].join(' • '),
                  style: theme.labelSmall,
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _statusColor(a.status).withAlpha(35),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    a.status.label,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: _statusColor(a.status),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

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
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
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
                  ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddAnimalDialog extends StatefulWidget {
  const _AddAnimalDialog();

  @override
  State<_AddAnimalDialog> createState() => _AddAnimalDialogState();
}

class _AddAnimalDialogState extends State<_AddAnimalDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nomeCtrl = TextEditingController();
  final _especieCtrl = TextEditingController();
  final _racaCtrl = TextEditingController();

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _especieCtrl.dispose();
    _racaCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final raca = _racaCtrl.text.trim();
    Navigator.of(context).pop(<String, String>{
      'nome': _nomeCtrl.text.trim(),
      'especie': _especieCtrl.text.trim(),
      if (raca.isNotEmpty) 'raca': raca,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Novo animal'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nomeCtrl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Nome ou identificação'),
              validator: (v) => Validators.notEmpty(v, 'Informe o nome'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _especieCtrl,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Espécie', hintText: 'Ex.: Bovino'),
              validator: (v) => Validators.notEmpty(v, 'Informe a espécie'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _racaCtrl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(labelText: 'Raça (opcional)'),
            ),
          ],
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
          child: const Text('Cadastrar'),
        ),
      ],
    );
  }
}
