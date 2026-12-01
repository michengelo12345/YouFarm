import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Estilos de botão do design system.
enum CustomButtonVariant {
  /// Verde escuro #113829 com texto branco. Ação principal (Login, Salvar).
  primary,

  /// Branco com texto verde escuro. Ação secundária sobre o fundo verde do app
  /// (ex.: "Criar conta" na tela de boas-vindas).
  secondary,

  /// Sem preenchimento, com borda verde escura. Ação secundária sobre cards brancos.
  outlined,

  /// Verde bem claro, sem borda nem sombra. Ação suave sobre cards brancos.
  soft,

  /// Sem fundo nem borda. Ações terciárias (Voltar, Cancelar, links).
  text,

  /// Borda e texto vermelhos. Ações destrutivas (Sair da conta, Excluir).
  danger,
}

/// Botão do YouFarm: 5 variantes, ícone opcional e estado de carregamento.
///
/// ```dart
/// CustomButton(label: 'Salvar', isLoading: saving, onPressed: _save)
/// CustomButton(label: 'Cancelar', variant: CustomButtonVariant.outlined, onPressed: _cancel)
/// CustomButton(label: 'Novo', icon: Icons.add, expanded: false, compact: true, onPressed: _add)
/// ```
///
/// - [isLoading]: troca o conteúdo por um `CircularProgressIndicator` e ignora
///   toques, sem "apagar" o botão (evita piscar ao enviar um formulário).
/// - [onPressed] nulo desabilita o botão.
/// - [expanded] `true` ocupa toda a largura. Em `Row`/larguras ilimitadas use `false`.
class CustomButton extends StatelessWidget {
  const CustomButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = CustomButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.expanded = true,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final CustomButtonVariant variant;
  final bool isLoading;
  final IconData? icon;

  /// Ocupa toda a largura disponível (padrão). Com `false`, ajusta-se ao conteúdo.
  final bool expanded;

  /// Versão menor (36 px de altura e fonte 12) para barras e cards.
  final bool compact;

  static const double _regularHeight = 44;
  static const double _compactHeight = 36;

  Color get _foreground {
    switch (variant) {
      case CustomButtonVariant.primary:
        return AppColors.textOnPrimary;
      case CustomButtonVariant.danger:
        return AppColors.danger;
      case CustomButtonVariant.secondary:
      case CustomButtonVariant.outlined:
      case CustomButtonVariant.soft:
      case CustomButtonVariant.text:
        return AppColors.primaryDeep;
    }
  }

  ButtonStyle _style(BuildContext context) {
    final minimumSize = Size(expanded ? double.infinity : 0, compact ? _compactHeight : _regularHeight);
    // Só sobrescreve a fonte no modo compacto; derivar do tema preserva a Montserrat.
    final textStyle = compact ? Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12) : null;
    final padding = compact ? const EdgeInsets.symmetric(horizontal: 12) : null;

    switch (variant) {
      case CustomButtonVariant.primary:
        return ElevatedButton.styleFrom(
          minimumSize: minimumSize,
          textStyle: textStyle,
          padding: padding,
          backgroundColor: AppColors.primaryDeep,
          foregroundColor: AppColors.textOnPrimary,
          disabledBackgroundColor: AppColors.primaryDeep.withAlpha(110),
          disabledForegroundColor: AppColors.textOnPrimary.withAlpha(200),
        );
      case CustomButtonVariant.secondary:
        return ElevatedButton.styleFrom(
          minimumSize: minimumSize,
          textStyle: textStyle,
          padding: padding,
          backgroundColor: AppColors.card,
          foregroundColor: AppColors.primaryDeep,
          disabledBackgroundColor: AppColors.card.withAlpha(150),
          disabledForegroundColor: AppColors.primaryDeep.withAlpha(110),
        );
      case CustomButtonVariant.soft:
        return ElevatedButton.styleFrom(
          minimumSize: minimumSize,
          textStyle: textStyle,
          padding: padding,
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: AppColors.primaryLight,
          foregroundColor: AppColors.primaryDeep,
          disabledBackgroundColor: AppColors.primaryLight.withAlpha(120),
          disabledForegroundColor: AppColors.primaryDeep.withAlpha(110),
        );
      case CustomButtonVariant.outlined:
        return OutlinedButton.styleFrom(
          minimumSize: minimumSize,
          textStyle: textStyle,
          padding: padding,
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.primaryDeep,
          disabledForegroundColor: AppColors.primaryDeep.withAlpha(110),
        ).copyWith(
          // A borda também "apaga" quando o botão está desabilitado.
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? AppColors.primaryDeep.withAlpha(90)
                  : AppColors.primaryDeep,
              width: 1.5,
            ),
          ),
        );
      case CustomButtonVariant.danger:
        return OutlinedButton.styleFrom(
          minimumSize: minimumSize,
          textStyle: textStyle,
          padding: padding,
          backgroundColor: Colors.transparent,
          foregroundColor: AppColors.danger,
          disabledForegroundColor: AppColors.danger.withAlpha(110),
        ).copyWith(
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? AppColors.danger.withAlpha(90)
                  : AppColors.danger,
              width: 1.5,
            ),
          ),
        );
      case CustomButtonVariant.text:
        return TextButton.styleFrom(
          minimumSize: minimumSize,
          textStyle: textStyle,
          padding: padding,
          foregroundColor: AppColors.primaryDeep,
          disabledForegroundColor: AppColors.primaryDeep.withAlpha(110),
        );
    }
  }

  Widget _content() {
    if (isLoading) {
      final size = compact ? 16.0 : 20.0;
      return SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(strokeWidth: 2.5, color: _foreground),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: compact ? 16 : 18), const SizedBox(width: 8)],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Em carregamento o botão segue "habilitado" visualmente, mas não reage a toques.
    final VoidCallback? action = (isLoading && onPressed != null) ? () {} : onPressed;
    final style = _style(context);
    final content = _content();

    final button = switch (variant) {
      CustomButtonVariant.primary ||
      CustomButtonVariant.secondary ||
      CustomButtonVariant.soft =>
        ElevatedButton(onPressed: action, style: style, child: content),
      CustomButtonVariant.outlined ||
      CustomButtonVariant.danger =>
        OutlinedButton(onPressed: action, style: style, child: content),
      CustomButtonVariant.text => TextButton(onPressed: action, style: style, child: content),
    };

    return Semantics(
      container: true,
      label: isLoading ? '$label, carregando' : null,
      child: button,
    );
  }
}
