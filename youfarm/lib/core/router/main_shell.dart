import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/custom_bottom_nav.dart';
import 'app_routes.dart';

/// Casca das 4 abas principais (Home, Animais, Financeiro, Perfil).
///
/// Usada como `ShellRoute.builder`: a [CustomBottomNav] fica fixa enquanto só o
/// [child] (a tela da aba) é trocado. A aba selecionada é deduzida da URL, então
/// subrotas como `/animals/123` continuam marcando "Animais".
class MainShell extends StatelessWidget {
  const MainShell({
    super.key,
    required this.location,
    required this.child,
  });

  /// Caminho atual (`state.uri.path`).
  final String location;

  /// Tela da aba atual, entregue pelo `ShellRoute`.
  final Widget child;

  /// Índice da aba para um caminho. Caminhos desconhecidos caem em Home (0).
  static int indexForLocation(String location) {
    for (var i = 0; i < AppRoutes.tabs.length; i++) {
      final tab = AppRoutes.tabs[i];
      if (location == tab || location.startsWith('$tab/')) return i;
    }
    for (final entry in AppRoutes.tabAliases.entries) {
      if (location == entry.key || location.startsWith('${entry.key}/')) return entry.value;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final index = indexForLocation(location);

    return PopScope(
      // Fora da Home, "voltar" leva à Home; na Home, sai do app. Se há uma tela
      // empilhada na aba (ex.: detalhe do animal), "voltar" a fecha normalmente.
      canPop: index == 0 || context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) context.go(AppRoutes.home);
      },
      child: Scaffold(
        body: child,
        bottomNavigationBar: CustomBottomNav(
          currentIndex: index,
          onTap: (i) => context.go(AppRoutes.tabs[i]),
        ),
      ),
    );
  }
}
