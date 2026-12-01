import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/router/app_routes.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/brand_colors.dart';
import '../widgets/auth_layout.dart';
import '../widgets/custom_button.dart';
import '../widgets/youfarm_logo.dart';

/// Tela de apresentação: logo, mensagem de boas-vindas e os botões de Login e
/// Criar conta. Os elementos entram em sequência (respeita "reduzir animações").
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  late final CurvedAnimation _logoAnim = _interval(0.00, 0.50);
  late final CurvedAnimation _titleAnim = _interval(0.15, 0.65);
  late final CurvedAnimation _chipsAnim = _interval(0.35, 0.85);
  late final CurvedAnimation _buttonsAnim = _interval(0.55, 1.00);

  bool _started = false;

  CurvedAnimation _interval(double begin, double end) {
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1; // sem animação para quem pediu para reduzir movimento
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _logoAnim.dispose();
    _titleAnim.dispose();
    _chipsAnim.dispose();
    _buttonsAnim.dispose();
    _controller.dispose();
    super.dispose();
  }

  Widget _reveal(Animation<double> animation, Widget child) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero).animate(animation),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    // No tema escuro os botões ficam claros: o verde escuro sumiria no fundo.
    final dark = context.isDarkBackground;

    return Scaffold(
      body: AuthBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _reveal(_logoAnim, const Center(child: YouFarmLogo(size: 150))),
                    const SizedBox(height: 26),
                    _reveal(
                      _titleAnim,
                      Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.eco, size: 18, color: context.onBackground(AppColors.primaryDeep)),
                              const SizedBox(width: 8),
                              Text(
                                'Bem-vindo(a) ao',
                                style: theme.bodyLarge?.copyWith(color: context.onBackground(AppColors.primaryDeep)),
                              ),
                              const SizedBox(width: 8),
                              Icon(Icons.eco, size: 18, color: context.onBackground(AppColors.primaryDeep)),
                            ],
                          ),
                          Text(
                            'YouFarm',
                            textAlign: TextAlign.center,
                            style: theme.displayLarge?.copyWith(fontSize: 44),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Sua fazenda, sempre à mão.',
                            textAlign: TextAlign.center,
                            style: theme.titleLarge?.copyWith(color: context.onBackground(AppColors.primaryDeep)),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Controle animais, plantio e finanças em um só lugar.',
                            textAlign: TextAlign.center,
                            style: theme.bodyLarge?.copyWith(
                              color: context.onBackground(AppColors.primaryDeep),
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    _reveal(
                      _chipsAnim,
                      const Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _FeatureChip(icon: Icons.pets, label: 'Animais'),
                          _FeatureChip(icon: Icons.eco, label: 'Plantio'),
                          _FeatureChip(icon: Icons.paid, label: 'Finanças'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    _reveal(
                      _buttonsAnim,
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          CustomButton(
                            label: 'Login',
                            variant: dark
                                ? CustomButtonVariant.secondary
                                : CustomButtonVariant.primary,
                            onPressed: () => context.push(AppRoutes.login),
                          ),
                          const SizedBox(height: 12),
                          CustomButton(
                            label: 'Criar conta',
                            variant: dark
                                ? CustomButtonVariant.soft
                                : CustomButtonVariant.secondary,
                            onPressed: () => context.push(AppRoutes.register),
                          ),
                        ],
                      ),
                    ),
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

class _FeatureChip extends StatelessWidget {
  const _FeatureChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.card.withAlpha(235),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDeep,
            ),
          ),
        ],
      ),
    );
  }
}
