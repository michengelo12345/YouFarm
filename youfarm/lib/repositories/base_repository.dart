import 'package:dio/dio.dart' show Response;

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import 'paged_result.dart';

/// Base dos repositórios: acesso ao [ApiClient], leitura segura das respostas
/// e tratamento de erros.
///
/// Regra de ouro: **só [ApiException] sai de um repositório**. A UI precisa
/// tratar apenas esse tipo, e `e.message` (ou `e.fullMessage`) já vem em
/// português, pronta para exibir.
abstract class BaseRepository {
  BaseRepository(this.api);

  final ApiClient api;

  static const ApiException _unexpectedResponse = ApiException(
    type: ApiErrorType.unknown,
    message: 'O servidor enviou uma resposta inesperada. Tente novamente.',
  );

  /// Executa [action] e padroniza qualquer falha.
  ///
  /// - [ApiException] (rede, timeout, 4xx, 5xx...): repassada, com a mensagem
  ///   trocada por uma específica do contexto quando houver, na ordem:
  ///   1. [byCode]: pelo código da API (ex.: `EMAIL_IN_USE`);
  ///   2. [byStatus]: pelo status HTTP (ex.: 404);
  ///   3. erro de validação (400) com campos: monta "Nome é obrigatório" usando
  ///      [fieldLabels] (nome do campo na API -> rótulo exibido ao usuário).
  /// - Resposta fora do formato esperado ([FormatException]/[TypeError] ao ler o
  ///   JSON): vira [ApiException] com mensagem genérica.
  /// - Qualquer outro erro é bug de programação e segue sem ser disfarçado.
  Future<T> guard<T>(
    Future<T> Function() action, {
    Map<String, String> byCode = const {},
    Map<int, String> byStatus = const {},
    Map<String, String> fieldLabels = const {},
  }) async {
    try {
      return await action();
    } on ApiException catch (e, stack) {
      Error.throwWithStackTrace(_friendly(e, byCode, byStatus, fieldLabels), stack);
    } on FormatException catch (_, stack) {
      Error.throwWithStackTrace(_unexpectedResponse, stack);
    } on TypeError catch (_, stack) {
      Error.throwWithStackTrace(_unexpectedResponse, stack);
    }
  }

  ApiException _friendly(
    ApiException e,
    Map<String, String> byCode,
    Map<int, String> byStatus,
    Map<String, String> fieldLabels,
  ) {
    final codeMessage = byCode[e.code];
    if (codeMessage != null) return e.withMessage(codeMessage);

    final statusMessage = byStatus[e.statusCode];
    if (statusMessage != null) return e.withMessage(statusMessage);

    if (e.type == ApiErrorType.validation && e.fieldErrors.isNotEmpty) {
      final lines = e.fieldErrors.map((f) {
        final label = fieldLabels[f.field] ?? f.field;
        return '$label ${f.message}';
      });
      return e.withMessage(lines.join('\n'), hasDetails: true);
    }
    return e;
  }

  /// Erro de validação feito no próprio app (antes de chamar a API).
  ApiException invalid(String message) {
    return ApiException(type: ApiErrorType.validation, message: message);
  }

  // ---------------------- Leitura das respostas ----------------------

  /// Corpo da resposta como objeto JSON.
  Map<String, dynamic> bodyMap(Response<dynamic> response) => asMap(response.data);

  /// Converte um valor dinâmico em `Map<String, dynamic>` (ou lança [FormatException]).
  Map<String, dynamic> asMap(dynamic value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const FormatException('Esperava um objeto JSON');
  }

  /// `{ "data": { ... } }` -> o objeto de `data`.
  Map<String, dynamic> objectData(Response<dynamic> response) {
    return asMap(bodyMap(response)['data']);
  }

  /// `{ "data": [ ... ] }` -> lista de objetos.
  List<Map<String, dynamic>> listData(Response<dynamic> response) {
    final data = bodyMap(response)['data'];
    if (data is! List) throw const FormatException('Esperava uma lista em "data"');
    return data.map(asMap).toList();
  }

  /// `{ "data": [...], "meta": {...} }` -> [PagedResult].
  PagedResult<T> parsePage<T>(
    Response<dynamic> response,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    final body = bodyMap(response);
    final items = listData(response).map(fromJson).toList();
    final meta = body['meta'] is Map ? asMap(body['meta']) : const <String, dynamic>{};
    return PagedResult<T>(
      items: items,
      total: _asInt(meta['total']) ?? items.length,
      limit: _asInt(meta['limit']) ?? items.length,
      offset: _asInt(meta['offset']) ?? 0,
    );
  }

  /// Percorre todas as páginas de uma listagem e junta os itens.
  /// [maxPages] evita loop infinito caso o servidor se comporte mal.
  Future<List<T>> collectAll<T>(
    Future<PagedResult<T>> Function(int offset) fetchPage, {
    int maxPages = 50,
  }) async {
    final all = <T>[];
    var offset = 0;
    for (var i = 0; i < maxPages; i++) {
      final page = await fetchPage(offset);
      all.addAll(page.items);
      if (!page.hasMore || page.items.isEmpty) break;
      offset = page.nextOffset;
    }
    return all;
  }

  static int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value');
  }
}
