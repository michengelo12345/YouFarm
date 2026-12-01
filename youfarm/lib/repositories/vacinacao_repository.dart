import '../core/utils/json_utils.dart';
import '../models/carteira_vacinacao.dart';
import '../models/vacinacao_item.dart';
import 'base_repository.dart';

/// Carteira de vacinação dos animais.
class VacinacaoRepository extends BaseRepository {
  VacinacaoRepository(super.api);

  static const Map<String, String> _fieldLabels = {
    'Medicamento_idMedicamento': 'Medicamento',
    'data_aplicacao': 'Data de aplicação',
    'proxima_dose': 'Próxima dose',
    'observacoes': 'Observações',
  };

  /// Histórico do animal, da aplicação mais recente para a mais antiga.
  Future<List<VacinacaoItem>> listarVacinasPorAnimal(int animalId) {
    return guard(
      () async {
        final res = await api.get('/animais/$animalId/vacinacoes');
        return listData(res).map(VacinacaoItem.fromJson).toList();
      },
      byStatus: const {404: 'Animal não encontrado.'},
    );
  }

  /// Doses atrasadas e a vencer nos próximos [dias] (toda a fazenda), da mais
  /// urgente para a menos urgente. Não repete doses já substituídas por uma
  /// aplicação mais recente do mesmo medicamento no mesmo animal.
  Future<List<VacinacaoItem>> listarProximasDoses({int dias = 30}) {
    return guard(() async {
      final res = await api.get(
        '/vacinacoes/proximas',
        queryParameters: <String, dynamic>{'dias': dias},
      );
      return listData(res).map(VacinacaoItem.fromJson).toList();
    });
  }

  /// Registra uma aplicação na carteira do animal `vacina.animaisId` e devolve
  /// o registro salvo (já com o nome do medicamento).
  Future<VacinacaoItem> registrarVacina(CarteiraVacinacao vacina) {
    return guard(
      () async {
        if (vacina.medicamentoIdMedicamento <= 0) throw invalid('Selecione o medicamento.');
        final proxima = vacina.proximaDose;
        if (proxima != null && proxima.isBefore(_semHora(vacina.dataAplicacao))) {
          throw invalid('A próxima dose não pode ser anterior à data de aplicação.');
        }

        final observacoes = vacina.observacoes?.trim();
        final res = await api.post(
          '/animais/${vacina.animaisId}/vacinacoes',
          data: <String, dynamic>{
            'Medicamento_idMedicamento': vacina.medicamentoIdMedicamento,
            'data_aplicacao': JsonUtils.formatDate(vacina.dataAplicacao),
            'proxima_dose': JsonUtils.formatDate(proxima),
            if (observacoes != null && observacoes.isNotEmpty) 'observacoes': observacoes,
          },
        );
        return VacinacaoItem.fromJson(objectData(res));
      },
      byCode: const {'INVALID_REFERENCE': 'Medicamento inválido. Escolha um da lista.'},
      byStatus: const {404: 'Animal não encontrado.'},
      fieldLabels: _fieldLabels,
    );
  }

  static DateTime _semHora(DateTime d) => DateTime(d.year, d.month, d.day);
}
