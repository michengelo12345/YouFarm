'use strict';

const bcrypt = require('bcryptjs');
const { query } = require('../config/db');
const { bcryptRounds } = require('../config/env');
const { ApiError } = require('../utils/errors');
const { validateBody } = require('../utils/validation');
const { findUserById } = require('../services/userService');
const { revokeAllForUser } = require('../services/tokenService');

const profileFields = {
  nome: { type: 'string', max: 100, required: true },
  funcao: { type: 'string', max: 45 },
  datanasc: { type: 'date' },
  telefone: { type: 'string', max: 20 },
  foto_url: { type: 'string', max: 255 },
};

const passwordFields = {
  senha_atual: { type: 'password', min: 1, max: 128, required: true },
  nova_senha: { type: 'password', min: 8, max: 72, required: true },
};

async function me(req, res) {
  const usuario = await findUserById(req.user.id);
  if (!usuario) throw new ApiError(404, 'Usuário não encontrado', { code: 'NOT_FOUND' });
  res.json({ data: usuario });
}

async function updateMe(req, res) {
  const data = validateBody(profileFields, req.body, { partial: true });
  const columns = Object.keys(data);
  if (!columns.length) {
    throw new ApiError(400, 'Nenhum campo válido para atualizar', { code: 'EMPTY_UPDATE' });
  }
  await query(
    `UPDATE usuario SET ${columns.map((c) => `\`${c}\` = ?`).join(', ')} WHERE idusuario = ?`,
    [...columns.map((c) => data[c]), req.user.id]
  );
  res.json({ data: await findUserById(req.user.id) });
}

async function changePassword(req, res) {
  const d = validateBody(passwordFields, req.body);
  const rows = await query('SELECT senha_hash FROM usuario WHERE idusuario = ? LIMIT 1', [
    req.user.id,
  ]);
  if (!rows[0] || !(await bcrypt.compare(d.senha_atual, rows[0].senha_hash))) {
    throw new ApiError(401, 'Senha atual incorreta', { code: 'INVALID_CREDENTIALS' });
  }
  const hash = await bcrypt.hash(d.nova_senha, bcryptRounds);
  await query('UPDATE usuario SET senha_hash = ? WHERE idusuario = ?', [hash, req.user.id]);
  // Troca de senha encerra todas as sessões abertas (refresh tokens).
  await revokeAllForUser(req.user.id);
  res.status(204).end();
}

/** Membros da mesma fazenda (usado para atribuir tarefas). */
async function listMembers(req, res) {
  const rows = await query(
    'SELECT idusuario, nome, funcao, foto_url FROM usuario WHERE Fazenda_idFazenda = ? ORDER BY nome ASC',
    [req.user.fazendaId]
  );
  res.json({ data: rows });
}

module.exports = { me, updateMe, changePassword, listMembers };
