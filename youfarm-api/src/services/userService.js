'use strict';

const { query } = require('../config/db');

/** Colunas públicas do usuário. `senha_hash` NUNCA é selecionada aqui. */
const USER_COLS =
  'idusuario, nome, funcao, email, datanasc, telefone, foto_url, Fazenda_idFazenda';

async function findUserById(id) {
  const rows = await query(`SELECT ${USER_COLS} FROM usuario WHERE idusuario = ? LIMIT 1`, [id]);
  return rows[0] || null;
}

const FAZENDA_COLS = 'idFazenda, nome, endereco, tamanho, data_criacao';

async function findFazendaById(id) {
  if (!id) return null;
  const rows = await query(`SELECT ${FAZENDA_COLS} FROM fazenda WHERE idFazenda = ? LIMIT 1`, [id]);
  return rows[0] || null;
}

module.exports = { USER_COLS, FAZENDA_COLS, findUserById, findFazendaById };
