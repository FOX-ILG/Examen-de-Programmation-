const router = require('express').Router();
const { query } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { wrap } = require('../middleware/error');
const { stockPdf, salesPdf } = require('../pdf');

router.use(authenticate);
router.use(authorize('admin', 'manager')); // Réservé aux admins et managers

// GET /api/reports/stock.pdf
router.get('/stock.pdf', wrap(async (req, res) => {
  // On récupère tous les produits avec le nom de leur catégorie
  const { rows } = await query(`
    SELECT p.*, c.name AS category_name 
    FROM products p 
    LEFT JOIN categories c ON c.id = p.category_id 
    ORDER BY p.name ASC
  `);
  
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', 'inline; filename="rapport-stock.pdf"');
  stockPdf(rows).pipe(res);
}));

// GET /api/reports/sales.pdf?from=...&to=...
router.get('/sales.pdf', wrap(async (req, res) => {
  const { from, to } = req.query;
  let sql = `
    SELECT s.*, u.name AS user_name 
    FROM sales s 
    JOIN users u ON u.id = s.user_id 
    WHERE s.status != 'cancelled'
  `;
  const params = [];

  if (from) { params.push(from); sql += ` AND s.created_at >= $${params.length}::date`; }
  if (to) { params.push(to); sql += ` AND s.created_at < ($${params.length}::date + 1)`; }
  
  sql += ` ORDER BY s.created_at DESC`;

  const { rows } = await query(sql, params);
  
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', 'inline; filename="rapport-ventes.pdf"');
  salesPdf(rows, { from, to }).pipe(res);
}));

module.exports = router;