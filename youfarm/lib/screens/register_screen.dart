import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/router/entry_navigation.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/input_formatters.dart';
import '../core/utils/validators.dart';
import '../models/fazenda.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_layout.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';

/// Como o usuário vai se vincular a uma fazenda.
enum _FarmOption { criar, convite, depois }

/// Cadastro em duas etapas:
/// 1. **Seus dados:** nome, e-mail, telefone (opcional) e senha.
/// 2. **Sua fazenda:** criar a primeira fazenda, entrar com um código de convite
///    ou decidir depois (o router leva o usuário a /farm-select).
///
/// Carregamento e erro vêm do [AuthProvider]. Se o e-mail já existir, a tela
/// volta à etapa 1 e aponta o erro no próprio campo.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // Um único Form: só os campos da etapa visível estão na árvore, então
  // `validate()` valida exatamente a etapa atual.
  final _formKey = GlobalKey<FormState>();

  final _nomeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _telefoneCtrl = TextEditingController();
  final _senhaCtrl = TextEditingController();
  final _confirmaCtrl = TextEditingController();
  final _fazendaNomeCtrl = TextEditingController();
  final _fazendaEnderecoCtrl = TextEditingController();
  final _fazendaTamanhoCtrl = TextEditingController();
  final _conviteCtrl = TextEditingController();

  int _step = 0;
  _FarmOption _farmOption = _FarmOption.criar;

  /// Erro de e-mail vindo do servidor (ex.: já cadastrado). Some ao editar o campo.
  String? _emailError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AuthScope.read(context).clearError();
    });
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _emailCtrl.dispose();
    _telefoneCtrl.dispose();
    _senhaCtrl.dispose();
    _confirmaCtrl.dispose();
    _fazendaNomeCtrl.dispose();
    _fazendaEnderecoCtrl.dispose();
    _fazendaTamanhoCtrl.dispose();
    _conviteCtrl.dispose();
    super.dispose();
  }

  // ------------------------------ Navegação entre etapas ------------------------------

  void _goToFarmStep() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    AuthScope.read(context).clearError();
    setState(() => _step = 1);
  }

  void _backToAccountStep() {
    FocusScope.of(context).unfocus();
    setState(() => _step = 0);
  }

  void _onBack() {
    if (_step == 1) {
      _backToAccountStep();
    } else {
      context.backOrWelcome();
    }
  }

  // ------------------------------ Envio ------------------------------

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final auth = AuthScope.read(context);

    final novaFazenda = _farmOption == _FarmOption.criar
        ? Fazenda(
            nome: _fazendaNomeCtrl.text.trim(),
            endereco: _fazendaEnderecoCtrl.text.trim().isEmpty
                ? null
                : _fazendaEnderecoCtrl.text.trim(),
            tamanho: Validators.parseDecimal(_fazendaTamanhoCtrl.text),
          )
        : null;

    final ok = await auth.register(
      nome: _nomeCtrl.text,
      email: _emailCtrl.text,
      senha: _senhaCtrl.text,
      telefone: _telefoneCtrl.text,
      codigoConvite: _farmOption == _FarmOption.convite ? _conviteCtrl.text : null,
      novaFazenda: novaFazenda,
    );
    if (!mounted) return;

    if (ok) {
      // Em sucesso o redirect do router troca de tela; aqui só avisamos o sistema.
      TextInput.finishAutofillContext();
      return;
    }

    // E-mail já cadastrado: o erro é do campo da etapa 1, então volta para lá.
    if (auth.errorCode == 'EMAIL_IN_USE') {
      final message = auth.errorMessage;
      auth.clearError();
      setState(() {
        _emailError = message;
        _step = 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _formKey.currentState?.validate();
      });
    }
  }

  // ------------------------------ Interface ------------------------------

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final loading = auth.isLoading;

    return PopScope(
      // Na etapa 2, "voltar" do sistema retorna à etapa 1 em vez de sair da tela.
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _backToAccountStep();
      },
      child: AuthLayout(
        showLogo: true,
        logoSize: 64,
        onBack: _onBack,
        eyebrow: 'Vamos criar sua',
        title: 'Conta',
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StepIndicator(current: _step),
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  switchInCurve: Curves.easeOut,
                  child: KeyedSubtree(
                    key: ValueKey<int>(_step),
                    child: _step == 0
                        ? _buildAccountStep(loading)
                        : _buildFarmStep(auth, loading),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountStep(bool loading) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomTextField(
          controller: _nomeCtrl,
          label: 'Nome',
          hint: 'Como podemos te chamar?',
          prefixIcon: Icons.person_outline,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          validator: Validators.personName,
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _emailCtrl,
          label: 'E-mail',
          hint: 'seu@email.com',
          prefixIcon: Icons.mail_outline,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          validator: (v) => _emailError ?? Validators.email(v),
          onChanged: (_) {
            if (_emailError != null) setState(() => _emailError = null);
          },
        ),
        const SizedBox(height: 14),
        CustomTextField(
          controller: _telefoneCtrl,
          label: 'Telefone (opcional)',
          hint: '(11) 91234-5678',
          prefixIcon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: [PhoneInputFormatter()],
          validator: Validators.optionalPhone,
        ),
        const SizedBox(height: 14),
        CustomTextField.password(
          controller: _senhaCtrl,
          label: 'Senha',
          hint: 'Mínimo de 8 caracteres',
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          validator: Validators.password,
        ),
        _PasswordStrength(controller: _senhaCtrl),
        const SizedBox(height: 14),
        CustomTextField.password(
          controller: _confirmaCtrl,
          label: 'Confirmar senha',
          hint: 'Repita a senha',
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.newPassword],
          validator: (v) {
            if (v == null || v.isEmpty) return 'Confirme a senha';
            return v == _senhaCtrl.text ? null : 'As senhas não coincidem';
          },
          onSubmitted: (_) => _goToFarmStep(),
        ),
        const SizedBox(height: 20),
        CustomButton(
          label: 'Continuar',
          icon: Icons.arrow_forward_rounded,
          onPressed: _goToFarmStep,
        ),
      ],
    );
  }

  Widget _buildFarmStep(AuthProvider auth, bool loading) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Como você vai usar o YouFarm?',
          style: theme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        _FarmOptionTile(
          selected: _farmOption == _FarmOption.criar,
          icon: Icons.add_business_outlined,
          title: 'Criar minha fazenda',
          subtitle: 'Comece do zero com uma fazenda nova.',
          onTap: loading ? null : () => setState(() => _farmOption = _FarmOption.criar),
        ),
        const SizedBox(height: 8),
        _FarmOptionTile(
          selected: _farmOption == _FarmOption.convite,
          icon: Icons.vpn_key_outlined,
          title: 'Tenho um código de convite',
          subtitle: 'Entre na fazenda de quem te convidou.',
          onTap: loading ? null : () => setState(() => _farmOption = _FarmOption.convite),
        ),
        const SizedBox(height: 8),
        _FarmOptionTile(
          selected: _farmOption == _FarmOption.depois,
          icon: Icons.schedule_outlined,
          title: 'Decidir depois',
          subtitle: 'Você poderá criar a fazenda no primeiro acesso.',
          onTap: loading ? null : () => setState(() => _farmOption = _FarmOption.depois),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: _buildFarmFields(loading),
        ),
        FormError(message: auth.errorMessage),
        const SizedBox(height: 18),
        CustomButton(label: 'Criar conta', isLoading: loading, onPressed: _submit),
        const SizedBox(height: 4),
        CustomButton(
          label: 'Voltar',
          variant: CustomButtonVariant.text,
          onPressed: loading ? null : _backToAccountStep,
        ),
      ],
    );
  }

  Widget _buildFarmFields(bool loading) {
    switch (_farmOption) {
      case _FarmOption.criar:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            CustomTextField(
              controller: _fazendaNomeCtrl,
              label: 'Nome da fazenda',
              hint: 'Ex.: Fazenda Boa Vista',
              prefixIcon: Icons.home_work_outlined,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              enabled: !loading,
              validator: (v) {
                final text = (v ?? '').trim();
                if (text.isEmpty) return 'Informe o nome da fazenda';
                return text.length > 100 ? 'O nome deve ter no máximo 100 caracteres' : null;
              },
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _fazendaEnderecoCtrl,
              label: 'Endereço ou cidade (opcional)',
              hint: 'Ex.: Boa Vista - RJ',
              prefixIcon: Icons.location_on_outlined,
              textInputAction: TextInputAction.next,
              enabled: !loading,
              validator: (v) =>
                  (v ?? '').trim().length > 150 ? 'O endereço deve ter no máximo 150 caracteres' : null,
            ),
            const SizedBox(height: 14),
            CustomTextField(
              controller: _fazendaTamanhoCtrl,
              label: 'Tamanho em hectares (opcional)',
              hint: 'Ex.: 120,5',
              prefixIcon: Icons.straighten,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              enabled: !loading,
              validator: Validators.optionalDecimal,
              onSubmitted: (_) => _submit(),
            ),
          ],
        );
      case _FarmOption.convite:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            CustomTextField(
              controller: _conviteCtrl,
              label: 'Código de convite',
              hint: 'XXXXX-XXXXX',
              helperText: 'Peça o código a quem já usa o YouFarm na sua fazenda.',
              prefixIcon: Icons.vpn_key_outlined,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              inputFormatters: [InviteCodeInputFormatter()],
              enabled: !loading,
              validator: Validators.inviteCode,
              onSubmitted: (_) => _submit(),
            ),
          ],
        );
      case _FarmOption.depois:
        return const SizedBox.shrink();
    }
  }
}

// ------------------------------ Componentes da tela ------------------------------

/// Indicador de progresso: "1 Seus dados ── 2 Sua fazenda".
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Etapa ${current + 1} de 2',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StepDot(number: 1, label: 'Seus dados', done: current > 0, active: current == 0),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 13, left: 8, right: 8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 2,
                color: current >= 1 ? AppColors.primaryDeep : AppColors.divider,
              ),
            ),
          ),
          _StepDot(number: 2, label: 'Sua fazenda', done: false, active: current == 1),
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.number,
    required this.label,
    required this.done,
    required this.active,
  });

  final int number;
  final String label;
  final bool done;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final highlighted = done || active;
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: highlighted ? AppColors.primaryDeep : AppColors.inputFill,
          ),
          child: done
              ? const Icon(Icons.check, size: 16, color: AppColors.textOnPrimary)
              : Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: highlighted ? AppColors.textOnPrimary : AppColors.textSecondary,
                  ),
                ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
            color: highlighted ? AppColors.primaryDeep : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Barra de força da senha (orientação; só o mínimo de 8 caracteres é exigido).
class _PasswordStrength extends StatelessWidget {
  const _PasswordStrength({required this.controller});

  final TextEditingController controller;

  static const List<String> _labels = ['', 'Fraca', 'Razoável', 'Boa', 'Forte'];
  static const List<Color> _colors = [
    AppColors.divider,
    AppColors.danger,
    AppColors.warning,
    AppColors.success,
    AppColors.primary,
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final score = Validators.passwordStrength(value.text);
        if (score == 0) return const SizedBox.shrink();
        final color = _colors[score];
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            label: 'Força da senha: ${_labels[score]}',
            child: Row(
              children: [
                for (var i = 1; i <= 4; i++)
                  Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
                      decoration: BoxDecoration(
                        color: i <= score ? color : AppColors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 64,
                  child: Text(
                    _labels[score],
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: color),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Opção selecionável (estilo "radio") para o vínculo com a fazenda.
class _FarmOptionTile extends StatelessWidget {
  const _FarmOptionTile({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight.withAlpha(110) : AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.divider,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: selected ? AppColors.primary : AppColors.inputFill,
                child: Icon(
                  icon,
                  size: 18,
                  color: selected ? AppColors.textOnPrimary : AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.bodyLarge?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.labelSmall),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 22,
                color: selected ? AppColors.primary : AppColors.textHint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
