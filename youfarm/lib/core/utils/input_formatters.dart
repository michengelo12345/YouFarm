import 'package:flutter/services.dart';

/// Máscara de telefone brasileiro: `(11) 91234-5678` (celular) ou
/// `(11) 1234-5678` (fixo). Aceita no máximo 11 dígitos (DDD + número).
class PhoneInputFormatter extends TextInputFormatter {
  /// Aplica a máscara a uma sequência de dígitos.
  static String format(String digits) {
    final d = digits.length > 11 ? digits.substring(0, 11) : digits;
    if (d.isEmpty) return '';
    if (d.length <= 2) return '($d';
    final ddd = d.substring(0, 2);
    final rest = d.substring(2);
    if (rest.length <= 4) return '($ddd) $rest';
    if (d.length <= 10) return '($ddd) ${rest.substring(0, 4)}-${rest.substring(4)}';
    return '($ddd) ${rest.substring(0, 5)}-${rest.substring(5)}';
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = format(newValue.text.replaceAll(RegExp(r'\D'), ''));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Código de convite da fazenda: maiúsculas, só letras e números, no formato
/// `XXXXX-XXXXX` (10 caracteres; o hífen é inserido automaticamente).
class InviteCodeInputFormatter extends TextInputFormatter {
  static const int length = 10;

  /// Aplica o formato a um texto qualquer.
  static String format(String text) {
    final raw = text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final limited = raw.length > length ? raw.substring(0, length) : raw;
    return limited.length > 5 ? '${limited.substring(0, 5)}-${limited.substring(5)}' : limited;
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = format(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
