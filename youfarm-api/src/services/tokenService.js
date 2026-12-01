'use strict';

const crypto = require('crypto');
const jsonwebtoken = require('jsonwebtoken');
const { query, withTransaction, txQuery } = require('../config/db');
const { jwt: jwtConfig, refreshTokenTtlDays } = require('../config/env');
const { ApiError } = require('../utils/errors');
const { sha256, utcTimestamp } = require('../utils/crypto');

const REFRESH_TTL_MS = refreshTokenTtlDays * 24 * 60 * 60 * 1000;

/** Access token JWT com as claims `idusuario` e `Fazenda_idFazenda`. */
function signAccessToken({ idusuario, Fazenda_idFazenda: fazendaId }) {
  return jsonwebtoken.sign(
    { idusuario, Fazenda_idFazenda: fazendaId ?? null },
    jwtConfig.secret,
    {
      subject: String(idusuario),
      algorithm: 'HS256',
      issuer: jwtConfig.issuer,
      expiresIn: jwtConfig.expiresIn,
    }
  );
}

/** IP e user-agent da requisição, para auditoria dos refresh tokens. */
function requestMeta(req) {
  return {
    ip: String(req.ip || '').slice(0, 45),
    userAgent: String(req.headers['user-agent'] || '').slice(0, 255),
  };
}

/** Gera e grava um refresh token (só o hash vai para o banco). */
async function storeRefreshToken(exec, idusuario, familia, meta) {
  const token = crypto.randomBytes(48).toString('base64url');
  await exec(
    `INSERT INTO refresh_token (usuario_idusuario, familia, token_hash, expira_em, ip, user_agent)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [idusuario, familia, sha256(token), utcTimestamp(Date.now() + REFRESH_TTL_MS), meta.ip, meta.userAgent]
  );
  return token;
}

/**
 * Cria uma sessão: access token + refresh token.
 * `exec(sql, params)` permite rodar dentro de uma transação (txQuery) ou fora (query).
 */
async function createSession(exec, user, meta, familia = crypto.randomUUID()) {
  const refreshToken = await storeRefreshToken(exec, user.idusuario, familia, meta);
  const token = signAccessToken(user);
  const { exp, iat } = jsonwebtoken.decode(token);
  return { token, refresh_token: refreshToken, expiresIn: exp - iat };
}

const invalidRefresh = () =>
  new ApiError(401, 'Refresh token inválido ou expirado', { code: 'INVALID_REFRESH_TOKEN' });

/**
 * Troca um refresh token por uma nova sessão (rotação: o token antigo deixa de valer).
 * Se um token JÁ USADO ou revogado for reapresentado, toda a família é revogada.
 */
async function rotateRefreshToken(rawToken, meta) {
  const hash = sha256(rawToken);

  const outcome = await withTransaction(async (conn) => {
    const exec = (sql, params) => txQuery(conn, sql, params);

    const rows = await exec(
      `SELECT idRefreshToken, usuario_idusuario, familia, usado_em, revogado_em,
              (expira_em <= UTC_TIMESTAMP()) AS expirado
         FROM refresh_token WHERE token_hash = ? LIMIT 1 FOR UPDATE`,
      [hash]
    );
    const row = rows[0];
    if (!row) return { status: 'invalid' };

    if (row.usado_em || row.revogado_em) {
      // Reuso: pode indicar roubo. Revoga a cadeia inteira (o commit acontece antes do erro).
      await exec(
        'UPDATE refresh_token SET revogado_em = UTC_TIMESTAMP() WHERE familia = ? AND revogado_em IS NULL',
        [row.familia]
      );
      return { status: 'reuse' };
    }
    if (row.expirado) return { status: 'expired' };

    const users = await exec(
      'SELECT idusuario, Fazenda_idFazenda FROM usuario WHERE idusuario = ? LIMIT 1',
      [row.usuario_idusuario]
    );
    if (!users[0]) return { status: 'invalid' };

    await exec('UPDATE refresh_token SET usado_em = UTC_TIMESTAMP() WHERE idRefreshToken = ?', [
      row.idRefreshToken,
    ]);
    // A fazenda é lida do banco: um token renovado sempre reflete o vínculo atual.
    const session = await createSession(exec, users[0], meta, row.familia);
    return { status: 'ok', session, idusuario: users[0].idusuario };
  });

  if (outcome.status !== 'ok') throw invalidRefresh();
  return outcome;
}

/** Revoga a família do refresh token informado (logout). Silencioso se não existir. */
async function revokeFamilyByToken(rawToken) {
  const rows = await query('SELECT familia FROM refresh_token WHERE token_hash = ? LIMIT 1', [
    sha256(rawToken),
  ]);
  if (!rows[0]) return;
  await query(
    'UPDATE refresh_token SET revogado_em = UTC_TIMESTAMP() WHERE familia = ? AND revogado_em IS NULL',
    [rows[0].familia]
  );
}

/** Revoga todas as sessões do usuário (logout em todos os dispositivos / troca de senha). */
async function revokeAllForUser(idusuario) {
  await query(
    'UPDATE refresh_token SET revogado_em = UTC_TIMESTAMP() WHERE usuario_idusuario = ? AND revogado_em IS NULL',
    [idusuario]
  );
}

/** Remove registros antigos (tokens vencidos há mais de 7 dias, convites vencidos há mais de 30). */
async function purgeExpired() {
  await query('DELETE FROM refresh_token WHERE expira_em < DATE_SUB(UTC_TIMESTAMP(), INTERVAL 7 DAY)');
  await query('DELETE FROM convite_fazenda WHERE expira_em < DATE_SUB(UTC_TIMESTAMP(), INTERVAL 30 DAY)');
}

module.exports = {
  signAccessToken,
  requestMeta,
  createSession,
  rotateRefreshToken,
  revokeFamilyByToken,
  revokeAllForUser,
  purgeExpired,
};
