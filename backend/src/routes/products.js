const router = require('express').Router();
const { z } = require('zod');
const { query, withTransaction } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { wrap, HttpError } = require('../middleware/error');

router.use(authenticate);

const productSchema = z.object({
  name: z.string().min(2).max(150),
  barcode: z.string().max(64).nullish().transform((v) => v || null),
  category_id: z.number().int().nullish(),
  supplier_id: z.number().int().nullish(),
  cost_price: z.number().min(0).default(0),
  price: z.number().min(0),
  stock: z.number().int().min(0).default(0),
  min_stock: z.number().int().min(0).default(5),
});

const BASE = `
  SELECT p.*, c.name AS category_name, s.name AS supplier_name
  FROM products p
  LEFT JOIN categories c ON c.id = p.category_id
  LEFT JOIN suppliers s ON s.id = p.supplier_id`;

// Liste avec recherche, filtres, tri et pagination
// ?q=&category_id=&supplier_id=&low_stock=true&sort=name|price|stock&order=asc|desc&page=1&limit=20
router.get('/', wrap(async (req, res) => {
  const { q, category_id, supplier_id, low_stock, sort = 'name', order = 'asc' } = req.query;
  const page = Math.max(1, Number(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, Number(req.query.limit) || 20));

  const where = [];
  const params = [];
  if (q) { params.push(`%${q}%`); where.push(`(unaccent(p.name) ILIKE unaccent($${params.length}) OR unaccent(p.barcode) ILIKE unaccent($${params.length}))`); }
  if (category_id) { params.push(Number(category_id)); where.push(`p.category_id = $${params.length}`); }
  if (supplier_id) { params.push(Number(supplier_id)); where.push(`p.supplier_id = $${params.length}`); }
  if (low_stock === 'true') where.push('p.stock <= p.min_stock');
  const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';

  // Liste blanche pour éviter l'injection SQL dans ORDER BY
  const sortCol = { name: 'p.name', price: 'p.price', stock: 'p.stock', created: 'p.created_at' }[sort] || 'p.name';
  const dir = order === 'desc' ? 'DESC' : 'ASC';

  const count = await query(`SELECT COUNT(*) FROM products p ${whereSql}`, params);
  const { rows } = await query(
    `${BASE} ${whereSql} ORDER BY ${sortCol} ${dir} LIMIT ${limit} OFFSET ${(page - 1) * limit}`, params);
  res.json({ data: rows, page, limit, total: Number(count.rows[0].count) });
}));

// Recherche par code-barres (scan)
router.get('/barcode/:code', wrap(async (req, res) => {
  const { rows } = await query(`${BASE} WHERE p.barcode = $1`, [req.params.code]);
  if (!rows[0]) throw new HttpError(404, 'Aucun produit pour ce code-barres');
  res.json(rows[0]);
}));

router.get('/:id', wrap(async (req, res) => {
  const { rows } = await query(`${BASE} WHERE p.id = $1`, [req.params.id]);
  if (!rows[0]) throw new HttpError(404, 'Produit introuvable');
  res.json(rows[0]);
}));

router.post('/', authorize('admin', 'manager'), validate(productSchema), wrap(async (req, res) => {
  const p = req.body;
  const product = await withTransaction(async (db) => {
    const { rows } = await db.query(
      `INSERT INTO products (name, barcode, category_id, supplier_id, cost_price, price, stock, min_stock)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [p.name, p.barcode, p.category_id ?? null, p.supplier_id ?? null, p.cost_price, p.price, p.stock, p.min_stock]);
    if (p.stock > 0) {
      await db.query(
        `INSERT INTO stock_movements (product_id, user_id, type, quantity, note) VALUES ($1,$2,'in',$3,'Stock initial')`,
        [rows[0].id, req.user.id, p.stock]);
    }
    return rows[0];
  });
  res.status(201).json(product);
}));

// Le stock ne se modifie pas ici : utiliser /:id/stock pour garder l'historique
router.put('/:id', authorize('admin', 'manager'), validate(productSchema.omit({ stock: true })), wrap(async (req, res) => {
  const p = req.body;
  const { rows } = await query(
    `UPDATE products SET name=$1, barcode=$2, category_id=$3, supplier_id=$4,
       cost_price=$5, price=$6, min_stock=$7 WHERE id=$8 RETURNING *`,
    [p.name, p.barcode, p.category_id ?? null, p.supplier_id ?? null, p.cost_price, p.price, p.min_stock, req.params.id]);
  if (!rows[0]) throw new HttpError(404, 'Produit introuvable');
  res.json(rows[0]);
}));

router.delete('/:id', authorize('admin', 'manager'), wrap(async (req, res) => {
  const { rowCount } = await query('DELETE FROM products WHERE id = $1', [req.params.id]);
  if (!rowCount) throw new HttpError(404, 'Produit introuvable');
  res.status(204).end();
}));

// Mouvement de stock : entrée (réapprovisionnement), sortie (perte) ou ajustement (inventaire)
const movementSchema = z.object({
  type: z.enum(['in', 'out', 'adjust']),
  quantity: z.number().int().min(0),
  note: z.string().max(300).nullish(),
});

router.post('/:id/stock', authorize('admin', 'manager'), validate(movementSchema), wrap(async (req, res) => {
  const { type, quantity, note } = req.body;
  const product = await withTransaction(async (db) => {
    const cur = await db.query('SELECT stock FROM products WHERE id = $1 FOR UPDATE', [req.params.id]);
    if (!cur.rows[0]) throw new HttpError(404, 'Produit introuvable');
    const old = cur.rows[0].stock;
    const next = type === 'in' ? old + quantity : type === 'out' ? old - quantity : quantity;
    if (next < 0) throw new HttpError(400, 'Stock insuffisant pour cette sortie');
    const { rows } = await db.query('UPDATE products SET stock = $1 WHERE id = $2 RETURNING *', [next, req.params.id]);
    await db.query(
      `INSERT INTO stock_movements (product_id, user_id, type, quantity, note) VALUES ($1,$2,$3,$4,$5)`,
      [req.params.id, req.user.id, type, type === 'adjust' ? next - old : quantity, note ?? null]);
    return rows[0];
  });
  res.json(product);
}));

router.get('/:id/movements', authorize('admin', 'manager'), wrap(async (req, res) => {
  const { rows } = await query(
    `SELECT m.*, u.name AS user_name FROM stock_movements m
     LEFT JOIN users u ON u.id = m.user_id
     WHERE m.product_id = $1 ORDER BY m.created_at DESC LIMIT 100`, [req.params.id]);
  res.json(rows);
}));

module.exports = router;
