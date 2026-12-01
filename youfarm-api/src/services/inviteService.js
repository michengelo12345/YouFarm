'use strict';

const crypto = require('crypto');
const { sha256 } = require('../utils/crypto');

// Sem I, O, 0 e 1 para evitar confusão ao digitar. 32 símbolos x 10 posições = 50 bits.
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const CODE_LENGTH = 10;

/** Gera um código aleatório no formato XXXXX-XXXXX. */
function generateInviteCode() {
  let raw = '';
  for (let i = 0; i < CODE_LENGTH; i += 1) raw += ALPHABET[crypto.randomInt(ALPHABET.length)];
  return `${raw.slice(0, 5)}-${raw.slice(5)}`;
}

/** Ignora maiúsculas/minúsculas, hífens e espaços digitados pelo usuário. */
const normalizeInviteCode = (code) => String(code).toUpperCase().replace(/[^A-Z0-9]/g, '');

/** Retorna o hash do código, ou null se o formato for impossível. */
function hashInviteCode(code) {
  const normalized = normalizeInviteCode(code);
  if (normalized.length !== CODE_LENGTH) return null;
  return sha256(normalized);
}

module.exports = { generateInviteCode, hashInviteCode };
