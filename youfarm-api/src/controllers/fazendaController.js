'use strict';

const { query, withTransaction, txQuery } = require('../config/db');
const { signAccessToken } = require('../services/tokenService');
const { FAZENDA_COLS } = require('../services/userService');
const { ApiError } = require('../utils/errors');
const { validateBody } = require('../utils/validation');
const { inviteTtlHours } = require('../config/env');
const { utcTimestamp } = require('../utils/crypto');
const { generateInviteCode, hashInviteCode } = require('../services/inviteService');

/** Limite de fazendas por usuário (evita abuso na criação). */
const MAX_FAZENDAS_POR_USUARIO = 20;

const fazendaFields = {
  nome: { type: 'string', max: 100, required: true },
  endereco: { type: 'string', max: 150 },
  tamanho: { type: 'decimal', min: 0, max: 99999999.99 },
};

const SELECT_FAZENDA = `SELECT ${FAZENDA_COLS} FROM fazenda WHERE idFazenda = ? LIMIT 1`;

/** GET /fazenda: a fazenda ATIVA do usuário (ou null). */
async function get(req, res) {
  if (!req.user.fazendaId) return res.json({ data: null });
  const rows = await query(SELECT_FAZENDA, [req.user.fazendaId]);
  return res.json({ data: rows[0] || null });
}

/**
 * GET /fazendas: todas as fazendas vinculadas ao usuário, com a flag `ativa`.
 * `meta.fazenda_ativa` traz o id da ativa (ou null).
 */
async function list(req, res) {
  const rows = await query(
    `SELECT f.idFazenda, f.nome, f.endereco, f.tamanho, f.data_criacao,
            (f.idFazenda = u.Fazenda_idFazenda) AS ativa
       FROM usuario_fazenda uf
       JOIN fazenda f ON f.idFazenda = uf.Fazenda_idFazenda
       JOIN usuario u ON u.idusuario = uf.usuario_idusuario
      WHERE uf.usuario_idusuario = ?
      ORDER BY f.nome ASC, f.idFazenda ASC`,
    [req.user.id]
  );
  const data = rows.map(({ ativa, ...fazenda }) => ({ ...fazenda, ativa: Boolean(ativa) }));
  const ativa = data.find((f) => f.ativa);
  res.json({ data, meta: { total: data.length, fazenda_ativa: ativa ? ativa.idFazenda : null } });
}

/**
 * POST /fazenda: cria uma fazenda, vincula ao usuário e a TORNA ATIVA.
 * Devolve um NOVO token (que carrega a nova fazenda).
 */
async function create(req, res) {
  const d = validateBody(fazendaFields, req.body);

  const fazendaId = await withTransaction(async (conn) => {
    // Trava a linha do usuário: criações simultâneas não ultrapassam o limite.
    const users = await txQuery(conn, 'SELECT idusuario FROM usuario WHERE idusuario = ? FOR UPDATE', [
      req.user.id,
    ]);
    if (!users[0]) throw new ApiError(401, 'Usuário não encontrado', { code: 'INVALID_TOKEN' });

    const [{ total }] = await txQuery(
      conn,
      'SELECT COUNT(*) AS total FROM usuario_fazenda WHERE usuario_idusuario = ?',
      [req.user.id]
    );
    if (Number(total) >= MAX_FAZENDAS_POR_USUARIO) {
      throw new ApiError(409, `Limite de ${MAX_FAZENDAS_POR_USUARIO} fazendas por usuário atingido`, {
        code: 'FARM_LIMIT',
      });
    }

    const created = await txQuery(
      conn,
      'INSERT INTO fazenda (nome, endereco, tamanho) VALUES (?, ?, ?)',
      [d.nome, d.endereco, d.tamanho]
    );
    await txQuery(
      conn,
      'INSERT INTO usuario_fazenda (usuario_idusuario, Fazenda_idFazenda) VALUES (?, ?)',
      [req.user.id, created.insertId]
    );
    await txQuery(conn, 'UPDATE usuario SET Fazenda_idFazenda = ? WHERE idusuario = ?', [
      created.insertId,
      req.user.id,
    ]);
    return created.insertId;
  });

  const rows = await query(SELECT_FAZENDA, [fazendaId]);
  res.status(201).json({
    data: rows[0],
    token: signAccessToken({ idusuario: req.user.id, Fazenda_idFazenda: fazendaId }),
  });
}

/**
 * POST /fazendas/:id/ativar: torna ativa uma fazenda do usuário.
 * Só funciona para fazendas vinculadas a ele; qualquer outra responde 404 (sem
 * revelar se existe). Devolve um NOVO token. Os tokens antigos deixam de valer
 * na hora (TOKEN_OUTDATED), pois a fazenda do token não é mais a ativa.
 */
async function activate(req, res) {
  const fazendaId = Number(req.params.id);

  const fazenda = await withTransaction(async (conn) => {
    const rows = await txQuery(
      conn,
      `SELECT f.idFazenda, f.nome, f.endereco, f.tamanho, f.data_criacao
         FROM usuario_fazenda uf
         JOIN fazenda f ON f.idFazenda = uf.Fazenda_idFazenda
        WHERE uf.usuario_idusuario = ? AND uf.Fazenda_idFazenda = ?
        LIMIT 1`,
      [req.user.id, fazendaId]
    );
    if (!rows[0]) throw new ApiError(404, 'Fazenda não encontrada', { code: 'NOT_FOUND' });
    await txQuery(conn, 'UPDATE usuario SET Fazenda_idFazenda = ? WHERE idusuario = ?', [
      fazendaId,
      req.user.id,
    ]);
    return rows[0];
  });

  res.json({
    data: fazenda,
    token: signAccessToken({ idusuario: req.user.id, Fazenda_idFazenda: fazendaId }),
  });
}

/** PUT /fazenda: atualiza a fazenda ativa. */
async function update(req, res) {
  const d = validateBody(fazendaFields, req.body, { partial: true });
  const columns = Object.keys(d);
  if (!columns.length) {
    throw new ApiError(400, 'Nenhum campo válido para atualizar', { code: 'EMPTY_UPDATE' });
  }
  await query(
    `UPDATE fazenda SET ${columns.map((c) => `\`${c}\` = ?`).join(', ')} WHERE idFazenda = ?`,
    [...columns.map((c) => d[c]), req.user.fazendaId]
  );
  const rows = await query(SELECT_FAZENDA, [req.user.fazendaId]);
  res.json({ data: rows[0] });
}

/** Gera um código de convite de uso único para vincular outro usuário a esta fazenda. */
async function createInvite(req, res) {
  const codigo = generateInviteCode();
  const expiraMs = Date.now() + inviteTtlHours * 60 * 60 * 1000;
  await query(
    `INSERT INTO convite_fazenda (Fazenda_idFazenda, codigo_hash, criado_por, expira_em)
     VALUES (?, ?, ?, ?)`,
    [req.user.fazendaId, hashInviteCode(codigo), req.user.id, utcTimestamp(expiraMs)]
  );
  // O código só aparece nesta resposta: no banco fica apenas o hash.
  res.status(201).json({ data: { codigo, expira_em: new Date(expiraMs).toISOString() } });
}

module.exports = { get, list, create, activate, update, createInvite };
