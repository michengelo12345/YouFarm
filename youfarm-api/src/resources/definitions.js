'use strict';

/**
 * Definição declarativa dos recursos CRUD. Nomes de tabelas e colunas vêm
 * SOMENTE daqui (nunca da requisição); os valores sempre vão como parâmetros.
 *
 *  - fields:        campos que o cliente pode gravar (whitelist)
 *  - scope:         coluna que liga o registro à fazenda (multi-tenant)
 *  - filters:       filtros aceitos na query string (?tipo=Receita&from=2026-01-01)
 *  - autoUserCol:   preenchida com o usuário do token ao criar
 *  - fks:           referências que precisam pertencer à mesma fazenda
 *  - sharedCatalog: registros com scope NULL são globais (somente leitura)
 */
const SCOPE = 'Fazenda_idFazenda';

const STATUS_ANIMAL = ['Saudável', 'Doente', 'Em tratamento', 'Vendido', 'Falecido'];
const STATUS_TAREFA = ['Pendente', 'Em andamento', 'Concluída', 'Cancelada'];
const TIPO_FINANCEIRO = ['Receita', 'Despesa'];

module.exports = {
  animais: {
    path: 'animais',
    table: 'animais',
    pk: 'id',
    scope: SCOPE,
    orderBy: '`nome` ASC, `id` ASC',
    fields: {
      nome: { type: 'string', max: 45, required: true },
      especie: { type: 'string', max: 45, required: true },
      dataNasc: { type: 'date' },
      data_compra: { type: 'date' },
      raca: { type: 'string', max: 45 },
      peso: { type: 'decimal', min: 0, max: 99999.99 },
      status: { type: 'enum', values: STATUS_ANIMAL, default: 'Saudável' },
      foto_url: { type: 'string', max: 255 },
      observacoes: { type: 'string', max: 255 },
    },
    filters: {
      especie: { col: 'especie', op: '=', type: 'string', max: 45 },
      status: { col: 'status', op: '=', type: 'enum', values: STATUS_ANIMAL },
    },
  },

  plantio: {
    path: 'plantio',
    table: 'plantio',
    pk: 'idPlantio',
    scope: SCOPE,
    orderBy: '`data_plantio` DESC, `idPlantio` DESC',
    fields: {
      nome_cultura: { type: 'string', max: 45, required: true },
      area: { type: 'decimal', min: 0 },
      data_plantio: { type: 'date' },
      data_colheita: { type: 'date' },
      foto_url: { type: 'string', max: 255 },
    },
    filters: {},
  },

  financeiro: {
    path: 'financeiro',
    table: 'financeiro',
    pk: 'idFinanceiro',
    scope: SCOPE,
    autoUserCol: 'usuario_idusuario',
    orderBy: '`data` DESC, `idFinanceiro` DESC',
    fields: {
      tipo: { type: 'enum', values: TIPO_FINANCEIRO, required: true },
      descricao: { type: 'string', max: 150, required: true },
      categoria: { type: 'string', max: 60 },
      valor: { type: 'decimal', min: 0, max: 9999999999.99, required: true },
      data: { type: 'date', required: true },
    },
    filters: {
      tipo: { col: 'tipo', op: '=', type: 'enum', values: TIPO_FINANCEIRO },
      categoria: { col: 'categoria', op: '=', type: 'string', max: 60 },
      from: { col: 'data', op: '>=', type: 'date' },
      to: { col: 'data', op: '<=', type: 'date' },
    },
  },

  estoque: {
    path: 'estoque',
    table: 'estoque',
    pk: 'idestoque',
    scope: SCOPE,
    orderBy: '`nome_item` ASC, `idestoque` ASC',
    fields: {
      nome_item: { type: 'string', max: 45, required: true },
      tipo: { type: 'string', max: 45 },
      quantidade: { type: 'decimal', min: 0, max: 99999999.99, required: true, default: 0 },
      unidade: { type: 'string', max: 20 },
    },
    filters: {
      tipo: { col: 'tipo', op: '=', type: 'string', max: 45 },
    },
  },

  medicamentos: {
    path: 'medicamentos',
    table: 'medicamento',
    pk: 'idMedicamento',
    scope: SCOPE,
    sharedCatalog: true,
    orderBy: '`nome` ASC, `idMedicamento` ASC',
    fields: {
      nome: { type: 'string', max: 45, required: true },
      tipo: { type: 'string', max: 45 },
    },
    filters: {
      tipo: { col: 'tipo', op: '=', type: 'string', max: 45 },
    },
  },

  maquinas: {
    path: 'maquinas',
    table: 'maquinas',
    pk: 'idMaquinas',
    scope: SCOPE,
    orderBy: '`nome` ASC, `idMaquinas` ASC',
    fields: {
      nome: { type: 'string', max: 45, required: true },
      combustivel: { type: 'string', max: 45 },
      pecas_reposicao: { type: 'string', max: 255 },
      ferramentas: { type: 'string', max: 255 },
    },
    filters: {},
  },

  tarefas: {
    path: 'tarefas',
    table: 'tarefa',
    pk: 'idtarefas',
    scope: SCOPE,
    orderBy: '`data_inicio` IS NULL, `data_inicio` ASC, `idtarefas` ASC',
    fields: {
      titulo: { type: 'string', max: 100, required: true },
      descricao: { type: 'text', max: 65535 },
      data_inicio: { type: 'datetime' },
      data_fim: { type: 'datetime' },
      status: { type: 'enum', values: STATUS_TAREFA, default: 'Pendente' },
      usuario_idusuario: { type: 'int', min: 1 },
    },
    fks: [{ field: 'usuario_idusuario', table: 'usuario', pk: 'idusuario', scope: SCOPE }],
    filters: {
      status: { col: 'status', op: '=', type: 'enum', values: STATUS_TAREFA },
    },
  },

  vendas: {
    path: 'vendas',
    table: 'vendas',
    pk: 'idvendas',
    scope: SCOPE,
    orderBy: '`data` DESC, `idvendas` DESC',
    fields: {
      produto: { type: 'string', max: 100, required: true },
      quantidade: { type: 'decimal', min: 0, max: 99999999.99, required: true },
      valor: { type: 'decimal', min: 0, max: 9999999999.99, required: true },
      data: { type: 'date', required: true },
    },
    filters: {
      from: { col: 'data', op: '>=', type: 'date' },
      to: { col: 'data', op: '<=', type: 'date' },
    },
  },
};
