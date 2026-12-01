import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/animals_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/farm_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/notifier_scope.dart';
import 'providers/planting_provider.dart';
import 'providers/settings_provider.dart';
import 'repositories/repositories.dart';

/// Raiz do app: tema (claro, escuro ou do sistema), localização em português e o
/// `go_router`. Expõe os providers para toda a árvore de widgets.
class YouFarmApp extends StatefulWidget {
  const YouFarmApp({
    super.key,
    required this.auth,
    required this.animals,
    required this.finance,
    required this.farms,
    required this.planting,
    required this.settings,
    required this.repositories,
  });

  final AuthProvider auth;
  final AnimalsProvider animals;
  final FinanceProvider finance;
  final FarmProvider farms;
  final PlantingProvider planting;
  final SettingsProvider settings;
  final Repositories repositories;

  @override
  State<YouFarmApp> createState() => _YouFarmAppState();
}

class _YouFarmAppState extends State<YouFarmApp> {
  // Criado uma única vez: recriar o router a cada build perderia a navegação.
  late final GoRouter _router = AppRouter.create(widget.auth);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepositoryScope(
      repositories: widget.repositories,
      child: AuthScope(
        auth: widget.auth,
        child: NotifierScope<AnimalsProvider>(
          provider: widget.animals,
          child: NotifierScope<FinanceProvider>(
            provider: widget.finance,
            child: NotifierScope<FarmProvider>(
              provider: widget.farms,
              child: NotifierScope<PlantingProvider>(
                provider: widget.planting,
                child: NotifierScope<SettingsProvider>(
                  provider: widget.settings,
                  // Só o MaterialApp reconstrói ao trocar o tema; o router é o mesmo.
                  child: ListenableBuilder(
                    listenable: widget.settings,
                    builder: (context, _) => MaterialApp.router(
                      title: 'YouFarm',
                      debugShowCheckedModeBanner: false,
                      theme: AppTheme.light,
                      darkTheme: AppTheme.dark,
                      themeMode: widget.settings.themeMode,
                      routerConfig: _router,
                      locale: const Locale('pt', 'BR'),
                      supportedLocales: const [Locale('pt', 'BR')],
                      localizationsDelegates: GlobalMaterialLocalizations.delegates,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
