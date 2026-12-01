const router = require('express').Router();
const { z } = require('zod');
const { query, withTransaction } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { wrap, HttpError } = require('../middleware/error');
const { receiptPdf } = require('../pdf');

router.use(authenticate);

const saleSchema = z.object({
  customer_name: z.string().max(120).nullish().transform((v) => v?.trim() || null),
  items: z.array(z.object({
    product_id: z.number().int(),
    quantity: z.number().int().min(1),
  })).min(1, 'Le panier est vide'),
});

// --- 1. ENREGISTRER UNE VENTE ---
router.post('/', validate(saleSchema), wrap(async (req, res) => {
  const { customer_name, items } = req.body;

  const sale = await withTransaction(async (db) => {
    let total = 0;
    const lines = [];

    for (const item of [...items].sort((a, b) => a.product_id - b.product_id)) {
      const { rows } = await db.query('SELECT id, name, price, stock FROM products WHERE id = $1 FOR UPDATE', [item.product_id]);
      const p = rows[0];
      
      if (!p) throw new HttpError(404, `Produit ${item.product_id} introuvable`);
      if (p.stock < item.quantity) throw new HttpError(400, `Stock insuffisant pour « ${p.name} » (reste ${p.stock})`);
      
      total += Number(p.price) * item.quantity;
      lines.push({ ...item, unit_price: p.price });
    }

    total = Number(total.toFixed(2));

    // On ajoute bien le statut 'completed' à la création
    const s = await db.query(
      'INSERT INTO sales (user_id, customer_name, total, status) VALUES ($1, $2, $3, \'completed\') RETURNING *',
      [req.user.id, customer_name, total]
    );

    for (const l of lines) {
      await db.query(
        'INSERT INTO sale_items (sale_id, product_id, quantity, unit_price) VALUES ($1, $2, $3, $4)',
        [s.rows[0].id, l.product_id, l.quantity, l.unit_price]
      );
      await db.query(
        'UPDATE products SET stock = stock - $1 WHERE id = $2', 
        [l.quantity, l.product_id]
      );
      await db.query(
        `INSERT INTO stock_movements (product_id, user_id, type, quantity, note) VALUES ($1, $2, 'out', $3, $4)`,
        [l.product_id, req.user.id, l.quantity, `Vente #${s.rows[0].id}`]
      );
    }
    return s.rows[0];
  });
  
  res.status(201).json(sale);
}));

// --- 2. HISTORIQUE DES VENTES ---
router.get('/', wrap(async (req, res) => {
  const { from, to, user_id, q } = req.query;
  const page = Math.max(1, Number(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, Number(req.query.limit) || 20));
  
  const where = [];
  const params = [];

  if (req.user.role === 'vendeur') { 
    params.push(req.user.id); 
    where.push(`s.user_id = $${params.length}`); 
  } else if (user_id) { 
    params.push(Number(user_id)); 
    where.push(`s.user_id = $${params.length}`); 
  }
  
  if (from) { params.push(from); where.push(`s.created_at >= $${params.length}::date`); }
  if (to) { params.push(to); where.push(`s.created_at < ($${params.length}::date + 1)`); }
  if (q) { params.push(`%${q}%`); where.push(`s.customer_name ILIKE $${params.length}`); }
  
  const w = where.length ? `WHERE ${where.join(' AND ')}` : '';
  
  const count = await query(`SELECT COUNT(*) FROM sales s ${w}`, params);
  const { rows } = await query(
    `SELECT s.*, u.name AS user_name,
            (SELECT COALESCE(SUM(quantity),0) FROM sale_items WHERE sale_id = s.id)::int AS items_count
     FROM sales s 
     JOIN users u ON u.id = s.user_id 
     ${w}
     ORDER BY s.created_at DESC LIMIT $${params.length + 1} OFFSET $${params.length + 2}`, 
    [...params, limit, (page - 1) * limit]
  );
  
  res.json({ data: rows, page, limit, total: Number(count.rows[0].count) });
}));

// --- FONCTION DE CHARGEMENT D'UNE VENTE ---
async function loadSale(id, user) {
  const s = await query(
    `SELECT s.*, u.name AS user_name FROM sales s JOIN users u ON u.id = s.user_id WHERE s.id = $1`, [id]);
  const sale = s.rows[0];
  
  if (!sale) throw new HttpError(404, 'Vente introuvable');
  
  // CORRECTION : Number() ajouté ici pour que le vendeur puisse voir le détail de sa vente
  if (user.role === 'vendeur' && Number(sale.user_id) !== Number(user.id)) {
    throw new HttpError(403, 'Accès refusé');
  }
  
  const items = await query(
    `SELECT si.*, p.name AS product_name FROM sale_items si JOIN products p ON p.id = si.product_id
     WHERE si.sale_id = $1`, [id]);
     
  return { ...sale, items: items.rows };
}

// --- 3. DÉTAIL D'UNE VENTE ---
router.get('/:id', wrap(async (req, res) => res.json(await loadSale(req.params.id, req.user))));

// --- 4. REÇU PDF ---
router.get('/:id/receipt.pdf', wrap(async (req, res) => {
  const sale = await loadSale(req.params.id, req.user);
  res.setHeader('Content-Type', 'application/pdf');
  res.setHeader('Content-Disposition', `inline; filename="recu-${sale.id}.pdf"`);
  receiptPdf(sale).pipe(res);
}));

// --- 5. ANNULATION D'UNE VENTE ---
router.delete('/:id', wrap(async (req, res) => {
  await withTransaction(async (db) => {
    const { rows: sales } = await db.query('SELECT * FROM sales WHERE id = $1', [req.params.id]);
    const sale = sales[0];
    
    if (!sale) throw new HttpError(404, 'Vente introuvable');
    if (sale.status === 'cancelled') throw new HttpError(400, 'Cette vente est déjà annulée');

    // CORRECTION : Number() ajouté ici pour que le vendeur puisse annuler SES ventes
    if (req.user.role === 'vendeur' && Number(sale.user_id) !== Number(req.user.id)) {
      throw new HttpError(403, 'Vous ne pouvez annuler que vos propres ventes');
    }

    // On ne supprime pas la ligne, on change le statut
    await db.query('UPDATE sales SET status = \'cancelled\' WHERE id = $1', [req.params.id]);

    // On remet le stock
    const items = await db.query('SELECT product_id, quantity FROM sale_items WHERE sale_id = $1', [req.params.id]);
    for (const it of items.rows) {
      await db.query('UPDATE products SET stock = stock + $1 WHERE id = $2', [it.quantity, it.product_id]);
      await db.query(
        `INSERT INTO stock_movements (product_id, user_id, type, quantity, note) VALUES ($1, $2, 'in', $3, $4)`,
        [it.product_id, req.user.id, it.quantity, `Annulation vente #${req.params.id}`]
      );
    }
  }); // Fin de la transaction

  // On envoie la réponse SEULEMENT si la transaction a réussi
  res.status(200).json({ message: 'Vente annulée et stock restauré' });
}));

module.exports = router;