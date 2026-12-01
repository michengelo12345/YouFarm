import '../core/utils/json_utils.dart';

/// Tabela `estoque`.
class Estoque {
  final int? idEstoque;
  final String nomeItem;
  final String? tipo;

  /// Quantidade em [unidade] (DECIMAL(10,2), nunca negativa).
  final double quantidade;

  /// Ex.: kg, L, sacos.
  final String? unidade;
  final int fazendaIdFazenda;

  const Estoque({
    this.idEstoque,
    required this.nomeItem,
    this.tipo,
    this.quantidade = 0,
    this.unidade,
    required this.fazendaIdFazenda,
  });

  factory Estoque.fromJson(Map<String, dynamic> json) {
    return Estoque(
      idEstoque: JsonUtils.parseInt(json['idestoque']),
      nomeItem: JsonUtils.parseString(json['nome_item']) ?? '',
      tipo: JsonUtils.parseString(json['tipo']),
      quantidade: JsonUtils.parseDouble(json['quantidade']) ?? 0,
      unidade: JsonUtils.parseString(json['unidade']),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (idEstoque != null) 'idestoque': idEstoque,
      'nome_item': nomeItem,
      'tipo': tipo,
      'quantidade': quantidade,
      'unidade': unidade,
      'Fazenda_idFazenda': fazendaIdFazenda,
    };
  }

  /// O item acabou (quantidade zerada).
  bool get acabou => quantidade <= 0;

  Estoque copyWith({
    int? idEstoque,
    String? nomeItem,
    String? tipo,
    double? quantidade,
    String? unidade,
    int? fazendaIdFazenda,
  }) {
    return Estoque(
      idEstoque: idEstoque ?? this.idEstoque,
      nomeItem: nomeItem ?? this.nomeItem,
      tipo: tipo ?? this.tipo,
      quantidade: quantidade ?? this.quantidade,
      unidade: unidade ?? this.unidade,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
    );
  }
}
