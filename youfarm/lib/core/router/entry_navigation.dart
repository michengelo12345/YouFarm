import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'app_routes.dart';

extension EntryNavigation on BuildContext {
  /// Volta à tela anterior. Se não houver (ex.: chegou ao /login por um logout),
  /// vai para /welcome.
  void backOrWelcome() {
    final context = this;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.welcome);
    }
  }

  /// Volta à tela anterior. Se não houver (ex.: abriu por link direto), vai para /home.
  void backOrHome() {
    final context = this;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }
}
