import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_routes.dart';
import '../core/router/entry_navigation.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/brand_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/format_utils.dart';
import '../core/utils/validators.dart';
import '../models/fazenda.dart';
import '../providers/auth_provider.dart';
import '../providers/farm_provider.dart';
import '../providers/notifier_scope.dart';
import '../widgets/auth_layout.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';

/// Escolher a fazenda: lista em cards das fazendas do usuário, com a ativa
/// destacada. Tocar numa fazenda a torna ativa (a escolha é gravada no
/// armazenamento seguro) e leva ao /home. O botão "Adicionar nova fazenda"
/// abre um formulário em modal.
///
/// Estados (carregando, erro, vazio, trocando) vêm do [FarmProvider].
class FarmSelectScreen extends StatefulWidget {
  const FarmSelectScreen({super.key});

  @override
  State<FarmSelectScreen> createState() => _FarmSelectScreenState();
}

class _FarmSelectScreenState extends State<FarmSelectScreen> {
  @override
  void initState() {
    super.initState();
    // Só depois do primeiro frame: o provider notifica ouvintes ao começar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final farms = NotifierScope.read<FarmProvider>(context);
      farms.clearActionError();
      farms.carregar(forcar: true);
    });
  }

  Future<void> _onSelect(Fazenda fazenda) async {
    final farms = NotifierScope.read<FarmProvider>(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await farms.selecionar(fazenda);
    if (!mounted) return;
    if (ok) {
      context.go(AppRoutes.home);
    } else {
      messenger.showSnackBar(SnackBar(
        content: Text(farms.actionError ?? 'Não foi possível trocar de fazenda.'),
      ));
    }
  }

  Future<void> _openNewFarmSheet() async {
    final farms = NotifierScope.read<FarmProvider>(context);
    if (farms.isBusy) return;
    farms.clearActionError();

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      builder: (_) => const _NewFarmSheet(),
    );
    // A fazenda recém-cadastrada já é a ativa: segue para a Home.
    if (created == true && mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final farms = NotifierScope.of<FarmProvider>(context);
    final auth = AuthScope.of(context);
    final theme = Theme.of(context).textTheme;
    final canLeave = auth.hasFarm; // sem fazenda ativa, a tela é obrigatória

    return Scaffold(
      body: AuthBackground(
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    if (canLeave)
                      IconButton(
                        tooltip: 'Voltar',
                        onPressed: () => context.backOrHome(),
                        icon: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 20,
                          color: context.onBackground(AppColors.primaryDeep),
                        ),
                      )
                    else
                      const SizedBox(width: 48),
                    const Spacer(),
                    if (!canLeave)
                      TextButton(
                        onPressed: farms.isBusy ? null : () => AuthScope.read(context).logout(),
                        style: TextButton.styleFrom(
                          foregroundColor: context.onBackground(AppColors.primaryDark),
                        ),
                        child: const Text('Sair'),
                      ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    Text(
                      'Escolher',
                      style: theme.bodyLarge?.copyWith(color: context.onBackground(AppColors.primaryDeep)),
                    ),
                    Text('Fazenda', style: theme.displayLarge),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(child: _buildContent(farms)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: CustomButton(
                  label: 'Adicionar nova fazenda',
                  icon: Icons.add_rounded,
                  variant: CustomButtonVariant.secondary,
                  onPressed: farms.isBusy ? null : _openNewFarmSheet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(FarmProvider farms) {
    // Sem nenhuma fazenda na lista ainda.
    if (!farms.temDados) {
      if (farms.hasError) {
        return _MessageCard(
          icon: Icons.cloud_off,
          message: farms.errorMessage ?? 'Não foi possível carregar as fazendas.',
          actionLabel: 'Tentar novamente',
          onAction: farms.recarregar,
        );
      }
      if (farms.isEmpty) {
        return const _MessageCard(
          icon: Icons.agriculture,
          message: 'Você ainda não tem fazendas. Cadastre a primeira para começar a usar o YouFarm.',
        );
      }
      return const Center(child: CircularProgressIndicator(color: AppColors.textOnPrimary));
    }

    return Column(
      children: [
        if (farms.hasError)
          _ErrorBanner(
            message: farms.errorMessage ?? 'Falha ao atualizar a lista.',
            onRetry: farms.recarregar,
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: farms.recarregar,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              itemCount: farms.fazendas.length,
              itemBuilder: (context, index) {
                final fazenda = farms.fazendas[index];
                return _FarmCard(
                  fazenda: fazenda,
                  active: farms.isActive(fazenda),
                  switching: fazenda.idFazenda != null && farms.switchingId == fazenda.idFazenda,
                  enabled: !farms.isBusy,
                  onTap: () => _onSelect(fazenda),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ------------------------------ Card da fazenda ------------------------------

class _FarmCard extends StatelessWidget {
  const _FarmCard({
    required this.fazenda,
    required this.active,
    required this.switching,
    required this.enabled,
    required this.onTap,
  });

  final Fazenda fazenda;
  final bool active;
  final bool switching;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final endereco = (fazenda.endereco ?? '').trim();
    final tamanho = fazenda.tamanho;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        selected: active,
        label: active ? '${fazenda.nome}, fazenda ativa' : fazenda.nome,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: AppRadius.cardBorder,
            boxShadow: AppShadows.card,
            // A borda tem sempre a mesma largura (transparente quando inativa),
            // para o card não "pular" ao mudar de estado.
            border: Border.all(color: active ? AppColors.primary : Colors.transparent, width: 2),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: AppRadius.cardBorder,
            child: InkWell(
              borderRadius: AppRadius.cardBorder,
              onTap: enabled ? onTap : null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: active ? AppColors.primary : AppColors.primaryLight,
                      child: Icon(
                        Icons.agriculture,
                        color: active ? AppColors.textOnPrimary : AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fazenda.nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          if (endereco.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            _InfoLine(icon: Icons.location_on_outlined, text: endereco),
                          ],
                          if (tamanho != null) ...[
                            const SizedBox(height: 3),
                            _InfoLine(icon: Icons.straighten, text: FormatUtils.hectares(tamanho)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (switching)
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
                      )
                    else if (active)
                      const _ActiveBadge()
                    else
                      const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 13, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check, size: 12, color: AppColors.textOnPrimary),
          SizedBox(width: 4),
          Text(
            'Ativa',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.textOnPrimary,
            ),
          ),
        ],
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
        padding: const EdgeInsets.symmetric(horizontal: 20),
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
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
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

// ------------------------------ Modal de cadastro ------------------------------

/// Formulário de nova fazenda (nome, endereço e tamanho em hectares).
class _NewFarmSheet extends StatefulWidget {
  const _NewFarmSheet();

  @override
  State<_NewFarmSheet> createState() => _NewFarmSheetState();
}

class _NewFarmSheetState extends State<_NewFarmSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nomeCtrl = TextEditingController();
  final _enderecoCtrl = TextEditingController();
  final _tamanhoCtrl = TextEditingController();

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _enderecoCtrl.dispose();
    _tamanhoCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final farms = NotifierScope.read<FarmProvider>(context);
    final ok = await farms.cadastrar(
      nome: _nomeCtrl.text,
      endereco: _enderecoCtrl.text,
      tamanho: Validators.parseDecimal(_tamanhoCtrl.text),
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final farms = NotifierScope.of<FarmProvider>(context);
    final saving = farms.isSaving;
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
                'Nova fazenda',
                style: theme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Ela passa a ser a sua fazenda ativa.',
                style: theme.bodyMedium,
              ),
              const SizedBox(height: 18),
              CustomTextField(
                controller: _nomeCtrl,
                label: 'Nome da fazenda',
                hint: 'Ex.: Fazenda Boa Vista',
                prefixIcon: Icons.home_work_outlined,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                enabled: !saving,
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return 'Informe o nome da fazenda';
                  return text.length > 100 ? 'O nome deve ter no máximo 100 caracteres' : null;
                },
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: _enderecoCtrl,
                label: 'Endereço ou cidade (opcional)',
                hint: 'Ex.: Boa Vista - RJ',
                prefixIcon: Icons.location_on_outlined,
                textInputAction: TextInputAction.next,
                enabled: !saving,
                validator: (v) => (v ?? '').trim().length > 150
                    ? 'O endereço deve ter no máximo 150 caracteres'
                    : null,
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: _tamanhoCtrl,
                label: 'Tamanho em hectares (opcional)',
                hint: 'Ex.: 120,5',
                prefixIcon: Icons.straighten,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                enabled: !saving,
                validator: Validators.optionalDecimal,
                onSubmitted: (_) => _submit(),
              ),
              FormError(message: farms.actionError),
              const SizedBox(height: 18),
              CustomButton(label: 'Cadastrar fazenda', isLoading: saving, onPressed: _submit),
              const SizedBox(height: 4),
              CustomButton(
                label: 'Cancelar',
                variant: CustomButtonVariant.text,
                onPressed: saving ? null : () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
