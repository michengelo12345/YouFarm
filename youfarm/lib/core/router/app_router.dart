import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../providers/auth_provider.dart';
import '../../screens/animals_screen.dart';
import '../../screens/farm_select_screen.dart';
import '../../models/finance_summary.dart';
import '../../screens/cow_detail_screen.dart';
import '../../screens/finance_screen.dart';
import '../../screens/home_dashboard_screen.dart';
import '../../screens/login_screen.dart';
import '../../screens/planting_screen.dart';
import '../../screens/profile_screen.dart';
import '../../screens/register_screen.dart';
import '../../screens/settings_screen.dart';
import '../../screens/welcome_screen.dart';
import '../theme/app_colors.dart';
import 'app_routes.dart';
import 'main_shell.dart';

/// Configuração do `go_router` do YouFarm.
///
/// Regras de acesso (em [redirectFor]):
/// - **Sem sessão** (sem token no armazenamento seguro): só /welcome, /login e
///   /register. Qualquer outra rota vai para /login.
/// - **Com sessão, sem fazenda:** só /farm-select (criar a fazenda).
/// - **Com sessão e fazenda:** abas principais. Telas de entrada (/welcome,
///   /login, /register) redirecionam para /home. /farm-select continua
///   acessível para trocar de fazenda ou cadastrar outra.
///
/// O `AuthProvider` é o `refreshListenable`: login, logout e sessão expirada
/// reavaliam o redirect sozinhos, sem precisar navegar manualmente.
class AppRouter {
  AppRouter._();

  static GoRouter create(AuthProvider auth) {
    return GoRouter(
      initialLocation: AppRoutes.welcome,
      debugLogDiagnostics: kDebugMode,
      refreshListenable: auth,
      redirect: (context, state) => redirectFor(auth, state.uri.path),
      errorBuilder: (context, state) => _NotFoundScreen(path: state.uri.path),
      routes: [
        // "/" não é uma tela: encaminha para a Home (o redirect global decide o resto).
        GoRoute(path: '/', redirect: (context, state) => AppRoutes.home),

        GoRoute(
          path: AppRoutes.welcome,
          builder: (context, state) => const WelcomeScreen(),
        ),
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: AppRoutes.register,
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: AppRoutes.farmSelect,
          builder: (context, state) => const FarmSelectScreen(),
        ),

        // Configurações abre por cima das abas (sem barra inferior), com seta de voltar.
        GoRoute(
          path: AppRoutes.settings,
          builder: (context, state) => const SettingsScreen(),
        ),

        // As 4 abas dividem a mesma barra inferior.
        ShellRoute(
          builder: (context, state, child) =>
              MainShell(location: state.uri.path, child: child),
          routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, state) => HomeDashboardScreen(
                onOpenSettings: () => context.push(AppRoutes.settings),
                onViewFinanceDetails: () => context.go(AppRoutes.finance),
                onNewAnimal: () => context.go(AppRoutes.animals),
                onNewPlanting: () => context.go(AppRoutes.planting),
                onOpenAnimal: (id) => context.push(AppRoutes.animalDetail(id)),
                onRegisterIncome: () => context.go(AppRoutes.finance),
                onRegisterExpense: () => context.go(AppRoutes.financeGastos),
              ),
            ),
            GoRoute(
              path: AppRoutes.animals,
              builder: (context, state) => AnimalsScreen(
                onSwitchToPlanting: () => context.go(AppRoutes.planting),
                onOpenAnimal: (id) => context.push(AppRoutes.animalDetail(id)),
              ),
            ),
            GoRoute(
              path: '${AppRoutes.animals}/:id',
              builder: (context, state) {
                final id = int.tryParse(state.pathParameters['id'] ?? '');
                if (id == null) return _NotFoundScreen(path: state.uri.path);
                return CowDetailScreen(
                  animalId: id,
                  onDeleted: () => context.go(AppRoutes.animals),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.planting,
              builder: (context, state) => PlantingScreen(
                onSwitchToAnimals: () => context.go(AppRoutes.animals),
              ),
            ),
            GoRoute(
              path: AppRoutes.finance,
              builder: (context, state) {
                final gastos = state.uri.queryParameters['mode'] == 'gastos';
                return FinanceScreen(
                  mode: gastos ? FinanceMode.gastos : FinanceMode.lucros,
                  onSwitchMode: () => context.go(
                    gastos ? AppRoutes.finance : AppRoutes.financeGastos,
                  ),
                  onOpenSettings: () => context.push(AppRoutes.settings),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.profile,
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    );
  }

  /// Decide para onde mandar o usuário. Retorna `null` para "ficar onde está".
  /// É uma função pura (só lê o [AuthProvider]), então é fácil de testar.
  @visibleForTesting
  static String? redirectFor(AuthProvider auth, String location) {
    // Sem a leitura inicial do armazenamento não dá para decidir. O `main()`
    // aguarda `auth.init()` antes do runApp, então isso só protege contra erro de uso.
    if (!auth.isInitialized) return null;

    final isPublic = AppRoutes.publicRoutes.contains(location);

    if (!auth.isAuthenticated) {
      return isPublic ? null : AppRoutes.login;
    }

    if (!auth.hasFarm) {
      return location == AppRoutes.farmSelect ? null : AppRoutes.farmSelect;
    }

    // Com fazenda ativa, /farm-select continua acessível (trocar de fazenda).
    if (isPublic) return AppRoutes.home;
    return null;
  }
}

class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.explore_off, size: 40, color: AppColors.primaryDark),
                    const SizedBox(height: 12),
                    Text(
                      'Página não encontrada',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(path, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.go(AppRoutes.home),
                      child: const Text('Voltar ao início'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
