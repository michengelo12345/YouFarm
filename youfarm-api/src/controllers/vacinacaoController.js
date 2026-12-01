'use strict';

const { query } = require('../config/db');
const { ApiError } = require('../utils/errors');
const { validateBody, coerceValue, clampInt } = require('../utils/validation');

const FIELDS = {
  Medicamento_idMedicamento: { type: 'int', min: 1, required: true },
  data_aplicacao: { type: 'date', required: true },
  proxima_dose: { type: 'date' },
  observacoes: { type: 'string', max: 255 },
};

// POST /vacinacoes (corpo "plano"): o animal vem no corpo em vez da URL.
const FLAT_FIELDS = { Animais_id: { type: 'int', min: 1, required: true }, ...FIELDS };

/*
 * A tabela carteira_vacinacao não tem coluna de fazenda: o isolamento multitenant
 * é feito pelo JOIN com animais, e TODA consulta abaixo filtra por
 * a.Fazenda_idFazenda = <fazenda do token>.
 */
const FROM_JOIN = `
    FROM carteira_vacinacao cv
    JOIN animais a ON a.id = cv.Animais_id
    JOIN medicamento m ON m.idMedicamento = cv.Medicamento_idMedicamento`;

const COLUMNS = `cv.idCarteira_vacinacao, cv.Animais_id, a.nome AS animal_nome,
         cv.Medicamento_idMedicamento, m.nome AS medicamento_nome,
         cv.data_aplicacao, cv.proxima_dose, cv.observacoes`;

const BASE_SELECT = `SELECT ${COLUMNS} ${FROM_JOIN} WHERE a.Fazenda_idFazenda = ?`;

const notFound = () => new ApiError(404, 'Registro não encontrado', { code: 'NOT_FOUND' });

async function assertAnimal(animalId, fazendaId) {
  const rows = await query('SELECT 1 FROM animais WHERE id = ? AND Fazenda_idFazenda = ? LIMIT 1', [
    animalId,
    fazendaId,
  ]);
  if (!rows.length) throw new ApiError(404, 'Animal não encontrado', { code: 'NOT_FOUND' });
}

/** O medicamento precisa ser do catálogo global ou da própria fazenda. */
async function assertMedicamento(medicamentoId, fazendaId) {
  const rows = await query(
    `SELECT 1 FROM medicamento
      WHERE idMedicamento = ? AND (Fazenda_idFazenda = ? OR Fazenda_idFazenda IS NULL) LIMIT 1`,
    [medicamentoId, fazendaId]
  );
  if (!rows.length) {
    throw new ApiError(400, 'Medicamento inválido', { code: 'INVALID_REFERENCE' });
  }
}

function assertDates(data) {
  if (data.data_aplicacao && data.proxima_dose && data.proxima_dose < data.data_aplicacao) {
    throw new ApiError(400, 'A próxima dose não pode ser anterior à data de aplicação', {
      code: 'VALIDATION_ERROR',
    });
  }
}

async function findOne(id, fazendaId) {
  const rows = await query(`${BASE_SELECT} AND cv.idCarteira_vacinacao = ? LIMIT 1`, [fazendaId, id]);
  return rows[0] || null;
}

async function insertRecord(fazendaId, animalId, d) {
  assertDates(d);
  await assertAnimal(animalId, fazendaId);
  await assertMedicamento(d.Medicamento_idMedicamento, fazendaId);
  const result = await query(
    `INSERT INTO carteira_vacinacao
       (Animais_id, Medicamento_idMedicamento, data_aplicacao, proxima_dose, observacoes)
     VALUES (?, ?, ?, ?, ?)`,
    [animalId, d.Medicamento_idMedicamento, d.data_aplicacao, d.proxima_dose, d.observacoes]
  );
  return findOne(result.insertId, fazendaId);
}

/**
 * Doses a vencer (ou vencidas) nos próximos `dias`. Ignora registros já
 * substituídos por uma aplicação mais recente do mesmo medicamento no mesmo animal.
 */
async function fetchUpcoming(fazendaId, dias, limit) {
  const days = clampInt(dias, 1, 365, 30);
  const lim = clampInt(limit, 1, 200, 50);
  return query(
    `${BASE_SELECT}
       AND cv.proxima_dose IS NOT NULL
       AND cv.proxima_dose <= DATE_ADD(CURDATE(), INTERVAL ${days} DAY)
       AND NOT EXISTS (
         SELECT 1 FROM carteira_vacinacao n
          WHERE n.Animais_id = cv.Animais_id
            AND n.Medicamento_idMedicamento = cv.Medicamento_idMedicamento
            AND n.data_aplicacao > cv.data_aplicacao)
     ORDER BY cv.proxima_dose ASC, cv.idCarteira_vacinacao ASC
     LIMIT ${lim}`,
    [fazendaId]
  );
}

// ------------------------------- Handlers -------------------------------

/** GET /vacinacoes?animal_id=&medicamento_id=&from=&to=&limit=&offset= */
async function list(req, res) {
  const where = ['a.Fazenda_idFazenda = ?'];
  const params = [req.user.fazendaId];

  const addFilter = (key, spec, sql) => {
    const raw = req.query[key];
    if (raw === undefined) return;
    if (typeof raw !== 'string') {
      throw new ApiError(400, `Filtro inválido (${key})`, { code: 'INVALID_FILTER' });
    }
    const value = coerceValue(key, spec, raw);
    if (value === null) return;
    where.push(sql);
    params.push(value);
  };
  addFilter('animal_id', { type: 'int', min: 1 }, 'cv.Animais_id = ?');
  addFilter('medicamento_id', { type: 'int', min: 1 }, 'cv.Medicamento_idMedicamento = ?');
  addFilter('from', { type: 'date' }, 'cv.data_aplicacao >= ?');
  addFilter('to', { type: 'date' }, 'cv.data_aplicacao <= ?');

  // LIMIT/OFFSET: inteiros já limitados por clampInt (seguros de interpolar).
  const limit = clampInt(req.query.limit, 1, 200, 50);
  const offset = clampInt(req.query.offset, 0, 1000000000, 0);
  const whereSql = where.join(' AND ');

  const [rows, count] = await Promise.all([
    query(
      `SELECT ${COLUMNS} ${FROM_JOIN} WHERE ${whereSql}
        ORDER BY cv.data_aplicacao DESC, cv.idCarteira_vacinacao DESC
        LIMIT ${limit} OFFSET ${offset}`,
      params
    ),
    query(
      `SELECT COUNT(*) AS total
         FROM carteira_vacinacao cv JOIN animais a ON a.id = cv.Animais_id
        WHERE ${whereSql}`,
      params
    ),
  ]);
  res.json({ data: rows, meta: { total: Number(count[0].total), limit, offset } });
}

/** GET /vacinacoes/:id */
async function get(req, res) {
  const row = await findOne(Number(req.params.id), req.user.fazendaId);
  if (!row) throw notFound();
  res.json({ data: row });
}

/** POST /vacinacoes (Animais_id no corpo) */
async function create(req, res) {
  const d = validateBody(FLAT_FIELDS, req.body);
  const row = await insertRecord(req.user.fazendaId, d.Animais_id, d);
  res.status(201).json({ data: row });
}

/** PUT /vacinacoes/:id */
async function update(req, res) {
  const { fazendaId } = req.user;
  const id = Number(req.params.id);
  const d = validateBody(FIELDS, req.body, { partial: true });
  const columns = Object.keys(d);
  if (!columns.length) {
    throw new ApiError(400, 'Nenhum campo válido para atualizar', { code: 'EMPTY_UPDATE' });
  }
  assertDates(d);
  if (!(await findOne(id, fazendaId))) throw notFound();
  if (d.Medicamento_idMedicamento !== undefined && d.Medicamento_idMedicamento !== null) {
    await assertMedicamento(d.Medicamento_idMedicamento, fazendaId);
  }

  await query(
    `UPDATE carteira_vacinacao cv
       JOIN animais a ON a.id = cv.Animais_id
        SET ${columns.map((c) => `cv.\`${c}\` = ?`).join(', ')}
      WHERE cv.idCarteira_vacinacao = ? AND a.Fazenda_idFazenda = ?`,
    [...columns.map((c) => d[c]), id, fazendaId]
  );
  res.json({ data: await findOne(id, fazendaId) });
}

/** DELETE /vacinacoes/:id */
async function remove(req, res) {
  const { fazendaId } = req.user;
  const id = Number(req.params.id);
  if (!(await findOne(id, fazendaId))) throw notFound();
  await query(
    `DELETE cv FROM carteira_vacinacao cv
       JOIN animais a ON a.id = cv.Animais_id
      WHERE cv.idCarteira_vacinacao = ? AND a.Fazenda_idFazenda = ?`,
    [id, fazendaId]
  );
  res.status(204).end();
}

/** GET /vacinacoes/proximas?dias=30 */
async function upcoming(req, res) {
  res.json({ data: await fetchUpcoming(req.user.fazendaId, req.query.dias, 100) });
}

// ----------------- Atalhos aninhados em /animais/:animalId/vacinacoes -----------------

async function listByAnimal(req, res) {
  const { fazendaId } = req.user;
  const animalId = Number(req.params.animalId);
  await assertAnimal(animalId, fazendaId);
  const rows = await query(
    `${BASE_SELECT} AND cv.Animais_id = ?
     ORDER BY cv.data_aplicacao DESC, cv.idCarteira_vacinacao DESC`,
    [fazendaId, animalId]
  );
  res.json({ data: rows });
}

async function createForAnimal(req, res) {
  const d = validateBody(FIELDS, req.body);
  const row = await insertRecord(req.user.fazendaId, Number(req.params.animalId), d);
  res.status(201).json({ data: row });
}

module.exports = {
  list,
  get,
  create,
  update,
  remove,
  upcoming,
  listByAnimal,
  createForAnimal,
  fetchUpcoming,
};
