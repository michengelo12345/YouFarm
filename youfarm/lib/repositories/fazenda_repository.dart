import '../core/utils/json_utils.dart';
import '../models/fazenda.dart';
import 'base_repository.dart';

/// Fazendas vinculadas ao usuário e qual delas está ativa.
class FazendasVinculadas {
  const FazendasVinculadas({required this.fazendas, this.ativaId});

  final List<Fazenda> fazendas;

  /// Id da fazenda ativa segundo o servidor, ou `null` se nenhuma estiver ativa.
  final int? ativaId;
}

/// Fazendas do usuário logado: listar, cadastrar e escolher a ativa.
///
/// Cadastrar e ativar devolvem um NOVO access token (que carrega a fazenda). Este
/// repositório o grava no armazenamento seguro, junto do id da fazenda ativa.
class FazendaRepository extends BaseRepository {
  FazendaRepository(super.api);

  static const Map<String, String> _fieldLabels = {
    'nome': 'Nome da fazenda',
    'endereco': 'Endereço',
    'tamanho': 'Tamanho',
  };

  /// Todas as fazendas do usuário, em ordem alfabética (GET /fazendas).
  Future<FazendasVinculadas> listarFazendas() {
    return guard(() async {
      final res = await api.get('/fazendas');
      final itens = listData(res);
      int? ativaId;
      for (final item in itens) {
        if (item['ativa'] == true) {
          ativaId = JsonUtils.parseInt(item['idFazenda']);
          break;
        }
      }
      return FazendasVinculadas(
        fazendas: itens.map(Fazenda.fromJson).toList(),
        ativaId: ativaId,
      );
    });
  }

  /// Cadastra uma nova fazenda, que passa a ser a ativa (POST /fazenda).
  Future<Fazenda> cadastrarFazenda({
    required String nome,
    String? endereco,
    double? tamanho,
  }) {
    return guard(
      () async {
        if (nome.trim().isEmpty) throw invalid('Informe o nome da fazenda.');
        if (tamanho != null && tamanho < 0) throw invalid('O tamanho não pode ser negativo.');

        final enderecoLimpo = endereco?.trim();
        final res = await api.post(
          '/fazenda',
          data: <String, dynamic>{
            'nome': nome.trim(),
            if (enderecoLimpo != null && enderecoLimpo.isNotEmpty) 'endereco': enderecoLimpo,
            if (tamanho != null) 'tamanho': tamanho,
          },
        );
        return _guardarSessao(bodyMap(res));
      },
      byCode: const {
        'FARM_LIMIT': 'Você atingiu o limite de fazendas por usuário (20).',
      },
      fieldLabels: _fieldLabels,
    );
  }

  /// Torna [id] a fazenda ativa (POST /fazendas/:id/ativar).
  Future<Fazenda> ativarFazenda(int id) {
    return guard(
      () async {
        final res = await api.post('/fazendas/$id/ativar');
        return _guardarSessao(bodyMap(res));
      },
      byStatus: const {404: 'Fazenda não encontrada. Atualize a lista e tente novamente.'},
    );
  }

  /// Fazenda ativa guardada neste aparelho (cópia de conveniência).
  Future<int?> lerFazendaAtivaSalva() => api.storage.readActiveFarmId();

  Future<void> salvarFazendaAtiva(int? id) => api.storage.saveActiveFarmId(id);

  /// Lê a resposta (fazenda + novo token) e só então grava, para nunca ficar pela metade.
  Future<Fazenda> _guardarSessao(Map<String, dynamic> body) async {
    final fazenda = Fazenda.fromJson(asMap(body['data']));
    final token = body['token'];
    final refresh = await api.storage.readRefreshToken();
    if (token is! String || refresh == null) {
      throw const FormatException('Resposta sem novo token');
    }
    await api.storage.saveTokens(accessToken: token, refreshToken: refresh);
    await api.storage.saveActiveFarmId(fazenda.idFazenda);
    return fazenda;
  }
}
