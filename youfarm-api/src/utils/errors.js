'use strict';

/** Erro de negócio/validação com status HTTP. */
class ApiError extends Error {
  constructor(status, message, { code, details } = {}) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code || 'ERROR';
    this.details = details;
  }
}

/** Erro interno de validação de um campo (convertido em ApiError 400). */
class FieldError extends Error {}

module.exports = { ApiError, FieldError };
