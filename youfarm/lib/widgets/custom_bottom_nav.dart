import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Barra inferior do YouFarm: Home, Plantio/Animais, Financeiro e Perfil.
class CustomBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const List<IconData> _icons = [
    Icons.home_rounded,
    Icons.agriculture,
    Icons.paid,
    Icons.account_circle,
  ];

  static const List<String> _labels = [
    'Início',
    'Plantio e animais',
    'Financeiro',
    'Perfil',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.primaryDark,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            children: List.generate(_icons.length, (i) {
              final selected = i == currentIndex;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: selected,
                  label: _labels[i],
                  child: InkResponse(
                    onTap: () => onTap(i),
                    child: Icon(
                      _icons[i],
                      size: selected ? 28 : 26,
                      color: selected
                          ? AppColors.textOnPrimary
                          : const Color(0x99FFFFFF),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
