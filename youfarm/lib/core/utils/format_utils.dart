/// Formatação pt-BR sem depender do pacote `intl`.
class FormatUtils {
  FormatUtils._();

  static const List<String> mesesAbreviados = [
    'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun',
    'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez',
  ];

  /// `12067.42` -> `R$ 12.067,42` (negativos: `-R$ 1.000,00`).
  static String brl(double value) {
    final parts = value.abs().toStringAsFixed(2).split('.');
    final inteiro = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    final sinal = value < 0 ? '-' : '';
    return '$sinal' 'R\$ $inteiro,${parts[1]}';
  }

  /// `12000` -> `12k`, `1500` -> `1,5k`, `800` -> `800`.
  static String compacto(double value) {
    final abs = value.abs();
    if (abs < 1000) return value.toStringAsFixed(0);
    final k = value / 1000;
    final texto = k == k.roundToDouble()
        ? k.toStringAsFixed(0)
        : k.toStringAsFixed(1).replaceAll('.', ',');
    return '${texto}k';
  }

  /// `120.5` -> `120,5 ha`; `50.0` -> `50 ha`; `0.25` -> `0,25 ha`.
  static String hectares(double value) {
    final texto = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',');
    return '$texto ha';
  }

  /// Arredonda uma variação percentual como ela é exibida: sem casas a partir de
  /// 10% e com uma casa abaixo disso (`2,54` -> `2,5`; `19,4` -> `19`).
  static double roundPercent(double value) {
    return value.abs() >= 10 ? value.roundToDouble() : (value * 10).roundToDouble() / 10;
  }

  /// `19.0` -> `+19%`; `-12.0` -> `-12%`; `2.5` -> `+2,5%`; `0.02` -> `0%`.
  static String percentChange(double value) {
    final rounded = roundPercent(value);
    if (rounded == 0) return '0%';
    final abs = rounded.abs();
    final text = abs == abs.roundToDouble()
        ? abs.toStringAsFixed(0)
        : abs.toStringAsFixed(1).replaceAll('.', ',');
    return '${rounded > 0 ? '+' : '-'}$text%';
  }

  /// `dd/MM/aaaa`
  static String data(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// `dd/MM`
  static String diaMes(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}
