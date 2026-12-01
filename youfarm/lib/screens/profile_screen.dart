import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_routes.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/format_utils.dart';
import '../core/utils/input_formatters.dart';
import '../core/utils/validators.dart';
import '../models/fazenda.dart';
import '../models/usuario.dart';
import '../providers/auth_provider.dart';
import '../providers/load_status.dart';
import '../widgets/auth_layout.dart' show FormError;
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';

/// Aba "Perfil": dados do usuário, fazenda ativa e ações da conta (editar perfil,
/// trocar de fazenda, configurações e sair).
///
/// Estados vindos do [AuthProvider]: `profileStatus` (carga) e
/// `isLoading`/`errorMessage` (ao salvar a edição).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    // Chamadas que notificam ouvintes só depois do primeiro frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final auth = AuthScope.read(context);
    auth.clearError();
    await auth.loadProfile();
  }

  Future<void> _editProfile() async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      builder: (_) => const _EditProfileSheet(),
    );
    if (saved == true) {
      messenger.showSnackBar(const SnackBar(content: Text('Perfil atualizado')));
    }
  }

  Future<void> _confirmLogout() async {
    final auth = AuthScope.read(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair da conta'),
        content: const Text('Deseja realmente sair?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sair', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    // O router redireciona para /login assim que a sessão for encerrada.
    if (confirmed == true) await auth.logout();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Perfil'),
        actions: [
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: _buildBody(auth),
    );
  }

  Widget _buildBody(AuthProvider auth) {
    final usuario = auth.usuario;

    // Sem dados ainda: erro ou carregando.
    if (usuario == null) {
      if (auth.profileStatus == LoadStatus.error) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: _CardShell(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off, size: 36, color: AppColors.primaryDark),
                  const SizedBox(height: 12),
                  Text(
                    auth.profileError ?? 'Não foi possível carregar o perfil.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  CustomButton(label: 'Tentar novamente', onPressed: _load),
                ],
              ),
            ),
          ),
        );
      }
      return const Center(child: CircularProgressIndicator(color: AppColors.textOnPrimary));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        children: [
          if (auth.isProfileLoading) const LinearProgressIndicator(),
          if (auth.profileStatus == LoadStatus.error)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FormError(message: auth.profileError),
            ),
          _IdentityCard(usuario: usuario),
          const SizedBox(height: 12),
          _FarmCard(
            fazenda: auth.fazenda,
            onSwitch: () => context.push(AppRoutes.farmSelect),
          ),
          const SizedBox(height: 12),
          _CardShell(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CustomButton(
                  label: 'Editar perfil',
                  icon: Icons.edit_outlined,
                  variant: CustomButtonVariant.outlined,
                  onPressed: _editProfile,
                ),
                const SizedBox(height: 10),
                CustomButton(
                  label: 'Configurações',
                  icon: Icons.settings_outlined,
                  variant: CustomButtonVariant.outlined,
                  onPressed: () => context.push(AppRoutes.settings),
                ),
                const SizedBox(height: 10),
                CustomButton(
                  label: 'Sair da conta',
                  icon: Icons.logout,
                  variant: CustomButtonVariant.danger,
                  onPressed: _confirmLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------ Componentes ------------------------------

/// Card branco do design system: raio 16 e sombra suave.
class _CardShell extends StatelessWidget {
  const _CardShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadius.cardBorder,
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.usuario});

  final Usuario usuario;

  /// Iniciais do primeiro e do último nome ("Carlos Roberto Lima" -> "CL").
  static String _initials(String nome) {
    final parts = nome.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final foto = (usuario.fotoUrl ?? '').trim();
    final funcao = (usuario.funcao ?? '').trim();
    final nascimento = usuario.datanasc;

    return _CardShell(
      child: Column(
        children: [
          CircleAvatar(
            radius: 42,
            backgroundColor: AppColors.primary,
            // Se a foto não carregar, as iniciais continuam visíveis por baixo dela.
            foregroundImage: foto.isEmpty ? null : NetworkImage(foto),
            onForegroundImageError: foto.isEmpty ? null : (_, __) {},
            child: Text(
              _initials(usuario.nome),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.textOnPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            usuario.nome,
            textAlign: TextAlign.center,
            style: theme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (funcao.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                funcao,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          _InfoRow(icon: Icons.mail_outline, label: 'E-mail', value: usuario.email),
          const SizedBox(height: 12),
          _InfoRow(icon: Icons.phone_outlined, label: 'Telefone', value: usuario.telefone),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.cake_outlined,
            label: 'Nascimento',
            value: nascimento == null ? null : FormatUtils.data(nascimento),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final text = (value ?? '').trim();
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.labelSmall),
              Text(
                text.isEmpty ? '—' : text,
                style: theme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FarmCard extends StatelessWidget {
  const _FarmCard({required this.fazenda, required this.onSwitch});

  final Fazenda? fazenda;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final f = fazenda;
    final endereco = (f?.endereco ?? '').trim();
    final tamanho = f?.tamanho;

    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primaryLight,
                child: Icon(Icons.agriculture, size: 20, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Fazenda ativa', style: theme.labelSmall),
                    Text(
                      f?.nome ?? 'Nenhuma fazenda ativa',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (endereco.isNotEmpty) ...[
            const SizedBox(height: 12),
            _InfoRow(icon: Icons.location_on_outlined, label: 'Endereço', value: endereco),
          ],
          if (tamanho != null) ...[
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.straighten,
              label: 'Tamanho',
              value: FormatUtils.hectares(tamanho),
            ),
          ],
          const SizedBox(height: 16),
          CustomButton(
            label: f == null ? 'Escolher fazenda' : 'Trocar de fazenda',
            icon: Icons.swap_horiz,
            variant: CustomButtonVariant.soft,
            onPressed: onSwitch,
          ),
        ],
      ),
    );
  }
}

// ------------------------------ Edição (modal) ------------------------------

/// Edita nome e telefone. A validação segue as regras da API.
class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet();

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _telefoneCtrl;

  @override
  void initState() {
    super.initState();
    final usuario = AuthScope.read(context).usuario;
    _nomeCtrl = TextEditingController(text: usuario?.nome ?? '');
    _telefoneCtrl = TextEditingController(
      text: PhoneInputFormatter.format((usuario?.telefone ?? '').replaceAll(RegExp(r'\D'), '')),
    );
    // Descarta erros de outras telas, depois do primeiro frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AuthScope.read(context).clearError();
    });
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _telefoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final ok = await AuthScope.read(context).updateProfile(
      nome: _nomeCtrl.text,
      telefone: _telefoneCtrl.text,
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final saving = auth.isLoading;
    final theme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Editar perfil',
                style: theme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 18),
              CustomTextField(
                controller: _nomeCtrl,
                label: 'Nome',
                prefixIcon: Icons.person_outline,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                enabled: !saving,
                validator: Validators.personName,
              ),
              const SizedBox(height: 14),
              CustomTextField(
                controller: _telefoneCtrl,
                label: 'Telefone (opcional)',
                hint: '(11) 91234-5678',
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                inputFormatters: [PhoneInputFormatter()],
                enabled: !saving,
                validator: Validators.optionalPhone,
                onSubmitted: (_) => _submit(),
              ),
              FormError(message: auth.errorMessage),
              const SizedBox(height: 18),
              CustomButton(label: 'Salvar', isLoading: saving, onPressed: _submit),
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
