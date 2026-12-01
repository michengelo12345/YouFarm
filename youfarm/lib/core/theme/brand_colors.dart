import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Informação de marca anexada ao `ThemeData`: diz se o FUNDO das telas é escuro.
///
/// No tema escuro o fundo vira verde profundo (#113829) e os cards continuam
/// claros. Então só o que fica DIRETO sobre o fundo (títulos, ícones da barra,
/// textos do cabeçalho) muda de cor; tudo que está dentro de cards permanece igual.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({required this.isDarkBackground});

  final bool isDarkBackground;

  @override
  BrandColors copyWith({bool? isDarkBackground}) {
    return BrandColors(isDarkBackground: isDarkBackground ?? this.isDarkBackground);
  }

  @override
  BrandColors lerp(ThemeExtension<BrandColors>? other, double t) {
    if (other is! BrandColors) return this;
    return t < 0.5 ? this : other;
  }
}

extension BrandContext on BuildContext {
  /// O fundo das telas é escuro (tema escuro ativo).
  bool get isDarkBackground => Theme.of(this).extension<BrandColors>()?.isDarkBackground ?? false;

  /// Cor para textos e ícones que ficam DIRETO sobre o fundo da tela.
  /// No tema claro devolve [lightModeColor] (o verde escuro que a tela já usava);
  /// no escuro, branco.
  Color onBackground([Color lightModeColor = AppColors.primaryDark]) {
    return isDarkBackground ? AppColors.textOnPrimary : lightModeColor;
  }
}
