const router = require('express').Router();
const { z } = require('zod');
const { query } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { wrap, HttpError } = require('../middleware/error');

// Toutes les routes de ce fichier nécessitent d'être connecté
router.use(authenticate);

const supplierSchema = z.object({
  name: z.string().min(2, 'Le nom doit faire au moins 2 caractères').max(150),
  phone: z.string().max(30).nullish().transform((v) => v || null),
  email: z.string().email('Email invalide').max(150).nullish().transform((v) => v || null),
  address: z.string().nullish().transform((v) => v || null),
});

// GET /api/suppliers (avec recherche optionnelle ?q=)
router.get('/', wrap(async (req, res) => {
  const { q } = req.query;
  let sql = 'SELECT * FROM suppliers';
  const params = [];

  if (q) {
    params.push(`%${q}%`);
    // Recherche sur le nom, l'email ou le téléphone
    sql += ` WHERE name ILIKE $1 OR email ILIKE $1 OR phone ILIKE $1`;
  }
  
  sql += ' ORDER BY name ASC';
  
  const { rows } = await query(sql, params);
  res.json({ data: rows });
}));

// POST /api/suppliers (Admin / Manager uniquement)
router.post('/', authorize('admin', 'manager'), validate(supplierSchema), wrap(async (req, res) => {
  const { name, phone, email, address } = req.body;
  const { rows } = await query(
    `INSERT INTO suppliers (name, phone, email, address) 
     VALUES ($1, $2, $3, $4) RETURNING *`,
    [name, phone, email, address]
  );
  res.status(201).json(rows[0]);
}));

// PUT /api/suppliers/:id (Admin / Manager uniquement)
router.put('/:id', authorize('admin', 'manager'), validate(supplierSchema), wrap(async (req, res) => {
  const { name, phone, email, address } = req.body;
  const { rows } = await query(
    `UPDATE suppliers 
     SET name = $1, phone = $2, email = $3, address = $4 
     WHERE id = $5 RETURNING *`,
    [name, phone, email, address, req.params.id]
  );
  
  if (!rows[0]) throw new HttpError(404, 'Fournisseur introuvable');
  res.json(rows[0]);
}));

// DELETE /api/suppliers/:id (Admin / Manager uniquement)
router.delete('/:id', authorize('admin', 'manager'), wrap(async (req, res) => {
  const { rowCount } = await query('DELETE FROM suppliers WHERE id = $1', [req.params.id]);
  
  if (!rowCount) throw new HttpError(404, 'Fournisseur introuvable');
  res.status(204).end();
}));

module.exports = router;