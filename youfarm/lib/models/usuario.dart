import '../core/utils/json_utils.dart';

/// Tabela `usuario`.
///
/// Não há campo de senha de propósito: o servidor guarda apenas o hash
/// (`senha_hash`) e a API nunca o devolve. A senha só trafega nas rotas de
/// login, cadastro e troca de senha, como parâmetro, e nunca é mantida num modelo.
class Usuario {
  final int? idUsuario;
  final String nome;
  final String? funcao;
  final String email;
  final DateTime? datanasc;
  final String? telefone;
  final String? fotoUrl;

  /// `null` enquanto o usuário ainda não criou ou entrou em uma fazenda.
  final int? fazendaIdFazenda;

  const Usuario({
    this.idUsuario,
    required this.nome,
    this.funcao,
    required this.email,
    this.datanasc,
    this.telefone,
    this.fotoUrl,
    this.fazendaIdFazenda,
  });

  factory Usuario.fromJson(Map<String, dynamic> json) {
    return Usuario(
      idUsuario: JsonUtils.parseInt(json['idusuario']),
      nome: JsonUtils.parseString(json['nome']) ?? '',
      funcao: JsonUtils.parseString(json['funcao']),
      email: JsonUtils.parseString(json['email']) ?? '',
      datanasc: JsonUtils.parseDate(json['datanasc']),
      telefone: JsonUtils.parseString(json['telefone']),
      fotoUrl: JsonUtils.parseString(json['foto_url']),
      fazendaIdFazenda: JsonUtils.parseInt(json['Fazenda_idFazenda']),
    );
  }

  /// Útil para `PUT /usuarios/me`. O servidor só altera nome, funcao, datanasc,
  /// telefone e foto_url; os demais campos são ignorados.
  Map<String, dynamic> toJson() {
    return {
      if (idUsuario != null) 'idusuario': idUsuario,
      'nome': nome,
      'funcao': funcao,
      'email': email,
      'datanasc': JsonUtils.formatDate(datanasc),
      'telefone': telefone,
      'foto_url': fotoUrl,
      'Fazenda_idFazenda': fazendaIdFazenda,
    };
  }

  /// Primeiro nome, para saudações ("Bem-vindo, Carlos!").
  String get primeiroNome {
    final partes = nome.trim().split(RegExp(r'\s+'));
    return partes.first;
  }

  /// O usuário já pertence a uma fazenda.
  bool get temFazenda => fazendaIdFazenda != null;

  Usuario copyWith({
    int? idUsuario,
    String? nome,
    String? funcao,
    String? email,
    DateTime? datanasc,
    String? telefone,
    String? fotoUrl,
    int? fazendaIdFazenda,
  }) {
    return Usuario(
      idUsuario: idUsuario ?? this.idUsuario,
      nome: nome ?? this.nome,
      funcao: funcao ?? this.funcao,
      email: email ?? this.email,
      datanasc: datanasc ?? this.datanasc,
      telefone: telefone ?? this.telefone,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      fazendaIdFazenda: fazendaIdFazenda ?? this.fazendaIdFazenda,
    );
  }
}
