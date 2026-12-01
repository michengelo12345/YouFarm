'use strict';

const jsonwebtoken = require('jsonwebtoken');
const { jwt: jwtConfig } = require('../config/env');
const { query } = require('../config/db');
const { ApiError } = require('../utils/errors');

const unauthorized = (message, code) => new ApiError(401, message, { code });

/**
 * Valida o access token (Authorization: Bearer <jwt>) e injeta o contexto do
 * tenant na requisição:
 *
 *   req.user.id        -> idusuario
 *   req.user.fazendaId -> Fazenda_idFazenda (ou null, se o usuário ainda não tem fazenda)
 *
 * Além da assinatura, confere no banco que o usuário ainda existe e que a
 * fazenda do token é a atual. Assim, tokens de usuários removidos ou com
 * vínculo alterado deixam de funcionar imediatamente (TOKEN_OUTDATED: renove
 * a sessão em POST /auth/refresh). Nenhum controller lê a fazenda do corpo,
 * da URL ou da query string: ela vem sempre daqui.
 */
async function authMiddleware(req, res, next) {
  try {
    const [scheme, token] = (req.headers.authorization || '').split(' ');
    if (scheme !== 'Bearer' || !token) {
      throw unauthorized('Autenticação necessária', 'UNAUTHENTICATED');
    }

    let payload;
    try {
      payload = jsonwebtoken.verify(token, jwtConfig.secret, {
        algorithms: ['HS256'],
        issuer: jwtConfig.issuer,
      });
    } catch (err) {
      throw err.name === 'TokenExpiredError'
        ? unauthorized('Token expirado', 'TOKEN_EXPIRED')
        : unauthorized('Token inválido', 'INVALID_TOKEN');
    }

    const idusuario = payload.idusuario;
    if (!Number.isSafeInteger(idusuario) || idusuario < 1 || payload.sub !== String(idusuario)) {
      throw unauthorized('Token inválido', 'INVALID_TOKEN');
    }

    const rows = await query('SELECT Fazenda_idFazenda FROM usuario WHERE idusuario = ? LIMIT 1', [
      idusuario,
    ]);
    if (!rows[0]) throw unauthorized('Token inválido', 'INVALID_TOKEN');

    const fazendaAtual = rows[0].Fazenda_idFazenda ?? null;
    if (fazendaAtual !== (payload.Fazenda_idFazenda ?? null)) {
      throw unauthorized('Token desatualizado; renove a sessão', 'TOKEN_OUTDATED');
    }

    req.user = { id: idusuario, fazendaId: fazendaAtual };
    next();
  } catch (err) {
    next(err);
  }
}

/** Bloqueia rotas de dados enquanto o usuário não tiver fazenda. */
function requireFazenda(req, res, next) {
  if (!req.user || !req.user.fazendaId) {
    return next(
      new ApiError(403, 'Crie sua fazenda ou use um código de convite antes de continuar', {
        code: 'FAZENDA_REQUIRED',
      })
    );
  }
  return next();
}

module.exports = { authMiddleware, requireFazenda };
