'use strict';

const bcrypt = require('bcryptjs');
const { query, withTransaction, txQuery } = require('../config/db');
const { bcryptRounds } = require('../config/env');
const { ApiError } = require('../utils/errors');
const { validateBody } = require('../utils/validation');
const { findUserById, findFazendaById } = require('../services/userService');
const { hashInviteCode } = require('../services/inviteService');
const {
  createSession,
  requestMeta,
  rotateRefreshToken,
  revokeFamilyByToken,
  revokeAllForUser,
} = require('../services/tokenService');

// Hash falso: iguala o tempo de resposta quando o e-mail não existe (evita enumerar contas).
const DUMMY_HASH = bcrypt.hashSync('senha-falsa-para-tempo-constante', bcryptRounds);

const registerFields = {
  nome: { type: 'string', max: 100, required: true },
  email: { type: 'email', required: true },
  senha: { type: 'password', min: 8, max: 72, required: true },
  funcao: { type: 'string', max: 45 },
  datanasc: { type: 'date' },
  telefone: { type: 'string', max: 20 },
  foto_url: { type: 'string', max: 255 },
  codigo_convite: { type: 'string', min: 4, max: 32 },
};

const fazendaFields = {
  nome: { type: 'string', max: 100, required: true },
  endereco: { type: 'string', max: 150 },
  tamanho: { type: 'decimal', min: 0, max: 99999999.99 },
};

const loginFields = {
  email: { type: 'email', required: true },
  senha: { type: 'password', min: 1, max: 128, required: true },
};

const refreshFields = {
  refresh_token: { type: 'string', min: 20, max: 200, required: true },
};

/** Valida o objeto `fazenda` aninhado, prefixando os campos nos detalhes do erro. */
function validateFazenda(body) {
  try {
    return validateBody(fazendaFields, body);
  } catch (err) {
    if (err instanceof ApiError && err.details) {
      err.details = err.details.map((d) => ({ ...d, field: `fazenda.${d.field}` }));
    }
    throw err;
  }
}

/** Resposta padrão de sessão: tokens + dados do usuário e da fazenda. */
async function sessionResponse(session, idusuario) {
  const usuario = await findUserById(idusuario);
  const fazenda = await findFazendaById(usuario.Fazenda_idFazenda);
  return { ...session, usuario, fazenda };
}

/**
 * POST /auth/register
 *
 * Cria o usuário (senha com bcrypt) e, opcionalmente, o vincula a uma fazenda:
 *   - "fazenda": { nome, endereco?, tamanho? }  -> cria uma fazenda nova
 *   - "codigo_convite": "XXXXX-XXXXX"           -> entra numa fazenda existente
 *   - nenhum dos dois                           -> usuário sem fazenda (use POST /fazenda depois)
 * Tudo acontece numa única transação: se qualquer etapa falhar, nada é gravado.
 */
async function register(req, res) {
  const d = validateBody(registerFields, req.body);
  const hasFazenda = req.body.fazenda !== undefined && req.body.fazenda !== null;

  if (hasFazenda && d.codigo_convite) {
    throw new ApiError(400, 'Informe "fazenda" OU "codigo_convite", não os dois', {
      code: 'VALIDATION_ERROR',
    });
  }
  const fazenda = hasFazenda ? validateFazenda(req.body.fazenda) : null;

  let conviteHash = null;
  if (d.codigo_convite) {
    conviteHash = hashInviteCode(d.codigo_convite);
    if (!conviteHash) {
      throw new ApiError(400, 'Convite inválido, expirado ou já utilizado', { code: 'INVALID_INVITE' });
    }
  }

  const senhaHash = await bcrypt.hash(d.senha, bcryptRounds);
  const meta = requestMeta(req);

  const { idusuario, session } = await withTransaction(async (conn) => {
    const exec = (sql, params) => txQuery(conn, sql, params);

    // Trava a linha do convite: dois cadastros simultâneos não conseguem usá-lo ao mesmo tempo.
    let convite = null;
    if (conviteHash) {
      const rows = await exec(
        `SELECT idConvite, Fazenda_idFazenda FROM convite_fazenda
          WHERE codigo_hash = ? AND usado_em IS NULL AND expira_em > UTC_TIMESTAMP()
          LIMIT 1 FOR UPDATE`,
        [conviteHash]
      );
      if (!rows[0]) {
        throw new ApiError(400, 'Convite inválido, expirado ou já utilizado', { code: 'INVALID_INVITE' });
      }
      convite = rows[0];
    }

    let inserted;
    try {
      inserted = await exec(
        `INSERT INTO usuario (nome, funcao, email, datanasc, telefone, senha_hash, foto_url)
         VALUES (?, ?, ?, ?, ?, ?, ?)`,
        [d.nome, d.funcao, d.email, d.datanasc, d.telefone, senhaHash, d.foto_url]
      );
    } catch (err) {
      if (err.code === 'ER_DUP_ENTRY') {
        throw new ApiError(409, 'E-mail já cadastrado', { code: 'EMAIL_IN_USE' });
      }
      throw err;
    }
    const userId = inserted.insertId;

    let fazendaId = null;
    if (fazenda) {
      const created = await exec('INSERT INTO fazenda (nome, endereco, tamanho) VALUES (?, ?, ?)', [
        fazenda.nome,
        fazenda.endereco,
        fazenda.tamanho,
      ]);
      fazendaId = created.insertId;
    } else if (convite) {
      fazendaId = convite.Fazenda_idFazenda;
      await exec('UPDATE convite_fazenda SET usado_em = UTC_TIMESTAMP(), usado_por = ? WHERE idConvite = ?', [
        userId,
        convite.idConvite,
      ]);
    }
    if (fazendaId) {
      await exec('UPDATE usuario SET Fazenda_idFazenda = ? WHERE idusuario = ?', [fazendaId, userId]);
      await exec('INSERT INTO usuario_fazenda (usuario_idusuario, Fazenda_idFazenda) VALUES (?, ?)', [
        userId,
        fazendaId,
      ]);
    }

    const sess = await createSession(exec, { idusuario: userId, Fazenda_idFazenda: fazendaId }, meta);
    return { idusuario: userId, session: sess };
  });

  res.status(201).json(await sessionResponse(session, idusuario));
}

/** POST /auth/login -> access token (idusuario + Fazenda_idFazenda) e refresh token. */
async function login(req, res) {
  const d = validateBody(loginFields, req.body);
  const rows = await query(
    'SELECT idusuario, senha_hash, Fazenda_idFazenda FROM usuario WHERE email = ? LIMIT 1',
    [d.email]
  );
  const row = rows[0];

  const ok = await bcrypt.compare(d.senha, row ? row.senha_hash : DUMMY_HASH);
  if (!row || !ok) {
    throw new ApiError(401, 'E-mail ou senha inválidos', { code: 'INVALID_CREDENTIALS' });
  }

  const session = await createSession(
    query,
    { idusuario: row.idusuario, Fazenda_idFazenda: row.Fazenda_idFazenda },
    requestMeta(req)
  );
  res.json(await sessionResponse(session, row.idusuario));
}

/** POST /auth/refresh -> nova sessão (o refresh token enviado é consumido). */
async function refresh(req, res) {
  const d = validateBody(refreshFields, req.body);
  const { session, idusuario } = await rotateRefreshToken(d.refresh_token, requestMeta(req));
  res.json(await sessionResponse(session, idusuario));
}

/** POST /auth/logout -> encerra a sessão do refresh token informado. */
async function logout(req, res) {
  const token = req.body && typeof req.body.refresh_token === 'string' ? req.body.refresh_token : '';
  if (token.length >= 20 && token.length <= 200) await revokeFamilyByToken(token);
  res.status(204).end(); // sempre 204: não revela se o token existia
}

/** POST /auth/logout-all (autenticado) -> encerra todas as sessões do usuário. */
async function logoutAll(req, res) {
  await revokeAllForUser(req.user.id);
  res.status(204).end();
}

module.exports = { register, login, refresh, logout, logoutAll };
