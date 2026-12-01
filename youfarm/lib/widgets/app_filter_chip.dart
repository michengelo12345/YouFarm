import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Botão de filtro (chip) do YouFarm: branco quando inativo e verde escuro quando
/// selecionado. Use em linhas rolável de filtros (espécie, status, estágio...).
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
        showCheckmark: false,
        selectedColor: AppColors.primaryDark,
        backgroundColor: AppColors.card,
        labelStyle: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: selected ? AppColors.textOnPrimary : AppColors.primaryDark,
        ),
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
