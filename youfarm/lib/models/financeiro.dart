import '../core/utils/json_utils.dart';

/// Valores do ENUM `tipo` da tabela `financeiro`.
enum TipoFinanceiro {
  receita('Receita'),
  despesa('Despesa');

  const TipoFinanceiro(this.label);

  final String label;

  static TipoFinanceiro fromDb(String? value) {
    final v = (value ?? '').toLowerCase().trim();
    return v.startsWith('desp') || v.startsWith('gasto')
        ? TipoFinanceiro.despesa
        : TipoFinanceiro.receita;
  }
}

/// Tabela `financeiro`.
class Financeiro {
  final int? idFinanceiro;
  final TipoFinanceiro tipo;
  final String descricao;
  final String? categoria;
  final double valor;
  final DateTime data;
  final int fazendaIdFazenda;
  final int? usuarioIdUsuario;

  const Financeiro({
    this.idFinanceiro,
    required this.tipo,
    required this.descricao,
    this.categoria,
    required this.valor,
    required this.data,
    required this.fazendaIdFazenda,
    this.usuarioIdUsuario,
  });

  factory Financeiro.fromJson(Map<String, dynamic> json) {
    return Financeiro(
      idFinanceiro: JsonUtils.parseInt(json['idFinanceiro']),
      tipo: TipoFinanceiro.fromDb(json['tipo'] as String?),
      descricao: (json['descricao'] ?? '') as String,
      categoria: json['categoria'] as String?,
      // DECIMAL pode chegar como número ou como String.
      valor: JsonUtils.parseDouble(json['valor']) ?? 0,
      data: JsonUtils.parseDate(json['data']) ?? DateTime.now(),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']) ?? 0,
      usuarioIdUsuario: JsonUtils.parseInt(json['usuario_idusuario']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (idFinanceiro != null) 'idFinanceiro': idFinanceiro,
      'tipo': tipo.label,
      'descricao': descricao,
      'categoria': categoria,
      'valor': valor,
      'data': JsonUtils.formatDate(data),
      'Fazenda_idFazenda': fazendaIdFazenda,
      'usuario_idusuario': usuarioIdUsuario,
    };
  }

  Financeiro copyWith({
    int? idFinanceiro,
    TipoFinanceiro? tipo,
    String? descricao,
    String? categoria,
    double? valor,
    DateTime? data,
    int? fazendaIdFazenda,
    int? usuarioIdUsuario,
  }) {
    return Financeiro(
      idFinanceiro: idFinanceiro ?? this.idFinanceiro,
      tipo: tipo ?? this.tipo,
      descricao: descricao ?? this.descricao,
      categoria: categoria ?? this.categoria,
      valor: valor ?? this.valor,
      data: data ?? this.data,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
      usuarioIdUsuario: usuarioIdUsuario ?? this.usuarioIdUsuario,
    );
  }
}
