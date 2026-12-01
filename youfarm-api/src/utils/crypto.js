'use strict';

const crypto = require('crypto');

/** SHA-256 em hexadecimal (64 caracteres). */
const sha256 = (value) => crypto.createHash('sha256').update(value).digest('hex');

/** Epoch em ms -> 'AAAA-MM-DD HH:MM:SS' em UTC (formato do DATETIME). */
const utcTimestamp = (ms) => new Date(ms).toISOString().slice(0, 19).replace('T', ' ');

module.exports = { sha256, utcTimestamp };
