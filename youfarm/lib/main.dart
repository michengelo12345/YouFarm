import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/storage/secure_storage.dart';
import 'providers/animals_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/farm_provider.dart';
import 'providers/finance_provider.dart';
import 'providers/planting_provider.dart';
import 'providers/settings_provider.dart';
import 'repositories/repositories.dart';

/// Inclui a licença da fonte Montserrat (SIL OFL) na página de licenças do app.
void _registerFontLicense() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(<String>['Montserrat'], text);
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Falha cedo, com mensagem clara, se API_URL estiver ausente ou insegura.
  AppConfig.ensureValid();
  _registerFontLicense();

  // As preferências são lidas ANTES do primeiro frame: o tema já nasce correto.
  final prefs = await SharedPreferences.getInstance();
  final settings = SettingsProvider(prefs: prefs);

  final api = ApiClient(storage: SecureStorage());
  final repositories = Repositories(api);

  final auth = AuthProvider(repository: repositories.auth);
  // Os providers de dados observam o `auth`: ao sair da conta ou trocar de
  // fazenda, limpam tudo.
  final animals = AnimalsProvider(
    repository: repositories.animais,
    vacinacaoRepository: repositories.vacinacao,
    auth: auth,
  );
  final finance = FinanceProvider(repository: repositories.financeiro, auth: auth);
  final farms = FarmProvider(repository: repositories.fazenda, auth: auth);
  final planting = PlantingProvider(repository: repositories.plantio, auth: auth);

  // Lê a sessão salva ANTES de desenhar a primeira tela: o redirect do router
  // precisa saber se há login para não piscar a tela errada.
  await auth.init();

  runApp(YouFarmApp(
    auth: auth,
    animals: animals,
    finance: finance,
    farms: farms,
    planting: planting,
    settings: settings,
    repositories: repositories,
  ));
}