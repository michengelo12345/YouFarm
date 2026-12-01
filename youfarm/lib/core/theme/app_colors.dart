import 'package:flutter/material.dart';

/// Paleta de cores do YouFarm, extraída dos mockups.
class AppColors {
  AppColors._();

  // Verdes da marca
  static const Color primary = Color(0xFF2E9D70); // headers, fundo das telas
  static const Color primaryLight = Color(0xFFD9F0E4); // trilhas de progresso, chips
  static const Color primaryDark = Color(0xFF1B4332); // botões primários
  static const Color primaryDeep = Color(0xFF113829); // variação mais escura

  // Superfícies
  static const Color background = primary; // design imersivo
  static const Color card = Color(0xFFFFFFFF);
  static const Color inputFill = Color(0xFFF1F3F2);
  static const Color divider = Color(0xFFE2E8E5);

  // Textos
  static const Color textPrimary = Color(0xFF1B4332);
  static const Color textSecondary = Color(0xFF5F6F68);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textHint = Color(0xFF9AA8A1);

  // Semânticas (Financeiro / status)
  static const Color income = Color(0xFF2E9D70);
  static const Color expense = Color(0xFFC62828);
  static const Color warning = Color(0xFFF4B400);
  static const Color success = Color(0xFF3DBE7F);
  static const Color danger = Color(0xFFD32F2F);

  // Sombra suave dos cards
  static const Color shadow = Color(0x26000000);
}
