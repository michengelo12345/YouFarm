'use strict';

const env = require('./config/env');
const app = require('./app');
const { pool } = require('./config/db');
const { purgeExpired } = require('./services/tokenService');

const server = app.listen(env.port, () => {
  console.log(`YouFarm API rodando na porta ${env.port} (${env.nodeEnv})`);
});

// Limpeza periódica de refresh tokens e convites vencidos (a cada 6 horas).
const purgeTimer = setInterval(() => {
  purgeExpired().catch((err) => console.error('Falha ao limpar tokens expirados:', err.message));
}, 6 * 60 * 60 * 1000);
purgeTimer.unref();

async function shutdown(signal) {
  console.log(`${signal} recebido: encerrando...`);
  clearInterval(purgeTimer);
  server.close(async () => {
    try {
      await pool.end();
    } finally {
      process.exit(0);
    }
  });
  setTimeout(() => process.exit(1), 10000).unref();
}

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
process.on('unhandledRejection', (reason) => console.error('unhandledRejection:', reason));
