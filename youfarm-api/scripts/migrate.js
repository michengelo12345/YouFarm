'use strict';

/**
 * Aplica, em ordem, os arquivos de db/migrations/*.sql que ainda não foram
 * executados (controle na tabela schema_migrations).
 * Usa DB_MIGRATE_USER/DB_MIGRATE_PASSWORD (com permissão de DDL) se definidos.
 */
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
const { db } = require('../src/config/env');
const { buildSsl } = require('../src/config/db');

async function main() {
  const conn = await mysql.createConnection({
    host: db.host,
    port: db.port,
    database: db.database,
    user: db.migrateUser || db.user,
    password: db.migrateUser ? db.migratePassword : db.password,
    charset: 'utf8mb4',
    multipleStatements: true, // só nesta conexão de migração, nunca no pool da API
    ssl: buildSsl(),
  });

  try {
    await conn.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
      name VARCHAR(255) NOT NULL PRIMARY KEY,
      applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);

    const [rows] = await conn.query('SELECT name FROM schema_migrations');
    const applied = new Set(rows.map((r) => r.name));

    const dir = path.join(__dirname, '..', 'db', 'migrations');
    const files = fs.readdirSync(dir).filter((f) => f.endsWith('.sql')).sort();

    for (const file of files) {
      if (applied.has(file)) {
        console.log(`- ${file}: já aplicada`);
        continue;
      }
      console.log(`> Aplicando ${file}...`);
      await conn.query(fs.readFileSync(path.join(dir, file), 'utf8'));
      await conn.execute('INSERT INTO schema_migrations (name) VALUES (?)', [file]);
      console.log(`  ${file}: ok`);
    }
    console.log('Migrações concluídas.');
  } finally {
    await conn.end();
  }
}

main().catch((err) => {
  console.error('Falha na migração:', err.message);
  process.exit(1);
});
