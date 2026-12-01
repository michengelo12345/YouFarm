'use strict';

const { ApiError } = require('../utils/errors');

function notFound(req, res) {
  res.status(404).json({ error: { code: 'NOT_FOUND', message: 'Rota não encontrada' } });
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, req, res, next) {
  if (res.headersSent) return next(err);

  if (err instanceof ApiError) {
    return res.status(err.status).json({
      error: {
        code: err.code,
        message: err.message,
        ...(err.details ? { details: err.details } : {}),
      },
    });
  }

  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: { code: 'INVALID_JSON', message: 'JSON malformado' } });
  }
  if (err.type === 'entity.too.large') {
    return res
      .status(413)
      .json({ error: { code: 'PAYLOAD_TOO_LARGE', message: 'Corpo da requisição muito grande' } });
  }

  // Violação de CHECK. Usa o errno porque o nome do código varia (e o mysql2 confunde o 4025):
  // 3819 = MySQL 8.0.16+, 4025 = MariaDB.
  if (err.errno === 3819 || err.errno === 4025) {
    return res.status(400).json({
      error: { code: 'CONSTRAINT_VIOLATED', message: 'Os dados violam uma regra de validação' },
    });
  }

  // Erros do MySQL com significado para o cliente
  switch (err.code) {
    case 'ER_DUP_ENTRY':
      return res
        .status(409)
        .json({ error: { code: 'DUPLICATE', message: 'Já existe um registro com esses dados' } });
    case 'ER_ROW_IS_REFERENCED_2':
      return res.status(409).json({
        error: { code: 'IN_USE', message: 'Registro em uso por outros dados e não pode ser excluído' },
      });
    case 'ER_NO_REFERENCED_ROW_2':
      return res
        .status(400)
        .json({ error: { code: 'INVALID_REFERENCE', message: 'Referência inválida' } });
    default:
      break;
  }

  // Detalhes ficam só no log do servidor; o cliente recebe mensagem genérica.
  console.error(err);
  return res
    .status(500)
    .json({ error: { code: 'INTERNAL_ERROR', message: 'Erro interno do servidor' } });
}

module.exports = { notFound, errorHandler };
