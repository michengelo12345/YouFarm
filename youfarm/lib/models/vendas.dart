import '../core/utils/json_utils.dart';

/// Tabela `vendas`.
class Vendas {
  final int? idVendas;
  final String produto;

  /// Quantidade vendida (DECIMAL(10,2)).
  final double quantidade;

  /// Valor total da venda em reais (DECIMAL(12,2)).
  final double valor;
  final DateTime data;
  final int fazendaIdFazenda;

  const Vendas({
    this.idVendas,
    required this.produto,
    required this.quantidade,
    required this.valor,
    required this.data,
    required this.fazendaIdFazenda,
  });

  factory Vendas.fromJson(Map<String, dynamic> json) {
    return Vendas(
      idVendas: JsonUtils.parseInt(json['idvendas']),
      produto: JsonUtils.parseString(json['produto']) ?? '',
      quantidade: JsonUtils.parseDouble(json['quantidade']) ?? 0,
      valor: JsonUtils.parseDouble(json['valor']) ?? 0,
      data: JsonUtils.parseDate(json['data']) ?? DateTime.now(),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (idVendas != null) 'idvendas': idVendas,
      'produto': produto,
      'quantidade': quantidade,
      'valor': valor,
      'data': JsonUtils.formatDate(data),
      'Fazenda_idFazenda': fazendaIdFazenda,
    };
  }

  /// Preço por unidade (`valor / quantidade`). `null` se a quantidade for zero.
  double? get valorUnitario => quantidade > 0 ? valor / quantidade : null;

  Vendas copyWith({
    int? idVendas,
    String? produto,
    double? quantidade,
    double? valor,
    DateTime? data,
    int? fazendaIdFazenda,
  }) {
    return Vendas(
      idVendas: idVendas ?? this.idVendas,
      produto: produto ?? this.produto,
      quantidade: quantidade ?? this.quantidade,
      valor: valor ?? this.valor,
      data: data ?? this.data,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
    );
  }
}
