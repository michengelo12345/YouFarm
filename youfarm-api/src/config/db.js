'use strict';

const fs = require('fs');
const mysql = require('mysql2/promise');
const { db } = require('./env');

/** Opções de TLS para a conexão com o MySQL (ativadas por DB_SSL=true). */
function buildSsl() {
  if (!db.ssl) return undefined;
  const options = { rejectUnauthorized: true, minVersion: 'TLSv1.2' };
  if (db.sslCa) options.ca = fs.readFileSync(db.sslCa);
  return options;
}

const pool = mysql.createPool({
  host: db.host,
  port: db.port,
  user: db.user,
  password: db.password,
  database: db.database,
  waitForConnections: true,
  connectionLimit: db.connectionLimit,
  maxIdle: db.connectionLimit,
  idleTimeout: 60000,
  queueLimit: 0,
  enableKeepAlive: true,
  keepAliveInitialDelay: 10000,
  connectTimeout: 10000,
  charset: 'utf8mb4',
  timezone: 'Z',
  dateStrings: true, // DATE/DATETIME chegam como string, sem deslocamento de fuso
  decimalNumbers: true, // DECIMAL chega como número JS
  ssl: buildSsl(),
});

/**
 * Executa SQL com prepared statement (os valores NUNCA são concatenados ao SQL).
 * Retorna as linhas (SELECT) ou o ResultSetHeader (INSERT/UPDATE/DELETE).
 */
async function query(sql, params = []) {
  const safeParams = params.map((p) => (p === undefined ? null : p));
  const [result] = await pool.execute(sql, safeParams);
  return result;
}

/** Executa `fn(conn)` dentro de uma transação, com rollback em caso de erro. */
async function withTransaction(fn) {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const result = await fn(conn);
    await conn.commit();
    return result;
  } catch (err) {
    try {
      await conn.rollback();
    } catch (_) {
      /* conexão já perdida */
    }
    throw err;
  } finally {
    conn.release();
  }
}

/** Executa SQL numa transação já aberta (mesma proteção contra `undefined` do `query`). */
async function txQuery(conn, sql, params = []) {
  const [result] = await conn.execute(
    sql,
    params.map((p) => (p === undefined ? null : p))
  );
  return result;
}

async function ping() {
  await pool.query('SELECT 1');
}

module.exports = { pool, query, withTransaction, txQuery, ping, buildSsl };
