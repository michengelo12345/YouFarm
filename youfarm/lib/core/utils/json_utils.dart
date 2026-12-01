/// Funções auxiliares para conversão segura entre JSON e tipos Dart.
class JsonUtils {
  JsonUtils._();

  /// Converte `String` (ex.: "2023-05-23" ou ISO 8601) em [DateTime].
  static DateTime? parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  /// Formata para o tipo DATE do MySQL: `yyyy-MM-dd`.
  static String? formatDate(DateTime? date) {
    if (date == null) return null;
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Converte `int`, `num` ou `String` em `int`.
  static int? parseInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  /// Converte qualquer valor em `String` (ou `null`). Evita erro de cast se a
  /// API mandar número onde se esperava texto.
  static String? parseString(dynamic value) {
    if (value == null) return null;
    return value.toString();
  }

  /// Converte `num` ou `String` (aceita vírgula decimal) em `double`.
  /// Colunas DECIMAL podem chegar como número ou como texto.
  static double? parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().trim().replaceAll(',', '.'));
  }

  /// Converte data/hora da API em [DateTime].
  ///
  /// Colunas DATETIME chegam em UTC como `"2026-10-19 02:12:22"` (sem fuso).
  /// O `DateTime.tryParse` trataria isso como horário local, então aqui, sem
  /// indicação de fuso, o valor é lido como UTC. Datas puras (`2026-10-20`)
  /// viram meia-noite UTC. Para exibir, use `.toLocal()`.
  static DateTime? parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    final text = value.toString().trim();
    if (text.isEmpty) return null;

    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      return DateTime.tryParse('${text}T00:00:00Z');
    }
    final iso = text.replaceFirst(' ', 'T');
    final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(iso);
    return DateTime.tryParse(hasZone ? iso : '${iso}Z');
  }

  /// Formata para envio à API: ISO 8601 em UTC (ex.: `2026-10-20T11:00:00.000Z`).
  static String? formatDateTime(DateTime? date) => date?.toUtc().toIso8601String();

  /// Minúsculas, sem espaços nas pontas e sem acentos. Serve para comparar
  /// valores de ENUM sem depender de maiúsculas/acentuação.
  static String normalizeText(String value) {
    const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
    const to = 'aaaaaeeeeiiiiooooouuuucn';
    final buffer = StringBuffer();
    for (final rune in value.toLowerCase().trim().runes) {
      final ch = String.fromCharCode(rune);
      final i = from.indexOf(ch);
      buffer.write(i >= 0 ? to[i] : ch);
    }
    return buffer.toString();
  }
}
