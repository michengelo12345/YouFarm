'use strict';

const express = require('express');
const asyncHandler = require('../utils/asyncHandler');
const { authMiddleware, requireFazenda } = require('../middleware/auth');
const definitions = require('../resources/definitions');
const { crudRouter, validateId } = require('./crudRouter');
const authRoutes = require('./authRoutes');
const usuario = require('../controllers/usuarioController');
const fazenda = require('../controllers/fazendaController');
const vacinacao = require('../controllers/vacinacaoController');
const dashboard = require('../controllers/dashboardController');

const router = express.Router();
router.param('id', validateId);
router.param('animalId', validateId);

// --- Públicas (login, cadastro, refresh) ---
router.use('/auth', authRoutes);

// --- A partir daqui: access token válido; define req.user = { id, fazendaId } ---
router.use(authMiddleware);

router.get('/usuarios/me', asyncHandler(usuario.me));
router.put('/usuarios/me', asyncHandler(usuario.updateMe));
router.put('/usuarios/me/senha', asyncHandler(usuario.changePassword));

router.get('/fazenda', asyncHandler(fazenda.get));
router.post('/fazenda', asyncHandler(fazenda.create));
router.get('/fazendas', asyncHandler(fazenda.list));
router.post('/fazendas/:id/ativar', asyncHandler(fazenda.activate));

// --- A partir daqui: o usuário precisa ter fazenda (tenant) ---
router.use(requireFazenda);

router.put('/fazenda', asyncHandler(fazenda.update));
router.post('/fazenda/convites', asyncHandler(fazenda.createInvite));
router.get('/usuarios', asyncHandler(usuario.listMembers));
router.get('/dashboard', asyncHandler(dashboard.resumo));

// CarteiraVacinacao: CRUD completo. "proximas" vem antes de "/:id".
router.get('/vacinacoes/proximas', asyncHandler(vacinacao.upcoming));
router.get('/vacinacoes', asyncHandler(vacinacao.list));
router.get('/vacinacoes/:id', asyncHandler(vacinacao.get));
router.post('/vacinacoes', asyncHandler(vacinacao.create));
router.put('/vacinacoes/:id', asyncHandler(vacinacao.update));
router.delete('/vacinacoes/:id', asyncHandler(vacinacao.remove));
// Atalhos aninhados no animal
router.get('/animais/:animalId/vacinacoes', asyncHandler(vacinacao.listByAnimal));
router.post('/animais/:animalId/vacinacoes', asyncHandler(vacinacao.createForAnimal));

// CRUD com filtro obrigatório por Fazenda_idFazenda: animais, financeiro, plantio,
// estoque, medicamentos, maquinas, tarefas, vendas (ver resources/definitions.js)
for (const def of Object.values(definitions)) {
  router.use(`/${def.path}`, crudRouter(def));
}

module.exports = router;
