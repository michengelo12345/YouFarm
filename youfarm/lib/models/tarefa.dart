import '../core/utils/json_utils.dart';

/// Valores do ENUM `status` da tabela `tarefa`.
enum StatusTarefa {
  pendente('Pendente'),
  emAndamento('Em andamento'),
  concluida('Concluída'),
  cancelada('Cancelada');

  const StatusTarefa(this.label);

  /// Texto exibido na interface e gravado no banco.
  final String label;

  /// Converte o valor do banco ignorando acentos e maiúsculas.
  /// Valores desconhecidos viram [pendente] (o padrão da coluna).
  static StatusTarefa fromDb(String? value) {
    final normalized = JsonUtils.normalizeText(value ?? '');
    for (final status in StatusTarefa.values) {
      if (JsonUtils.normalizeText(status.label) == normalized) return status;
    }
    return StatusTarefa.pendente;
  }

  /// A tarefa não exige mais ação.
  bool get encerrada => this == StatusTarefa.concluida || this == StatusTarefa.cancelada;
}

/// Tabela `tarefa`.
///
/// `data_inicio` e `data_fim` são DATETIME em UTC: [JsonUtils.parseDateTime]
/// já os lê como UTC; use `.toLocal()` ao exibir.
class Tarefa {
  final int? idTarefa;
  final String titulo;
  final String? descricao;
  final DateTime? dataInicio;
  final DateTime? dataFim;
  final StatusTarefa status;
  final int fazendaIdFazenda;

  /// Responsável pela tarefa (precisa ser da mesma fazenda).
  final int? usuarioIdUsuario;

  const Tarefa({
    this.idTarefa,
    required this.titulo,
    this.descricao,
    this.dataInicio,
    this.dataFim,
    this.status = StatusTarefa.pendente,
    required this.fazendaIdFazenda,
    this.usuarioIdUsuario,
  });

  factory Tarefa.fromJson(Map<String, dynamic> json) {
    return Tarefa(
      idTarefa: JsonUtils.parseInt(json['idtarefas']),
      titulo: JsonUtils.parseString(json['titulo']) ?? '',
      descricao: JsonUtils.parseString(json['descricao']),
      dataInicio: JsonUtils.parseDateTime(json['data_inicio']),
      dataFim: JsonUtils.parseDateTime(json['data_fim']),
      status: StatusTarefa.fromDb(JsonUtils.parseString(json['status'])),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']) ?? 0,
      usuarioIdUsuario: JsonUtils.parseInt(json['usuario_idusuario']),
    );
  }

  /// As datas seguem em ISO 8601 UTC, formato aceito pela API.
  Map<String, dynamic> toJson() {
    return {
      if (idTarefa != null) 'idtarefas': idTarefa,
      'titulo': titulo,
      'descricao': descricao,
      'data_inicio': JsonUtils.formatDateTime(dataInicio),
      'data_fim': JsonUtils.formatDateTime(dataFim),
      'status': status.label,
      'Fazenda_idFazenda': fazendaIdFazenda,
      'usuario_idusuario': usuarioIdUsuario,
    };
  }

  /// O prazo (`dataFim`) já passou e a tarefa ainda não foi encerrada.
  bool get atrasada {
    final fim = dataFim;
    return !status.encerrada && fim != null && fim.isBefore(DateTime.now());
  }

  Tarefa copyWith({
    int? idTarefa,
    String? titulo,
    String? descricao,
    DateTime? dataInicio,
    DateTime? dataFim,
    StatusTarefa? status,
    int? fazendaIdFazenda,
    int? usuarioIdUsuario,
  }) {
    return Tarefa(
      idTarefa: idTarefa ?? this.idTarefa,
      titulo: titulo ?? this.titulo,
      descricao: descricao ?? this.descricao,
      dataInicio: dataInicio ?? this.dataInicio,
      dataFim: dataFim ?? this.dataFim,
      status: status ?? this.status,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
      usuarioIdUsuario: usuarioIdUsuario ?? this.usuarioIdUsuario,
    );
  }
}
