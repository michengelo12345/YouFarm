import '../core/utils/json_utils.dart';
import '../models/financeiro.dart';
import 'base_repository.dart';
import 'paged_result.dart';

/// Receitas e despesas da fazenda.
class FinanceiroRepository extends BaseRepository {
  FinanceiroRepository(super.api);

  static const Map<String, String> _fieldLabels = {
    'tipo': 'Tipo',
    'descricao': 'Descrição',
    'categoria': 'Categoria',
    'valor': 'Valor',
    'data': 'Data',
  };

  /// Uma página de lançamentos, do mais recente para o mais antigo.
  /// [de] e [ate] filtram pela data do lançamento (inclusive).
  Future<PagedResult<Financeiro>> listarLancamentos({
    TipoFinanceiro? tipo,
    String? categoria,
    DateTime? de,
    DateTime? ate,
    int limit = 50,
    int offset = 0,
  }) {
    return guard(
      () async {
        if (de != null && ate != null && ate.isBefore(de)) {
          throw invalid('A data final não pode ser anterior à data inicial.');
        }
        final res = await api.get(
          '/financeiro',
          queryParameters: <String, dynamic>{
            'limit': limit,
            'offset': offset,
            if (tipo != null) 'tipo': tipo.label,
            if (categoria != null && categoria.trim().isNotEmpty) 'categoria': categoria.trim(),
            if (de != null) 'from': JsonUtils.formatDate(de),
            if (ate != null) 'to': JsonUtils.formatDate(ate),
          },
        );
        return parsePage(res, Financeiro.fromJson);
      },
      fieldLabels: _fieldLabels,
    );
  }

  /// Todos os lançamentos do período (percorre as páginas automaticamente).
  /// Útil para os gráficos dos últimos meses.
  Future<List<Financeiro>> listarTodosLancamentos({
    TipoFinanceiro? tipo,
    String? categoria,
    DateTime? de,
    DateTime? ate,
  }) {
    return collectAll(
      (offset) => listarLancamentos(
        tipo: tipo,
        categoria: categoria,
        de: de,
        ate: ate,
        limit: 200,
        offset: offset,
      ),
    );
  }

  /// Registra uma receita ou despesa e devolve o lançamento salvo.
  ///
  /// `Fazenda_idFazenda` e o usuário autor não são enviados: o servidor usa os
  /// do token.
  Future<Financeiro> adicionarLancamento(Financeiro lancamento) {
    return guard(
      () async {
        if (lancamento.descricao.trim().isEmpty) throw invalid('Informe a descrição do lançamento.');
        if (lancamento.valor <= 0) throw invalid('Informe um valor maior que zero.');

        final categoria = lancamento.categoria?.trim();
        final res = await api.post(
          '/financeiro',
          data: <String, dynamic>{
            'tipo': lancamento.tipo.label,
            'descricao': lancamento.descricao.trim(),
            if (categoria != null && categoria.isNotEmpty) 'categoria': categoria,
            'valor': lancamento.valor,
            'data': JsonUtils.formatDate(lancamento.data),
          },
        );
        return Financeiro.fromJson(objectData(res));
      },
      fieldLabels: _fieldLabels,
    );
  }
}
