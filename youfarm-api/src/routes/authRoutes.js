'use strict';

const express = require('express');
const rateLimit = require('express-rate-limit');
const asyncHandler = require('../utils/asyncHandler');
const { authMiddleware } = require('../middleware/auth');
const auth = require('../controllers/authController');

const tooMany = {
  error: { code: 'TOO_MANY_REQUESTS', message: 'Muitas tentativas. Tente novamente mais tarde.' },
};

// Força bruta: 10 tentativas com falha por IP a cada 15 minutos.
const credentialsLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 10,
  skipSuccessfulRequests: true,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  message: tooMany,
});

const refreshLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 60,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  message: tooMany,
});

const router = express.Router();
router.post('/register', credentialsLimiter, asyncHandler(auth.register));
router.post('/login', credentialsLimiter, asyncHandler(auth.login));
router.post('/refresh', refreshLimiter, asyncHandler(auth.refresh));
router.post('/logout', refreshLimiter, asyncHandler(auth.logout));
router.post('/logout-all', authMiddleware, asyncHandler(auth.logoutAll));

module.exports = router;
