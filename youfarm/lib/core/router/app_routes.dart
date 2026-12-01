/// Caminhos das rotas do YouFarm (um único lugar para evitar strings soltas).
class AppRoutes {
  AppRoutes._();

  // Públicas (sem login)
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String register = '/register';

  // Exige login, mas ainda sem fazenda
  static const String farmSelect = '/farm-select';

  // As 4 abas principais (exigem login e fazenda)
  static const String home = '/home';
  static const String animals = '/animals';
  static const String finance = '/finance';
  static const String profile = '/profile';

  // Telas secundárias (sem a barra inferior, com seta de voltar)
  static const String settings = '/settings';

  /// Plantio mora na aba "Plantio e animais" (índice 1), junto de /animals.
  static const String planting = '/planting';

  /// Rotas que pertencem a uma aba sem fazer parte de [tabs] (caminho -> índice).
  static const Map<String, int> tabAliases = {planting: 1};

  /// Detalhes de um animal (aba Animais): `/animals/12`.
  static String animalDetail(int id) => '$animals/$id';

  /// Tela de gastos: mesma rota de finanças com `?mode=gastos`.
  static const String financeGastos = '/finance?mode=gastos';

  /// Ordem das abas na barra inferior (índice = posição na `CustomBottomNav`).
  static const List<String> tabs = [home, animals, finance, profile];

  /// Rotas acessíveis sem estar logado.
  static const Set<String> publicRoutes = {welcome, login, register};
}
