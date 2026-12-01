const router = require('express').Router();
const { query } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { wrap } = require('../middleware/error');

router.use(authenticate);
router.use(authorize('admin', 'manager')); // Seuls les admins et managers y ont accès

// GET /api/dashboard
router.get('/', wrap(async (req, res) => {
  // 1. KPI globaux (CA total, nombre de ventes, produits en stock bas)
  // On ne compte que les ventes qui ne sont PAS annulées
  const kpi = await query(`
    SELECT 
      (SELECT COALESCE(SUM(total), 0) FROM sales WHERE status != 'cancelled') as total_revenue,
      (SELECT COUNT(*) FROM sales WHERE status != 'cancelled') as total_sales,
      (SELECT COUNT(*) FROM products WHERE stock <= min_stock) as low_stock_count
  `);

  // 2. Ventes des 7 derniers jours (pour le graphique)
  const salesChart = await query(`
    SELECT 
      TO_CHAR(created_at, 'Dy') as day,
      DATE(created_at) as date,
      SUM(total) as revenue
    FROM sales
    WHERE created_at >= NOW() - INTERVAL '7 days' AND status != 'cancelled'
    GROUP BY DATE(created_at), TO_CHAR(created_at, 'Dy')
    ORDER BY DATE(created_at) ASC
  `);

  // 3. Top 5 des produits les plus vendus
  const topProducts = await query(`
    SELECT p.name, SUM(si.quantity) as total_sold
    FROM sale_items si
    JOIN products p ON p.id = si.product_id
    JOIN sales s ON s.id = si.sale_id
    WHERE s.status != 'cancelled'
    GROUP BY p.id, p.name
    ORDER BY total_sold DESC
    LIMIT 5
  `);

  res.json({
    kpi: kpi.rows[0],
    salesChart: salesChart.rows,
    topProducts: topProducts.rows
  });
}));

module.exports = router;