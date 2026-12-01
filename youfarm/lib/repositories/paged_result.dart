/// Uma página de resultados de uma listagem da API
/// (`{ "data": [...], "meta": { "total", "limit", "offset" } }`).
class PagedResult<T> {
  const PagedResult({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });

  /// Itens desta página.
  final List<T> items;

  /// Total de registros que atendem ao filtro (todas as páginas).
  final int total;

  final int limit;
  final int offset;

  /// Há mais páginas depois desta.
  bool get hasMore => offset + items.length < total;

  /// `offset` a usar para buscar a próxima página.
  int get nextOffset => offset + items.length;

  bool get isEmpty => items.isEmpty;
}
