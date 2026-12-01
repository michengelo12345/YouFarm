import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';

/// Campo de texto do YouFarm: rótulo em negrito ACIMA do campo (como no mockup),
/// fundo suave e cantos arredondados (raio 10).
///
/// O visual é definido aqui mesmo, então o widget fica igual em qualquer tela,
/// com ou sem o tema global. Recursos:
/// - ícone à esquerda ([prefixIcon]) ou widget à direita ([suffix]);
/// - validação por [validator] (com [autovalidateMode] opcional);
/// - senha com botão de mostrar/ocultar, via [CustomTextField.password];
/// - multilinha ([maxLines]), limite de caracteres ([maxLength]), somente leitura
///   ([readOnly] + [onTap], útil para escolher datas) e estado desabilitado.
///
/// Passe um [controller] OU um [initialValue]; sem nenhum dos dois, o campo cria
/// e descarta o próprio controlador.
///
/// ```dart
/// CustomTextField(label: 'E-mail', prefixIcon: Icons.mail_outline, validator: Validators.email)
/// CustomTextField.password(controller: _senha, label: 'Senha', validator: Validators.password)
/// ```
class CustomTextField extends StatefulWidget {
  const CustomTextField({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.helperText,
    this.prefixIcon,
    this.suffix,
    this.validator,
    this.autovalidateMode,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.focusNode,
    this.enabled = true,
    this.readOnly = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
  })  : isPassword = false,
        assert(controller == null || initialValue == null,
            'Informe controller OU initialValue, não os dois.');

  /// Campo de senha: texto oculto, botão de mostrar/ocultar e ícone de cadeado.
  const CustomTextField.password({
    super.key,
    this.controller,
    this.initialValue,
    this.label,
    this.hint,
    this.helperText,
    this.validator,
    this.autovalidateMode,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.enabled = true,
  })  : isPassword = true,
        prefixIcon = Icons.lock_outline,
        suffix = null,
        keyboardType = TextInputType.visiblePassword,
        textCapitalization = TextCapitalization.none,
        inputFormatters = null,
        onTap = null,
        readOnly = false,
        maxLines = 1,
        minLines = null,
        maxLength = null,
        assert(controller == null || initialValue == null,
            'Informe controller OU initialValue, não os dois.');

  final TextEditingController? controller;
  final String? initialValue;

  /// Rótulo exibido acima do campo (omitido se nulo).
  final String? label;
  final String? hint;
  final String? helperText;
  final IconData? prefixIcon;

  /// Widget à direita (ex.: unidade "ha"). Ignorado em campos de senha.
  final Widget? suffix;
  final String? Function(String?)? validator;
  final AutovalidateMode? autovalidateMode;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final FocusNode? focusNode;
  final bool enabled;
  final bool readOnly;
  final int maxLines;
  final int? minLines;
  final int? maxLength;
  final bool isPassword;

  @override
  State<CustomTextField> createState() => _CustomTextFieldState();
}

class _CustomTextFieldState extends State<CustomTextField> {
  TextEditingController? _ownController;
  bool _hidden = true;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController(text: widget.initialValue));

  @override
  void dispose() {
    _ownController?.dispose();
    super.dispose();
  }

  OutlineInputBorder _border([Color? color, double width = 1]) {
    return OutlineInputBorder(
      borderRadius: AppRadius.inputBorder,
      borderSide: color == null ? BorderSide.none : BorderSide(color: color, width: width),
    );
  }

  InputDecoration _decoration() {
    Widget? suffixIcon;
    if (widget.isPassword) {
      suffixIcon = IconButton(
        tooltip: _hidden ? 'Mostrar senha' : 'Ocultar senha',
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
          color: AppColors.textSecondary,
        ),
        onPressed: () => setState(() => _hidden = !_hidden),
      );
    } else if (widget.suffix != null) {
      suffixIcon = Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Center(widthFactor: 1, child: widget.suffix),
      );
    }

    return InputDecoration(
      hintText: widget.hint,
      helperText: widget.helperText,
      helperMaxLines: 2,
      errorMaxLines: 3,
      isDense: true,
      filled: true,
      fillColor: widget.enabled ? AppColors.inputFill : AppColors.inputFill.withAlpha(140),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      hintStyle: const TextStyle(fontSize: 12, color: AppColors.textHint),
      prefixIcon: widget.prefixIcon == null
          ? null
          : Icon(widget.prefixIcon, size: 20, color: AppColors.textSecondary),
      suffixIcon: suffixIcon,
      border: _border(),
      enabledBorder: _border(),
      disabledBorder: _border(),
      focusedBorder: _border(AppColors.primaryDeep, 1.5),
      errorBorder: _border(AppColors.danger),
      focusedErrorBorder: _border(AppColors.danger, 1.5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final label = widget.label;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              label,
              style: theme.bodyLarge?.copyWith(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        TextFormField(
          controller: _controller,
          focusNode: widget.focusNode,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          obscureText: widget.isPassword && _hidden,
          enableSuggestions: !widget.isPassword,
          autocorrect: !widget.isPassword,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          textCapitalization: widget.textCapitalization,
          autofillHints: widget.autofillHints,
          inputFormatters: widget.inputFormatters,
          autovalidateMode: widget.autovalidateMode,
          maxLines: widget.isPassword ? 1 : widget.maxLines,
          minLines: widget.minLines,
          maxLength: widget.maxLength,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onSubmitted,
          onTap: widget.onTap,
          validator: widget.validator,
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          decoration: _decoration(),
        ),
      ],
    );
  }
}
