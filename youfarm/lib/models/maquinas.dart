import '../core/utils/json_utils.dart';

/// Tabela `maquinas`.
class Maquinas {
  final int? idMaquinas;
  final String nome;
  final String? combustivel;
  final String? pecasReposicao;
  final String? ferramentas;
  final int fazendaIdFazenda;

  const Maquinas({
    this.idMaquinas,
    required this.nome,
    this.combustivel,
    this.pecasReposicao,
    this.ferramentas,
    required this.fazendaIdFazenda,
  });

  factory Maquinas.fromJson(Map<String, dynamic> json) {
    return Maquinas(
      idMaquinas: JsonUtils.parseInt(json['idMaquinas']),
      nome: JsonUtils.parseString(json['nome']) ?? '',
      combustivel: JsonUtils.parseString(json['combustivel']),
      pecasReposicao: JsonUtils.parseString(json['pecas_reposicao']),
      ferramentas: JsonUtils.parseString(json['ferramentas']),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (idMaquinas != null) 'idMaquinas': idMaquinas,
      'nome': nome,
      'combustivel': combustivel,
      'pecas_reposicao': pecasReposicao,
      'ferramentas': ferramentas,
      'Fazenda_idFazenda': fazendaIdFazenda,
    };
  }

  Maquinas copyWith({
    int? idMaquinas,
    String? nome,
    String? combustivel,
    String? pecasReposicao,
    String? ferramentas,
    int? fazendaIdFazenda,
  }) {
    return Maquinas(
      idMaquinas: idMaquinas ?? this.idMaquinas,
      nome: nome ?? this.nome,
      combustivel: combustivel ?? this.combustivel,
      pecasReposicao: pecasReposicao ?? this.pecasReposicao,
      ferramentas: ferramentas ?? this.ferramentas,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
    );
  }
}
