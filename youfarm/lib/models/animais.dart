import '../core/utils/json_utils.dart';

/// Valores do ENUM `status` da tabela `animais`.
///
/// O MER exibe `ENUM(...)` sem listar os valores; ajuste aqui se o seu
/// banco usar outros. O mockup mostra "Saudáveis" como status.
enum StatusAnimal {
  saudavel('Saudável'),
  doente('Doente'),
  emTratamento('Em tratamento'),
  vendido('Vendido'),
  falecido('Falecido'),
  desconhecido('Desconhecido');

  const StatusAnimal(this.label);

  /// Texto exibido na interface e gravado no banco.
  final String label;

  /// Converte o valor vindo do banco, ignorando acentos e maiúsculas.
  static StatusAnimal fromDb(String? value) {
    if (value == null) return StatusAnimal.desconhecido;
    final normalized = _normalize(value);
    for (final status in StatusAnimal.values) {
      if (_normalize(status.label) == normalized) return status;
    }
    return StatusAnimal.desconhecido;
  }

  static String _normalize(String s) => s
      .toLowerCase()
      .trim()
      .replaceAll(RegExp('[áàâã]'), 'a')
      .replaceAll(RegExp('[éê]'), 'e')
      .replaceAll('í', 'i')
      .replaceAll(RegExp('[óôõ]'), 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ç', 'c');
}

/// Tabela `animais`.
class Animais {
  final int? id;
  final String nome;
  final String especie;
  final DateTime? dataNasc;
  final DateTime? dataCompra;
  final String? raca;

  /// Peso em quilos (DECIMAL(7,2)).
  final double? peso;
  final StatusAnimal status;
  final String? fotoUrl;
  final String? observacoes;
  final int fazendaIdFazenda;

  const Animais({
    this.id,
    required this.nome,
    required this.especie,
    this.dataNasc,
    this.dataCompra,
    this.raca,
    this.peso,
    this.status = StatusAnimal.saudavel,
    this.fotoUrl,
    this.observacoes,
    required this.fazendaIdFazenda,
  });

  factory Animais.fromJson(Map<String, dynamic> json) {
    return Animais(
      id: JsonUtils.parseInt(json['id']),
      nome: JsonUtils.parseString(json['nome']) ?? '',
      especie: JsonUtils.parseString(json['especie']) ?? '',
      dataNasc: JsonUtils.parseDate(json['dataNasc']),
      dataCompra: JsonUtils.parseDate(json['data_compra']),
      raca: JsonUtils.parseString(json['raca']),
      peso: JsonUtils.parseDouble(json['peso']),
      status: StatusAnimal.fromDb(JsonUtils.parseString(json['status'])),
      fotoUrl: JsonUtils.parseString(json['foto_url']),
      observacoes: JsonUtils.parseString(json['observacoes']),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'nome': nome,
      'especie': especie,
      'dataNasc': JsonUtils.formatDate(dataNasc),
      'data_compra': JsonUtils.formatDate(dataCompra),
      'raca': raca,
      'peso': peso,
      'status': status.label,
      'foto_url': fotoUrl,
      'observacoes': observacoes,
      'Fazenda_idFazenda': fazendaIdFazenda,
    };
  }

  /// Idade em anos completos, ou `null` se não houver data de nascimento.
  int? get idadeEmAnos {
    final nascimento = dataNasc;
    if (nascimento == null) return null;
    final hoje = DateTime.now();
    var anos = hoje.year - nascimento.year;
    final fezAniversario = hoje.month > nascimento.month ||
        (hoje.month == nascimento.month && hoje.day >= nascimento.day);
    if (!fezAniversario) anos--;
    return anos < 0 ? 0 : anos;
  }

  /// Cópia com campos trocados. Atenção: não consegue LIMPAR um campo opcional
  /// (`copyWith(peso: null)` mantém o valor); para apagar, monte um `Animais` novo.
  Animais copyWith({
    int? id,
    String? nome,
    String? especie,
    DateTime? dataNasc,
    DateTime? dataCompra,
    String? raca,
    double? peso,
    StatusAnimal? status,
    String? fotoUrl,
    String? observacoes,
    int? fazendaIdFazenda,
  }) {
    return Animais(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      especie: especie ?? this.especie,
      dataNasc: dataNasc ?? this.dataNasc,
      dataCompra: dataCompra ?? this.dataCompra,
      raca: raca ?? this.raca,
      peso: peso ?? this.peso,
      status: status ?? this.status,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      observacoes: observacoes ?? this.observacoes,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
    );
  }
}
