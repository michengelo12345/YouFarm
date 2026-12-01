import '../core/utils/json_utils.dart';

/// Tabela `fazenda`.
class Fazenda {
  final int? idFazenda;
  final String nome;
  final String? endereco;

  /// Tamanho em hectares (DECIMAL(10,2)).
  final double? tamanho;

  /// Gerada pelo servidor (DATETIME em UTC). Use `.toLocal()` para exibir.
  final DateTime? dataCriacao;

  const Fazenda({
    this.idFazenda,
    required this.nome,
    this.endereco,
    this.tamanho,
    this.dataCriacao,
  });

  factory Fazenda.fromJson(Map<String, dynamic> json) {
    return Fazenda(
      idFazenda: JsonUtils.parseInt(json['idFazenda']),
      nome: JsonUtils.parseString(json['nome']) ?? '',
      endereco: JsonUtils.parseString(json['endereco']),
      tamanho: JsonUtils.parseDouble(json['tamanho']),
      dataCriacao: JsonUtils.parseDateTime(json['data_criacao']),
    );
  }

  /// `data_criacao` é definida pelo servidor; se enviada, é ignorada.
  Map<String, dynamic> toJson() {
    return {
      if (idFazenda != null) 'idFazenda': idFazenda,
      'nome': nome,
      'endereco': endereco,
      'tamanho': tamanho,
      'data_criacao': JsonUtils.formatDateTime(dataCriacao),
    };
  }

  Fazenda copyWith({
    int? idFazenda,
    String? nome,
    String? endereco,
    double? tamanho,
    DateTime? dataCriacao,
  }) {
    return Fazenda(
      idFazenda: idFazenda ?? this.idFazenda,
      nome: nome ?? this.nome,
      endereco: endereco ?? this.endereco,
      tamanho: tamanho ?? this.tamanho,
      dataCriacao: dataCriacao ?? this.dataCriacao,
    );
  }
}
