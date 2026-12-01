'use strict';

const express = require('express');
const asyncHandler = require('../utils/asyncHandler');
const { ApiError } = require('../utils/errors');
const { createCrud } = require('../controllers/crudFactory');

/** Valida parâmetros de rota numéricos (ex.: /animais/:id). */
function validateId(req, res, next, value) {
  if (!/^\d{1,10}$/.test(value)) {
    return next(new ApiError(400, 'ID inválido', { code: 'INVALID_ID' }));
  }
  return next();
}

function crudRouter(def) {
  const crud = createCrud(def);
  const router = express.Router();
  router.param('id', validateId);
  router.get('/', asyncHandler(crud.list));
  router.get('/:id', asyncHandler(crud.get));
  router.post('/', asyncHandler(crud.create));
  router.put('/:id', asyncHandler(crud.update));
  router.delete('/:id', asyncHandler(crud.remove));
  return router;
}

module.exports = { crudRouter, validateId };
