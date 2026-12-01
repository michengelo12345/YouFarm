import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/brand_colors.dart';
import '../core/theme/app_theme.dart';
import 'youfarm_logo.dart';

/// Fundo imersivo das telas de entrada: verde #2E9D70 com círculos decorativos
/// translúcidos nos cantos.
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkBackground;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: -90,
          right: -70,
          child: _Bubble(size: 240, color: Colors.white, opacity: dark ? 0.05 : 0.10),
        ),
        Positioned(
          top: 170,
          left: -60,
          child: _Bubble(size: 120, color: Colors.white, opacity: dark ? 0.03 : 0.06),
        ),
        Positioned(
          bottom: -110,
          left: -80,
          child: _Bubble(
            size: 280,
            // No escuro o fundo JÁ é o verde profundo; a bolha usa o verde da marca.
            color: dark ? AppColors.primary : AppColors.primaryDeep,
            opacity: dark ? 0.16 : 0.12,
          ),
        ),
        child,
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size, required this.color, required this.opacity});

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withAlpha((opacity * 255).round()),
        ),
      ),
    );
  }
}

/// Moldura das telas de login, cadastro e escolha de fazenda: fundo verde,
/// logo opcional, título em itálico e o conteúdo num card branco arredondado.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.child,
    this.eyebrow,
    this.onBack,
    this.showLogo = false,
    this.logoSize = 84,
  });

  final String title;

  /// Texto pequeno acima do título (ex.: "Vamos fazer seu").
  final String? eyebrow;

  /// Mostra a seta de voltar no topo quando informado.
  final VoidCallback? onBack;

  final bool showLogo;
  final double logoSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      body: AuthBackground(
        child: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: onBack == null
                      ? null
                      : IconButton(
                          tooltip: 'Voltar',
                          onPressed: onBack,
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 20,
                            color: context.onBackground(AppColors.primaryDeep),
                          ),
                        ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showLogo) ...[
                            Center(child: YouFarmLogo(size: logoSize)),
                            const SizedBox(height: 14),
                          ],
                          if (eyebrow != null)
                            Text(
                              eyebrow!,
                              textAlign: TextAlign.center,
                              style: theme.bodyLarge?.copyWith(color: context.onBackground(AppColors.primaryDeep)),
                            ),
                          Text(title, textAlign: TextAlign.center, style: theme.displayLarge),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: AppRadius.cardBorder,
                              boxShadow: AppShadows.card,
                            ),
                            child: child,
                          ),
                        ],
                      ),
                    ),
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

/// Mensagem de erro de formulário (some quando [message] é nula ou vazia).
class FormError extends StatelessWidget {
  const FormError({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.danger.withAlpha(24),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.danger.withAlpha(90)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.error_outline, size: 16, color: AppColors.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

/// Indicador de carregamento (branco) para dentro de botões do tema.
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.textOnPrimary),
    );
  }
}
