const router = require('express').Router();
const { z } = require('zod');
const { query } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { wrap, HttpError } = require('../middleware/error');

// Toutes les routes de ce fichier nécessitent d'être connecté
router.use(authenticate);

const categorySchema = z.object({
  name: z.string().min(2, 'Le nom doit faire au moins 2 caractères').max(100),
});

// GET /api/categories (avec recherche optionnelle ?q=)
router.get('/', wrap(async (req, res) => {
  const { q } = req.query;
  let sql = 'SELECT * FROM categories';
  const params = [];

  if (q) {
    params.push(`%${q}%`);
    sql += ` WHERE name ILIKE $1`;
  }
  
  sql += ' ORDER BY name ASC';
  
  const { rows } = await query(sql, params);
  res.json({ data: rows });
}));

// POST /api/categories (Admin / Manager uniquement)
router.post('/', authorize('admin', 'manager'), validate(categorySchema), wrap(async (req, res) => {
  const { name } = req.body;
  const { rows } = await query(
    'INSERT INTO categories (name) VALUES ($1) RETURNING *',
    [name]
  );
  res.status(201).json(rows[0]);
}));

// PUT /api/categories/:id (Admin / Manager uniquement)
router.put('/:id', authorize('admin', 'manager'), validate(categorySchema), wrap(async (req, res) => {
  const { name } = req.body;
  const { rows } = await query(
    'UPDATE categories SET name = $1 WHERE id = $2 RETURNING *',
    [name, req.params.id]
  );
  
  if (!rows[0]) throw new HttpError(404, 'Catégorie introuvable');
  res.json(rows[0]);
}));

// DELETE /api/categories/:id (Admin / Manager uniquement)
router.delete('/:id', authorize('admin', 'manager'), wrap(async (req, res) => {
  const { rowCount } = await query('DELETE FROM categories WHERE id = $1', [req.params.id]);
  
  if (!rowCount) throw new HttpError(404, 'Catégorie introuvable');
  res.status(204).end();
}));

module.exports = router;