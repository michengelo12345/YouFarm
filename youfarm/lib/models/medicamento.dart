import '../core/utils/json_utils.dart';

/// Tabela `medicamento`.
///
/// `Fazenda_idFazenda` é opcional: `null` indica um item do catálogo global
/// (visível a todas as fazendas e somente leitura); com valor, o medicamento
/// pertence àquela fazenda e pode ser editado por ela.
class Medicamento {
  final int? idMedicamento;
  final String nome;
  final String? tipo;
  final int? fazendaIdFazenda;

  const Medicamento({
    this.idMedicamento,
    required this.nome,
    this.tipo,
    this.fazendaIdFazenda,
  });

  factory Medicamento.fromJson(Map<String, dynamic> json) {
    return Medicamento(
      idMedicamento: JsonUtils.parseInt(json['idMedicamento']),
      nome: JsonUtils.parseString(json['nome']) ?? '',
      tipo: JsonUtils.parseString(json['tipo']),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (idMedicamento != null) 'idMedicamento': idMedicamento,
      'nome': nome,
      'tipo': tipo,
      'Fazenda_idFazenda': fazendaIdFazenda,
    };
  }

  /// Faz parte do catálogo global (não pode ser editado nem excluído).
  bool get isGlobal => fazendaIdFazenda == null;

  Medicamento copyWith({
    int? idMedicamento,
    String? nome,
    String? tipo,
    int? fazendaIdFazenda,
  }) {
    return Medicamento(
      idMedicamento: idMedicamento ?? this.idMedicamento,
      nome: nome ?? this.nome,
      tipo: tipo ?? this.tipo,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
    );
  }
}
