'use strict';

const { query } = require('../config/db');
const { ApiError } = require('../utils/errors');
const { validateBody, coerceValue, clampInt } = require('../utils/validation');

const q = (identifier) => `\`${identifier}\``;

/**
 * Gera os handlers CRUD de um recurso a partir da sua definição.
 * Toda consulta é filtrada pela fazenda do token (`req.user.fazendaId`).
 */
function createCrud(def) {
  const fieldNames = Object.keys(def.fields);
  const tbl = q(def.table);
  const pk = q(def.pk);
  const scope = q(def.scope);
  const selectCols = [def.pk, ...fieldNames, ...(def.autoUserCol ? [def.autoUserCol] : []), def.scope]
    .map(q)
    .join(', ');
  const readScope = def.sharedCatalog ? `(${scope} = ? OR ${scope} IS NULL)` : `${scope} = ?`;

  async function findById(id, fazendaId) {
    const rows = await query(
      `SELECT ${selectCols} FROM ${tbl} WHERE ${pk} = ? AND ${readScope} LIMIT 1`,
      [id, fazendaId]
    );
    return rows[0] || null;
  }

  /** Garante que FKs informadas pertencem à mesma fazenda do usuário. */
  async function checkReferences(data, fazendaId) {
    for (const fk of def.fks || []) {
      if (data[fk.field] === null || data[fk.field] === undefined) continue;
      const rows = await query(
        `SELECT 1 FROM ${q(fk.table)} WHERE ${q(fk.pk)} = ? AND ${q(fk.scope)} = ? LIMIT 1`,
        [data[fk.field], fazendaId]
      );
      if (!rows.length) {
        throw new ApiError(400, `Valor inválido para ${fk.field}`, { code: 'INVALID_REFERENCE' });
      }
    }
  }

  /** Busca um registro que o usuário pode alterar (catálogo global é somente leitura). */
  async function findOwned(id, fazendaId) {
    const row = await findById(id, fazendaId);
    if (!row) throw new ApiError(404, 'Registro não encontrado', { code: 'NOT_FOUND' });
    if (row[def.scope] !== fazendaId) {
      throw new ApiError(403, 'Registros do catálogo global não podem ser alterados', {
        code: 'READ_ONLY',
      });
    }
    return row;
  }

  return {
    async list(req, res) {
      const fazendaId = req.user.fazendaId;
      const where = [readScope];
      const params = [fazendaId];

      for (const [key, filter] of Object.entries(def.filters || {})) {
        const raw = req.query[key];
        if (raw === undefined) continue;
        if (typeof raw !== 'string') {
          throw new ApiError(400, `Filtro inválido (${key})`, { code: 'INVALID_FILTER' });
        }
        const value = coerceValue(key, filter, raw);
        if (value === null) continue;
        where.push(`${q(filter.col)} ${filter.op} ?`);
        params.push(value);
      }

      // LIMIT/OFFSET são inteiros já limitados por clampInt, então são seguros de interpolar.
      const limit = clampInt(req.query.limit, 1, 200, 50);
      const offset = clampInt(req.query.offset, 0, 1000000000, 0);
      const whereSql = where.join(' AND ');

      const [rows, count] = await Promise.all([
        query(
          `SELECT ${selectCols} FROM ${tbl} WHERE ${whereSql} ORDER BY ${def.orderBy} LIMIT ${limit} OFFSET ${offset}`,
          params
        ),
        query(`SELECT COUNT(*) AS total FROM ${tbl} WHERE ${whereSql}`, params),
      ]);

      res.json({ data: rows, meta: { total: Number(count[0].total), limit, offset } });
    },

    async get(req, res) {
      const row = await findById(Number(req.params.id), req.user.fazendaId);
      if (!row) throw new ApiError(404, 'Registro não encontrado', { code: 'NOT_FOUND' });
      res.json({ data: row });
    },

    async create(req, res) {
      const { fazendaId, id: userId } = req.user;
      const data = validateBody(def.fields, req.body);
      await checkReferences(data, fazendaId);

      const columns = Object.keys(data);
      const values = columns.map((c) => data[c]);
      if (def.autoUserCol) {
        columns.push(def.autoUserCol);
        values.push(userId);
      }
      columns.push(def.scope);
      values.push(fazendaId);

      const result = await query(
        `INSERT INTO ${tbl} (${columns.map(q).join(', ')}) VALUES (${columns.map(() => '?').join(', ')})`,
        values
      );
      res.status(201).json({ data: await findById(result.insertId, fazendaId) });
    },

    async update(req, res) {
      const { fazendaId } = req.user;
      const id = Number(req.params.id);
      const data = validateBody(def.fields, req.body, { partial: true });
      const columns = Object.keys(data);
      if (!columns.length) {
        throw new ApiError(400, 'Nenhum campo válido para atualizar', { code: 'EMPTY_UPDATE' });
      }
      await findOwned(id, fazendaId);
      await checkReferences(data, fazendaId);

      await query(
        `UPDATE ${tbl} SET ${columns.map((c) => `${q(c)} = ?`).join(', ')} WHERE ${pk} = ? AND ${scope} = ?`,
        [...columns.map((c) => data[c]), id, fazendaId]
      );
      res.json({ data: await findById(id, fazendaId) });
    },

    async remove(req, res) {
      const { fazendaId } = req.user;
      const id = Number(req.params.id);
      await findOwned(id, fazendaId);
      await query(`DELETE FROM ${tbl} WHERE ${pk} = ? AND ${scope} = ?`, [id, fazendaId]);
      res.status(204).end();
    },
  };
}

module.exports = { createCrud };
