import 'package:flutter/widgets.dart';

import '../core/network/api_client.dart';
import 'animais_repository.dart';
import 'auth_repository.dart';
import 'fazenda_repository.dart';
import 'financeiro_repository.dart';
import 'plantio_repository.dart';
import 'vacinacao_repository.dart';

/// Reúne os repositórios do app, todos compartilhando o mesmo [ApiClient]
/// (e, portanto, os mesmos tokens e a mesma renovação de sessão).
class Repositories {
  Repositories(ApiClient api)
      : auth = AuthRepository(api),
        animais = AnimaisRepository(api),
        fazenda = FazendaRepository(api),
        plantio = PlantioRepository(api),
        vacinacao = VacinacaoRepository(api),
        financeiro = FinanceiroRepository(api);

  final AuthRepository auth;
  final AnimaisRepository animais;
  final FazendaRepository fazenda;
  final PlantioRepository plantio;
  final VacinacaoRepository vacinacao;
  final FinanceiroRepository financeiro;
}

/// Disponibiliza os [Repositories] para as telas:
/// `RepositoryScope.of(context).animais.listarAnimais()`.
class RepositoryScope extends InheritedWidget {
  const RepositoryScope({
    super.key,
    required this.repositories,
    required super.child,
  });

  final Repositories repositories;

  static Repositories of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<RepositoryScope>();
    assert(scope != null, 'RepositoryScope não encontrado. Envolva o app com RepositoryScope.');
    return scope!.repositories;
  }

  @override
  bool updateShouldNotify(RepositoryScope oldWidget) => repositories != oldWidget.repositories;
}
