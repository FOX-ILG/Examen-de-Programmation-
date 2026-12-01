const router = require('express').Router();
const { z } = require('zod');
const bcrypt = require('bcryptjs');
const { query } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { wrap, HttpError } = require('../middleware/error');

// SEUL L'ADMIN PEUT GÉRER LES UTILISATEURS
router.use(authenticate);
router.use(authorize('admin'));

const userSchema = z.object({
  name: z.string().min(2, 'Le nom est trop court').max(100),
  email: z.string().email('Email invalide').max(150),
  role: z.enum(['admin', 'manager', 'vendeur']),
  active: z.boolean().default(true),
});

const createUserSchema = userSchema.extend({
  password: z.string().min(6, 'Le mot de passe doit faire au moins 6 caractères'),
});

// GET /api/users (Liste des utilisateurs)
router.get('/', wrap(async (req, res) => {
  const { rows } = await query(
    'SELECT id, name, email, role, active, created_at FROM users ORDER BY name ASC'
  );
  res.json({ data: rows });
}));

// POST /api/users (Créer un utilisateur)
router.post('/', validate(createUserSchema), wrap(async (req, res) => {
  const { name, email, password, role, active } = req.body;
  
  // On hache le mot de passe (coût 10)
  const passwordHash = await bcrypt.hash(password, 10);
  
  const { rows } = await query(
    `INSERT INTO users (name, email, password_hash, role, active) 
     VALUES ($1, $2, $3, $4, $5) RETURNING id, name, email, role, active`,
    [name, email.toLowerCase().trim(), passwordHash, role, active]
  );
  res.status(201).json(rows[0]);
}));

// PUT /api/users/:id (Modifier un utilisateur)
router.put('/:id', validate(userSchema), wrap(async (req, res) => {
  const { name, email, role, active } = req.body;
  
  const { rows } = await query(
    `UPDATE users SET name=$1, email=$2, role=$3, active=$4 
     WHERE id=$5 RETURNING id, name, email, role, active`,
    [name, email.toLowerCase().trim(), role, active, req.params.id]
  );
  
  if (!rows[0]) throw new HttpError(404, 'Utilisateur introuvable');
  res.json(rows[0]);
}));

// DELETE /api/users/:id (Supprimer un utilisateur)
router.delete('/:id', wrap(async (req, res) => {
  // Sécurité : on ne peut pas se supprimer soi-même
  if (Number(req.params.id) === Number(req.user.id)) {
    throw new HttpError(400, 'Vous ne pouvez pas supprimer votre propre compte');
  }

  const { rowCount } = await query('DELETE FROM users WHERE id = $1', [req.params.id]);
  if (!rowCount) throw new HttpError(404, 'Utilisateur introuvable');
  res.status(204).end();
}));

module.exports = router;