'use strict';

require('dotenv').config();

function required(name) {
  const value = process.env[name];
  if (!value || !value.trim()) {
    throw new Error(`Variável de ambiente obrigatória ausente: ${name}`);
  }
  return value;
}

function integer(name, fallback) {
  const raw = process.env[name];
  if (raw === undefined || raw === '') return fallback;
  const n = Number.parseInt(raw, 10);
  if (!Number.isInteger(n)) throw new Error(`${name} deve ser um número inteiro`);
  return n;
}

const jwtSecret = required('JWT_SECRET');
if (jwtSecret.length < 32) {
  throw new Error('JWT_SECRET deve ter pelo menos 32 caracteres');
}

const nodeEnv = process.env.NODE_ENV || 'development';

module.exports = Object.freeze({
  nodeEnv,
  isProd: nodeEnv === 'production',
  port: integer('PORT', 3000),
  trustProxy: integer('TRUST_PROXY', 0),
  corsOrigins: (process.env.CORS_ORIGINS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean),
  db: Object.freeze({
    host: required('DB_HOST'),
    port: integer('DB_PORT', 3306),
    database: required('DB_NAME'),
    user: required('DB_USER'),
    password: required('DB_PASSWORD'),
    connectionLimit: integer('DB_CONNECTION_LIMIT', 10),
    ssl: process.env.DB_SSL === 'true',
    sslCa: process.env.DB_SSL_CA || '',
    migrateUser: process.env.DB_MIGRATE_USER || '',
    migratePassword: process.env.DB_MIGRATE_PASSWORD || '',
  }),
  jwt: Object.freeze({
    secret: jwtSecret,
    // Access token curto; a sessão longa fica por conta do refresh token.
    expiresIn: process.env.JWT_EXPIRES_IN || '15m',
    issuer: 'youfarm-api',
  }),
  refreshTokenTtlDays: integer('REFRESH_TOKEN_TTL_DAYS', 30),
  inviteTtlHours: integer('INVITE_TTL_HOURS', 168),
  bcryptRounds: integer('BCRYPT_ROUNDS', 12),
});
