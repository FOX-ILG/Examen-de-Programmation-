// Routes d'authentification : login et profil de l'utilisateur connecté.
const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { z } = require('zod');
const rateLimit = require('express-rate-limit');

const { query } = require('../db');
const { validate } = require('../middleware/validate');
const { authenticate } = require('../middleware/auth');
const { wrap } = require('../middleware/error');

const router = express.Router();

// Schéma de validation du login.
const loginSchema = z.object({
  email: z.string().email('email invalide'),
  password: z.string().min(1, 'mot de passe requis'),
});

// Limite : 10 tentatives par 15 minutes (par IP).
const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) => {
    res.status(429).json({ error: 'Trop de tentatives, réessayez plus tard' });
  },
});

// POST /api/auth/login
router.post(
  '/login',
  loginLimiter,
  validate(loginSchema),
  wrap(async (req, res) => {
    const email = req.body.email.toLowerCase().trim();
    const { password } = req.body;

    // Recherche insensible à la casse : on stocke/comparons en minuscules.
    const result = await query('SELECT * FROM users WHERE LOWER(email) = $1', [email]);
    const user = result.rows[0];

    // Même message pour : absent, inactif ou mauvais mot de passe.
    if (!user || user.active === false) {
      return res.status(401).json({ error: 'Email ou mot de passe incorrect' });
    }

    const ok = await bcrypt.compare(password, user.password_hash);
    if (!ok) {
      return res.status(401).json({ error: 'Email ou mot de passe incorrect' });
    }

    // JWT contenant id, role, name.
    const token = jwt.sign(
      { id: user.id, role: user.role, name: user.name },
      process.env.JWT_SECRET,
      { expiresIn: process.env.JWT_EXPIRES_IN || '12h' }
    );

    return res.json({
      token,
      user: { id: user.id, name: user.name, email: user.email, role: user.role },
    });
  })
);

// GET /api/auth/me (authentifié)
router.get(
  '/me',
  authenticate,
  wrap(async (req, res) => {
    const result = await query(
      'SELECT id, name, email, role FROM users WHERE id = $1',
      [req.user.id]
    );
    const user = result.rows[0];
    if (!user) {
      return res.status(404).json({ error: 'Utilisateur introuvable' });
    }
    return res.json(user);
  })
);

module.exports = router;