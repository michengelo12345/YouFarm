/// Validadores para `TextFormField`. Retornam `null` quando o valor é válido.
class Validators {
  Validators._();

  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String? notEmpty(String? value, [String message = 'Campo obrigatório']) {
    return (value == null || value.trim().isEmpty) ? message : null;
  }

  /// Nome de pessoa: de 2 a 100 caracteres.
  static String? personName(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Informe seu nome';
    if (text.length < 2) return 'O nome deve ter pelo menos 2 caracteres';
    if (text.length > 100) return 'O nome deve ter no máximo 100 caracteres';
    return null;
  }

  static String? email(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Informe o e-mail';
    if (text.length > 120) return 'O e-mail deve ter no máximo 120 caracteres';
    return _email.hasMatch(text) ? null : 'E-mail inválido';
  }

  /// Regras da API: de 8 a 72 caracteres.
  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Informe a senha';
    if (value.length < 8) return 'A senha deve ter pelo menos 8 caracteres';
    if (value.length > 72) return 'A senha deve ter no máximo 72 caracteres';
    return null;
  }

  /// Telefone opcional: vazio é válido; preenchido precisa de DDD + 8 ou 9 dígitos.
  static String? optionalPhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;
    return (digits.length == 10 || digits.length == 11)
        ? null
        : 'Telefone inválido. Informe o DDD e o número';
  }

  /// Código de convite (obrigatório quando a opção "tenho um convite" estiver ativa).
  static String? inviteCode(String? value) {
    final raw = (value ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (raw.isEmpty) return 'Informe o código de convite';
    return raw.length == 10 ? null : 'O código tem 10 caracteres (XXXXX-XXXXX)';
  }

  /// Número decimal opcional (aceita vírgula ou ponto). Vazio é válido.
  static String? optionalDecimal(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final n = double.tryParse(text.replaceAll(',', '.'));
    if (n == null) return 'Número inválido';
    return n < 0 ? 'O valor não pode ser negativo' : null;
  }

  /// Converte o texto de um campo decimal opcional em número (ou `null`).
  static double? parseDecimal(String? value) {
    final text = (value ?? '').trim();
    return text.isEmpty ? null : double.tryParse(text.replaceAll(',', '.'));
  }

  /// Força da senha, de 0 (vazia) a 4. Só a regra de tamanho (8+) é obrigatória;
  /// isto serve de orientação para o usuário.
  /// 1 = fraca, 2 = razoável, 3 = boa, 4 = forte.
  static int passwordStrength(String value) {
    if (value.isEmpty) return 0;
    if (value.length < 8) return 1;
    var score = 1;
    if (value.length >= 12) score++;
    if (RegExp(r'[a-z]').hasMatch(value) && RegExp(r'[A-Z]').hasMatch(value)) score++;
    if (RegExp(r'\d').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
    return score > 4 ? 4 : score;
  }
}
