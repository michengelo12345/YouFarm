import '../core/utils/json_utils.dart';
import 'carteira_vacinacao.dart';

/// Registro de vacinação/medicamento já com os nomes resolvidos.
///
/// A tabela `carteira_vacinacao` guarda só os ids; a API devolve, junto de cada
/// registro, `medicamento_nome` e `animal_nome` (via JOIN). Este modelo une os dois.
class VacinacaoItem {
  final CarteiraVacinacao registro;
  final String nomeMedicamento;
  final String? nomeAnimal;

  const VacinacaoItem({
    required this.registro,
    required this.nomeMedicamento,
    this.nomeAnimal,
  });

  factory VacinacaoItem.fromJson(Map<String, dynamic> json) {
    return VacinacaoItem(
      registro: CarteiraVacinacao.fromJson(json),
      nomeMedicamento: JsonUtils.parseString(json['medicamento_nome']) ?? 'Medicamento',
      nomeAnimal: JsonUtils.parseString(json['animal_nome']),
    );
  }
}
