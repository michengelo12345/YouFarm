import '../core/utils/json_utils.dart';
import '../models/animais.dart';
import 'base_repository.dart';
import 'paged_result.dart';

/// Animais da fazenda do usuário logado (a fazenda vem do token, no servidor).
class AnimaisRepository extends BaseRepository {
  AnimaisRepository(super.api);

  static const Map<String, String> _fieldLabels = {
    'nome': 'Nome',
    'especie': 'Espécie',
    'dataNasc': 'Data de nascimento',
    'data_compra': 'Data de compra',
    'raca': 'Raça',
    'peso': 'Peso',
    'status': 'Status',
    'foto_url': 'Foto',
    'observacoes': 'Observações',
  };

  /// Uma página de animais, com filtros opcionais. O servidor limita [limit] a 200.
  Future<PagedResult<Animais>> listarAnimais({
    String? especie,
    StatusAnimal? status,
    int limit = 50,
    int offset = 0,
  }) {
    return guard(
      () async {
        final res = await api.get(
          '/animais',
          queryParameters: <String, dynamic>{
            'limit': limit,
            'offset': offset,
            if (especie != null && especie.trim().isNotEmpty) 'especie': especie.trim(),
            if (status != null && status != StatusAnimal.desconhecido) 'status': status.label,
          },
        );
        return parsePage(res, Animais.fromJson);
      },
      fieldLabels: _fieldLabels,
    );
  }

  /// Todos os animais (percorre as páginas automaticamente).
  Future<List<Animais>> listarTodosAnimais({String? especie, StatusAnimal? status}) {
    return collectAll(
      (offset) => listarAnimais(especie: especie, status: status, limit: 200, offset: offset),
    );
  }

  Future<Animais> obterPorId(int id) {
    return guard(
      () async {
        final res = await api.get('/animais/$id');
        return Animais.fromJson(objectData(res));
      },
      byStatus: const {404: 'Animal não encontrado.'},
    );
  }

  /// Cria (quando `animal.id` é nulo) ou atualiza o animal e devolve o registro salvo.
  ///
  /// `Fazenda_idFazenda` não é enviado: o servidor usa sempre a fazenda do token.
  /// Na atualização, o envio é completo: campos opcionais nulos limpam o valor.
  Future<Animais> salvarAnimal(Animais animal) {
    return guard(
      () async {
        if (animal.nome.trim().isEmpty) throw invalid('Informe o nome ou a identificação do animal.');
        if (animal.especie.trim().isEmpty) throw invalid('Informe a espécie do animal.');
        final peso = animal.peso;
        if (peso != null && peso < 0) throw invalid('O peso não pode ser negativo.');

        final body = <String, dynamic>{
          'nome': animal.nome.trim(),
          'especie': animal.especie.trim(),
          'dataNasc': JsonUtils.formatDate(animal.dataNasc),
          'data_compra': JsonUtils.formatDate(animal.dataCompra),
          'raca': animal.raca?.trim(),
          'peso': peso,
          if (animal.status != StatusAnimal.desconhecido) 'status': animal.status.label,
          'foto_url': animal.fotoUrl,
          'observacoes': animal.observacoes?.trim(),
        };

        final id = animal.id;
        final res = id == null
            ? await api.post('/animais', data: body)
            : await api.put('/animais/$id', data: body);
        return Animais.fromJson(objectData(res));
      },
      byStatus: const {404: 'Animal não encontrado. Ele pode ter sido excluído.'},
      fieldLabels: _fieldLabels,
    );
  }

  /// Exclui o animal (as vacinações dele são removidas junto).
  Future<void> excluirAnimal(int id) {
    return guard(
      () async {
        await api.delete('/animais/$id');
      },
      byStatus: const {
        404: 'Animal não encontrado ou já excluído.',
        409: 'Este animal possui registros vinculados e não pode ser excluído.',
      },
    );
  }
}
