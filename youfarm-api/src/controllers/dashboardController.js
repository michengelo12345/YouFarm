'use strict';

const { query } = require('../config/db');
const { fetchUpcoming } = require('./vacinacaoController');

const variacao = (atual, anterior) =>
  anterior === 0 ? null : Math.round(((atual - anterior) / Math.abs(anterior)) * 1000) / 10;

/** Dados da tela "Dados gerais": contagens, finanças do mês e alertas. */
async function resumo(req, res) {
  const f = req.user.fazendaId;

  const [contagens, financeiro, vacinacoes] = await Promise.all([
    query(
      `SELECT
         (SELECT COUNT(*) FROM animais
           WHERE Fazenda_idFazenda = ? AND status NOT IN ('Vendido', 'Falecido')) AS animais,
         (SELECT COUNT(*) FROM plantio
           WHERE Fazenda_idFazenda = ?
             AND (data_colheita IS NULL OR data_colheita >= CURDATE())) AS plantacoes`,
      [f, f]
    ),
    query(
      `SELECT DATE_FORMAT(data, '%Y-%m') AS mes, tipo, SUM(valor) AS total
         FROM financeiro
        WHERE Fazenda_idFazenda = ?
          AND data >= DATE_SUB(DATE_FORMAT(CURDATE(), '%Y-%m-01'), INTERVAL 5 MONTH)
        GROUP BY mes, tipo`,
      [f]
    ),
    fetchUpcoming(f, 30, 5),
  ]);

  // Últimos 6 meses, do mais antigo ao atual
  const now = new Date();
  const meses = [];
  for (let i = 5; i >= 0; i -= 1) {
    const d = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - i, 1));
    meses.push(d.toISOString().slice(0, 7));
  }
  const total = (mes, tipo) =>
    Number(financeiro.find((r) => r.mes === mes && r.tipo === tipo)?.total ?? 0);
  const historico = meses.map((mes) => {
    const receita = total(mes, 'Receita');
    const despesa = total(mes, 'Despesa');
    return { mes, receita, despesa, lucro: Math.round((receita - despesa) * 100) / 100 };
  });
  const atual = historico[5];
  const anterior = historico[4];

  res.json({
    data: {
      animais: Number(contagens[0].animais),
      plantacoes: Number(contagens[0].plantacoes),
      mes_atual: atual,
      variacao_lucro: variacao(atual.lucro, anterior.lucro),
      variacao_gastos: variacao(atual.despesa, anterior.despesa),
      historico,
      vacinacoes_proximas: vacinacoes,
    },
  });
}

module.exports = { resumo };
