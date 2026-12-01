import '../core/utils/json_utils.dart';
import '../models/plantio.dart';
import 'base_repository.dart';
import 'paged_result.dart';

/// Plantios (culturas) da fazenda ativa.
class PlantioRepository extends BaseRepository {
  PlantioRepository(super.api);

  static const Map<String, String> _fieldLabels = {
    'nome_cultura': 'Cultura',
    'area': 'Área',
    'data_plantio': 'Data de plantio',
    'data_colheita': 'Data de colheita',
    'foto_url': 'Foto',
  };

  static const String _datasInvalidas =
      'A data de colheita não pode ser anterior à data de plantio.';

  /// Uma página de plantios, do mais recente para o mais antigo.
  Future<PagedResult<Plantio>> listarPlantios({int limit = 50, int offset = 0}) {
    return guard(
      () async {
        final res = await api.get(
          '/plantio',
          queryParameters: <String, dynamic>{'limit': limit, 'offset': offset},
        );
        return parsePage(res, Plantio.fromJson);
      },
      fieldLabels: _fieldLabels,
    );
  }

  /// Todos os plantios (percorre as páginas automaticamente).
  Future<List<Plantio>> listarTodosPlantios() {
    return collectAll((offset) => listarPlantios(limit: 200, offset: offset));
  }

  /// Cria (id nulo) ou atualiza o plantio e devolve o registro salvo.
  /// `Fazenda_idFazenda` não é enviado: o servidor usa a fazenda do token.
  Future<Plantio> salvarPlantio(Plantio plantio) {
    return guard(
      () async {
        if (plantio.nomeCultura.trim().isEmpty) throw invalid('Informe a cultura.');
        final area = plantio.area;
        if (area != null && area < 0) throw invalid('A área não pode ser negativa.');
        final plantioEm = plantio.dataPlantio;
        final colheitaEm = plantio.dataColheita;
        if (plantioEm != null && colheitaEm != null && colheitaEm.isBefore(plantioEm)) {
          throw invalid(_datasInvalidas);
        }

        final body = <String, dynamic>{
          'nome_cultura': plantio.nomeCultura.trim(),
          'area': area,
          'data_plantio': JsonUtils.formatDate(plantioEm),
          'data_colheita': JsonUtils.formatDate(colheitaEm),
          'foto_url': plantio.fotoUrl,
        };

        final id = plantio.idPlantio;
        final res = id == null
            ? await api.post('/plantio', data: body)
            : await api.put('/plantio/$id', data: body);
        return Plantio.fromJson(objectData(res));
      },
      byCode: const {'CONSTRAINT_VIOLATED': _datasInvalidas},
      byStatus: const {404: 'Plantio não encontrado. Ele pode ter sido excluído.'},
      fieldLabels: _fieldLabels,
    );
  }

  Future<void> excluirPlantio(int id) {
    return guard(
      () async {
        await api.delete('/plantio/$id');
      },
      byStatus: const {404: 'Plantio não encontrado ou já excluído.'},
    );
  }
}
