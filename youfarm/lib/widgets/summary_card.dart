import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/format_utils.dart';

/// Card de métrica do YouFarm: ícone circular, título, valor em destaque e,
/// opcionalmente, a variação percentual em relação a um período anterior.
///
/// ```dart
/// SummaryCard(
///   title: 'Lucro do mês',
///   value: 'R\$ 12.067,42',
///   icon: Icons.attach_money,
///   variation: 19,                                // +19% (verde)
///   variationLabel: 'em relação ao mês anterior',
/// )
/// SummaryCard(
///   title: 'Gastos do mês',
///   value: 'R\$ 8.550,00',
///   icon: Icons.shopping_cart,
///   iconColor: AppColors.expense,
///   variation: -12,
///   positiveIsGood: false,                        // queda de gasto é bom (verde)
/// )
/// SummaryCard(title: 'Animais', value: '12', subtitle: 'Cabeças', icon: Icons.pets)
/// ```
///
/// - [value] já vem formatado (o card não conhece moeda nem unidade).
/// - [variation] é um percentual (`19` = +19%). Seta, sinal e cor são automáticos:
///   verde quando a mudança é boa, vermelha quando é ruim, cinza quando é zero.
///   Use [positiveIsGood] `false` para métricas em que subir é ruim (gastos).
/// - [isLoading] mostra um esqueleto no lugar do valor (enquanto o provider carrega).
/// - [onTap] torna o card clicável (efeito de toque e semântica de botão).
class SummaryCard extends StatelessWidget {
  const SummaryCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.iconColor = AppColors.primary,
    this.subtitle,
    this.variation,
    this.variationLabel,
    this.positiveIsGood = true,
    this.backgroundColor = AppColors.card,
    this.compact = false,
    this.isLoading = false,
    this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;

  /// Cor do ícone (o fundo do círculo é a mesma cor, bem clara).
  final Color iconColor;

  /// Texto pequeno abaixo do valor (ex.: "Cabeças").
  final String? subtitle;

  /// Variação percentual (`19` = +19%, `-12` = -12%). Nulo oculta a variação.
  final double? variation;

  /// Complemento da variação (ex.: "em relação ao mês anterior").
  final String? variationLabel;

  /// `true`: aumento é bom (lucro). `false`: aumento é ruim (gastos).
  final bool positiveIsGood;

  /// Branco por padrão. Use `AppColors.inputFill` para cards dentro de outro card.
  final Color backgroundColor;

  /// Versão menor (raio 12, espaçamentos e fontes reduzidos) para grades densas.
  final bool compact;

  final bool isLoading;
  final VoidCallback? onTap;

  _Tone? get _tone {
    final v = variation;
    if (v == null) return null;
    final rounded = FormatUtils.roundPercent(v);
    if (rounded == 0) return _Tone.neutral;
    return (rounded > 0) == positiveIsGood ? _Tone.good : _Tone.bad;
  }

  /// Frase lida por leitores de tela, no lugar dos textos soltos do card.
  String get _semanticsLabel {
    final buffer = StringBuffer('$title: $value');
    if (subtitle != null) buffer.write(', $subtitle');
    final v = variation;
    if (v != null) {
      final rounded = FormatUtils.roundPercent(v);
      if (rounded == 0) {
        buffer.write(', sem variação');
      } else {
        final amount = FormatUtils.percentChange(rounded.abs()).replaceFirst('+', '');
        buffer.write(', ${rounded > 0 ? 'aumento' : 'queda'} de $amount');
      }
      if (variationLabel != null) buffer.write(' $variationLabel');
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(compact ? 12 : AppRadius.card);
    final circle = compact ? 30.0 : 38.0;
    final tone = _tone;

    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: circle,
          height: circle,
          decoration: BoxDecoration(shape: BoxShape.circle, color: iconColor.withAlpha(30)),
          child: Icon(icon, size: compact ? 16 : 19, color: iconColor),
        ),
        SizedBox(width: compact ? 8 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.labelSmall),
              const SizedBox(height: 2),
              if (isLoading) ...[
                _Skeleton(width: 84, height: compact ? 16 : 20),
                const SizedBox(height: 6),
                const _Skeleton(width: 56, height: 8),
              ] else ...[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: theme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: compact ? 15 : 20,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (subtitle != null)
                  Text(subtitle!, style: theme.labelSmall?.copyWith(fontSize: 9)),
                if (tone != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: _VariationRow(variation: variation!, tone: tone, label: variationLabel),
                  ),
              ],
            ],
          ),
        ),
      ],
    );

    final card = Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: radius,
        boxShadow: AppShadows.card,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: EdgeInsets.all(compact ? 10 : 14), child: body),
        ),
      ),
    );

    return Semantics(
      container: true,
      excludeSemantics: true,
      button: onTap != null,
      label: _semanticsLabel,
      child: card,
    );
  }
}

enum _Tone { good, bad, neutral }

/// Seta + percentual + complemento, na cor correspondente ao tom da variação.
class _VariationRow extends StatelessWidget {
  const _VariationRow({required this.variation, required this.tone, this.label});

  final double variation;
  final _Tone tone;
  final String? label;

  Color get _color {
    switch (tone) {
      case _Tone.good:
        return AppColors.income;
      case _Tone.bad:
        return AppColors.expense;
      case _Tone.neutral:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rounded = FormatUtils.roundPercent(variation);
    final arrow = rounded > 0
        ? Icons.arrow_upward
        : rounded < 0
            ? Icons.arrow_downward
            : Icons.remove;

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(arrow, size: 12, color: _color),
            const SizedBox(width: 2),
            Text(
              FormatUtils.percentChange(variation),
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _color),
            ),
          ],
        ),
        if (label != null)
          Text(label!, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontSize: 9)),
      ],
    );
  }
}

/// Barrinha cinza que ocupa o lugar do conteúdo enquanto carrega.
class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.divider,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}
