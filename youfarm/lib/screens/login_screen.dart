import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_routes.dart';
import '../core/router/entry_navigation.dart';
import '../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_layout.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';

/// Login. Carregamento e erro vêm do [AuthProvider]; ao entrar, o `redirect` do
/// router leva ao /home (ou a /farm-select, se o usuário ainda não tem fazenda).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _senhaCtrl = TextEditingController();
  final _senhaFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Descarta erros de outras telas. Só depois do primeiro frame: notificar
    // ouvintes durante o build é proibido.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AuthScope.read(context).clearError();
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _senhaCtrl.dispose();
    _senhaFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final ok = await AuthScope.read(context).login(
      email: _emailCtrl.text,
      senha: _senhaCtrl.text,
    );
    // Permite que o sistema ofereça salvar a senha (gerenciador de senhas).
    if (ok) TextInput.finishAutofillContext();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final loading = auth.isLoading;
    final theme = Theme.of(context).textTheme;

    return AuthLayout(
      showLogo: true,
      onBack: () => context.backOrWelcome(),
      eyebrow: 'Vamos fazer seu',
      title: 'Login',
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CustomTextField(
                controller: _emailCtrl,
                label: 'E-mail',
                hint: 'seu@email.com',
                prefixIcon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                enabled: !loading,
                validator: Validators.email,
                onSubmitted: (_) => _senhaFocus.requestFocus(),
              ),
              const SizedBox(height: 14),
              CustomTextField.password(
                controller: _senhaCtrl,
                label: 'Senha',
                hint: 'Sua senha',
                focusNode: _senhaFocus,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                enabled: !loading,
                validator: (v) => Validators.notEmpty(v, 'Informe a senha'),
                onSubmitted: (_) => _submit(),
              ),
              FormError(message: auth.errorMessage),
              const SizedBox(height: 18),
              CustomButton(label: 'Login', isLoading: loading, onPressed: _submit),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Ainda não tem conta?', style: theme.bodyMedium),
                  TextButton(
                    onPressed: loading ? null : () => context.pushReplacement(AppRoutes.register),
                    child: const Text('Criar conta'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
