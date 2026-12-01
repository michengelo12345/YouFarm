import '../core/utils/json_utils.dart';

/// Estágio de um plantio, deduzido das datas de plantio e colheita.
enum EstagioPlantio {
  /// A data de plantio ainda não chegou.
  planejado('Planejado'),

  /// Plantado e longe da colheita.
  crescimento('Em crescimento'),

  /// Faltam [Plantio.diasColheitaProxima] dias ou menos para a colheita.
  colheitaProxima('Colheita próxima'),

  /// A data de colheita chegou ou passou.
  colhido('Colhido'),

  /// Sem nenhuma das duas datas.
  semPrevisao('Sem previsão');

  const EstagioPlantio(this.label);

  final String label;
}

/// Tabela `plantio`.
class Plantio {
  final int? idPlantio;
  final String nomeCultura;

  /// Área plantada em hectares (DECIMAL(10,2)).
  final double? area;
  final DateTime? dataPlantio;
  final DateTime? dataColheita;
  final String? fotoUrl;
  final int fazendaIdFazenda;

  const Plantio({
    this.idPlantio,
    required this.nomeCultura,
    this.area,
    this.dataPlantio,
    this.dataColheita,
    this.fotoUrl,
    required this.fazendaIdFazenda,
  });

  factory Plantio.fromJson(Map<String, dynamic> json) {
    return Plantio(
      idPlantio: JsonUtils.parseInt(json['idPlantio']),
      nomeCultura: JsonUtils.parseString(json['nome_cultura']) ?? '',
      area: JsonUtils.parseDouble(json['area']),
      dataPlantio: JsonUtils.parseDate(json['data_plantio']),
      dataColheita: JsonUtils.parseDate(json['data_colheita']),
      fotoUrl: JsonUtils.parseString(json['foto_url']),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (idPlantio != null) 'idPlantio': idPlantio,
      'nome_cultura': nomeCultura,
      'area': area,
      'data_plantio': JsonUtils.formatDate(dataPlantio),
      'data_colheita': JsonUtils.formatDate(dataColheita),
      'foto_url': fotoUrl,
      'Fazenda_idFazenda': fazendaIdFazenda,
    };
  }

  /// Dias contados no calendário (em UTC: não sofre com horário de verão).
  static DateTime _dia(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  /// Dias até a colheita a partir de [hoje] (negativo se já passou).
  /// `null` sem data de colheita.
  int? diasParaColheitaEm(DateTime hoje) {
    final colheita = dataColheita;
    if (colheita == null) return null;
    return _dia(colheita).difference(_dia(hoje)).inDays;
  }

  /// Dias até a data de colheita (negativo se já passou). `null` sem data de colheita.
  int? get diasParaColheita => diasParaColheitaEm(DateTime.now());

  /// Progresso entre a data de plantio e a de colheita, de 0.0 a 1.0.
  /// `null` se faltar alguma das duas datas.
  double? progressoEm(DateTime hoje) {
    final plantio = dataPlantio;
    final colheita = dataColheita;
    if (plantio == null || colheita == null) return null;
    final inicio = _dia(plantio);
    final fim = _dia(colheita);
    final agora = _dia(hoje);
    final total = fim.difference(inicio).inDays;
    if (total <= 0) return agora.isBefore(fim) ? 0.0 : 1.0;
    return (agora.difference(inicio).inDays / total).clamp(0.0, 1.0).toDouble();
  }

  double? get progresso => progressoEm(DateTime.now());

  /// Dias antes da colheita em que o plantio passa a ser "colheita próxima".
  static const int diasColheitaProxima = 7;

  /// Estágio do plantio, deduzido das datas.
  EstagioPlantio estagioEm(DateTime hoje) {
    final plantio = dataPlantio;
    final colheita = dataColheita;
    final dia = _dia(hoje);

    if (plantio == null && colheita == null) return EstagioPlantio.semPrevisao;
    if (plantio != null && dia.isBefore(_dia(plantio))) return EstagioPlantio.planejado;
    if (colheita == null) return EstagioPlantio.crescimento;

    final dias = _dia(colheita).difference(dia).inDays;
    if (dias <= 0) return EstagioPlantio.colhido;
    if (dias <= diasColheitaProxima) return EstagioPlantio.colheitaProxima;
    return EstagioPlantio.crescimento;
  }

  EstagioPlantio get estagio => estagioEm(DateTime.now());

  Plantio copyWith({
    int? idPlantio,
    String? nomeCultura,
    double? area,
    DateTime? dataPlantio,
    DateTime? dataColheita,
    String? fotoUrl,
    int? fazendaIdFazenda,
  }) {
    return Plantio(
      idPlantio: idPlantio ?? this.idPlantio,
      nomeCultura: nomeCultura ?? this.nomeCultura,
      area: area ?? this.area,
      dataPlantio: dataPlantio ?? this.dataPlantio,
      dataColheita: dataColheita ?? this.dataColheita,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
    );
  }
}
