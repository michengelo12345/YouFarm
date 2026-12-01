'use strict';

const { ApiError, FieldError } = require('./errors');

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const DATETIME_RE = /^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}(:\d{2}(\.\d{1,6})?)?(Z|[+-]\d{2}:\d{2})?$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

const fail = (message) => {
  throw new FieldError(message);
};

/**
 * Converte e valida um valor segundo a especificação do campo.
 * Tipos: string, text, email, password, int, decimal, date, datetime, enum.
 * Retorna o valor normalizado ou `null` (campo opcional vazio).
 */
function coerce(spec, raw) {
  const isEmpty =
    raw === null ||
    raw === undefined ||
    (typeof raw === 'string' && raw.trim() === '' && spec.type !== 'password');
  if (isEmpty) {
    if (spec.required) fail('é obrigatório');
    return null;
  }

  switch (spec.type) {
    case 'string':
    case 'text': {
      if (typeof raw !== 'string') fail('deve ser um texto');
      const value = raw.trim();
      const max = spec.max ?? (spec.type === 'text' ? 65535 : 255);
      if (value.length > max) fail(`deve ter no máximo ${max} caracteres`);
      if (spec.min && value.length < spec.min) fail(`deve ter no mínimo ${spec.min} caracteres`);
      return value;
    }
    case 'email': {
      if (typeof raw !== 'string') fail('deve ser um texto');
      const value = raw.trim().toLowerCase();
      if (value.length > 120 || !EMAIL_RE.test(value)) fail('e-mail inválido');
      return value;
    }
    case 'password': {
      if (typeof raw !== 'string') fail('deve ser um texto');
      if (raw.length < (spec.min ?? 8)) fail(`deve ter no mínimo ${spec.min ?? 8} caracteres`);
      if (raw.length > (spec.max ?? 72)) fail(`deve ter no máximo ${spec.max ?? 72} caracteres`);
      return raw; // senhas nunca são alteradas (sem trim)
    }
    case 'int': {
      const n = typeof raw === 'string' && /^-?\d+$/.test(raw.trim()) ? Number(raw) : raw;
      if (!Number.isSafeInteger(n)) fail('deve ser um número inteiro');
      if (spec.min !== undefined && n < spec.min) fail(`deve ser maior ou igual a ${spec.min}`);
      if (spec.max !== undefined && n > spec.max) fail(`deve ser menor ou igual a ${spec.max}`);
      return n;
    }
    case 'decimal': {
      let n = raw;
      if (typeof raw === 'string') {
        const s = raw.trim().replace(',', '.');
        n = /^-?\d+(\.\d+)?$/.test(s) ? Number(s) : NaN;
      }
      if (typeof n !== 'number' || !Number.isFinite(n)) fail('deve ser um número');
      const min = spec.min ?? 0;
      const max = spec.max ?? 99999999.99;
      if (n < min) fail(`deve ser maior ou igual a ${min}`);
      if (n > max) fail(`deve ser menor ou igual a ${max}`);
      return Math.round(n * 100) / 100;
    }
    case 'date': {
      if (typeof raw !== 'string' || !DATE_RE.test(raw.trim())) fail('use o formato AAAA-MM-DD');
      const value = raw.trim();
      const d = new Date(`${value}T00:00:00Z`);
      if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== value) fail('data inválida');
      return value;
    }
    case 'datetime': {
      if (typeof raw !== 'string' || !DATETIME_RE.test(raw.trim())) {
        fail('use o formato ISO 8601 (AAAA-MM-DDTHH:MM:SSZ)');
      }
      const s = raw.trim().replace(' ', 'T');
      const hasTz = /(Z|[+-]\d{2}:\d{2})$/.test(s);
      const d = new Date(hasTz ? s : `${s}Z`); // sem fuso = UTC
      if (Number.isNaN(d.getTime())) fail('data/hora inválida');
      return d.toISOString().slice(0, 19).replace('T', ' ');
    }
    case 'enum': {
      if (!spec.values.includes(raw)) fail(`valores permitidos: ${spec.values.join(', ')}`);
      return raw;
    }
    default:
      throw new Error(`Tipo de campo desconhecido: ${spec.type}`);
  }
}

/**
 * Valida o corpo da requisição contra `fields`.
 * Apenas campos declarados são aceitos (proteção contra mass assignment).
 * `partial: true` (PUT) não exige campos obrigatórios ausentes.
 */
function validateBody(fields, body, { partial = false } = {}) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw new ApiError(400, 'Corpo da requisição inválido', { code: 'INVALID_BODY' });
  }
  const out = {};
  const details = [];

  for (const [name, spec] of Object.entries(fields)) {
    const present = Object.prototype.hasOwnProperty.call(body, name) && body[name] !== undefined;
    if (!present) {
      if (partial) continue;
      if (spec.default !== undefined) out[name] = spec.default;
      else if (spec.required) details.push({ field: name, message: 'é obrigatório' });
      continue;
    }
    try {
      out[name] = coerce(spec, body[name]);
    } catch (err) {
      if (err instanceof FieldError) details.push({ field: name, message: err.message });
      else throw err;
    }
  }

  if (details.length) {
    throw new ApiError(400, 'Dados inválidos', { code: 'VALIDATION_ERROR', details });
  }
  return out;
}

/** Valida um parâmetro de query string (filtro). */
function coerceValue(name, spec, raw) {
  try {
    return coerce({ ...spec, required: false }, raw);
  } catch (err) {
    if (err instanceof FieldError) {
      throw new ApiError(400, `Filtro inválido (${name}): ${err.message}`, { code: 'INVALID_FILTER' });
    }
    throw err;
  }
}

/** Converte para inteiro dentro de [min, max]; usado em LIMIT/OFFSET. */
function clampInt(raw, min, max, fallback) {
  const n = Number.parseInt(raw, 10);
  if (!Number.isInteger(n)) return fallback;
  return Math.min(max, Math.max(min, n));
}

module.exports = { validateBody, coerceValue, clampInt };
