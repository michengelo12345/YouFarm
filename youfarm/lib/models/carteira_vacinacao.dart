import '../core/utils/json_utils.dart';

/// Tabela `carteira_vacinacao`.
///
/// Relaciona um animal (`Animais_id`) a um medicamento
/// (`Medicamento_idMedicamento`) aplicado em `data_aplicacao`.
class CarteiraVacinacao {
  final int? idCarteiraVacinacao;
  final int animaisId;
  final int medicamentoIdMedicamento;
  final DateTime dataAplicacao;
  final DateTime? proximaDose;
  final String? observacoes;

  const CarteiraVacinacao({
    this.idCarteiraVacinacao,
    required this.animaisId,
    required this.medicamentoIdMedicamento,
    required this.dataAplicacao,
    this.proximaDose,
    this.observacoes,
  });

  factory CarteiraVacinacao.fromJson(Map<String, dynamic> json) {
    return CarteiraVacinacao(
      idCarteiraVacinacao: JsonUtils.parseInt(json['idCarteira_vacinacao']),
      animaisId: JsonUtils.parseInt(json['Animais_id']) ?? 0,
      medicamentoIdMedicamento:
          JsonUtils.parseInt(json['Medicamento_idMedicamento']) ?? 0,
      dataAplicacao:
          JsonUtils.parseDate(json['data_aplicacao']) ?? DateTime.now(),
      proximaDose: JsonUtils.parseDate(json['proxima_dose']),
      observacoes: json['observacoes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (idCarteiraVacinacao != null)
        'idCarteira_vacinacao': idCarteiraVacinacao,
      'Animais_id': animaisId,
      'Medicamento_idMedicamento': medicamentoIdMedicamento,
      'data_aplicacao': JsonUtils.formatDate(dataAplicacao),
      'proxima_dose': JsonUtils.formatDate(proximaDose),
      'observacoes': observacoes,
    };
  }

  /// `true` se a próxima dose já passou da data de hoje.
  bool get doseAtrasada {
    final dose = proximaDose;
    if (dose == null) return false;
    final hoje = DateTime.now();
    final hojeSemHora = DateTime(hoje.year, hoje.month, hoje.day);
    return dose.isBefore(hojeSemHora);
  }

  /// Dias até a próxima dose (negativo se atrasada). `null` sem próxima dose.
  int? get diasParaProximaDose {
    final dose = proximaDose;
    if (dose == null) return null;
    final hoje = DateTime.now();
    final hojeSemHora = DateTime(hoje.year, hoje.month, hoje.day);
    final doseSemHora = DateTime(dose.year, dose.month, dose.day);
    return doseSemHora.difference(hojeSemHora).inDays;
  }

  CarteiraVacinacao copyWith({
    int? idCarteiraVacinacao,
    int? animaisId,
    int? medicamentoIdMedicamento,
    DateTime? dataAplicacao,
    DateTime? proximaDose,
    String? observacoes,
  }) {
    return CarteiraVacinacao(
      idCarteiraVacinacao: idCarteiraVacinacao ?? this.idCarteiraVacinacao,
      animaisId: animaisId ?? this.animaisId,
      medicamentoIdMedicamento:
          medicamentoIdMedicamento ?? this.medicamentoIdMedicamento,
      dataAplicacao: dataAplicacao ?? this.dataAplicacao,
      proximaDose: proximaDose ?? this.proximaDose,
      observacoes: observacoes ?? this.observacoes,
    );
  }
}
