// Script destructif : recrée le schéma et insère les données de démonstration.
const fs = require('fs');
const path = require('path');
const bcrypt = require('bcryptjs');
require('dotenv').config();

const { pool } = require('./db');

async function main() {
  const client = await pool.connect();
  try {
    // 1) Lecture et exécution de schema.sql.
    const schemaPath = path.join(__dirname, '..', 'schema.sql');
    const schemaSql = fs.readFileSync(schemaPath, 'utf8');
    await client.query(schemaSql);
    console.log('Schéma recréé.');

    // 2) Utilisateurs (mot de passe commun : password123, coût bcrypt 10).
    const passwordHash = await bcrypt.hash('password123', 10);
    const users = [
      ['Administrateur', 'admin@stockshop.com', 'admin'],
      ['Marie Manager', 'manager@stockshop.com', 'manager'],
      ['Victor Vendeur', 'vendeur@stockshop.com', 'vendeur'],
    ];
    for (const [name, email, role] of users) {
      await client.query(
        'INSERT INTO users (name, email, password_hash, role) VALUES ($1, $2, $3, $4)',
        [name, email, passwordHash, role]
      );
    }

    // 3) Catégories pharmaceutiques
    const categories = ['Antalgiques', 'Antibiotiques', 'Anti-inflammatoires', 'Vitamines'];
    const categoryIds = {};
    for (const name of categories) {
      const r = await client.query(
        'INSERT INTO categories (name) VALUES ($1) RETURNING id',
        [name]
      );
      categoryIds[name] = r.rows[0].id;
    }

    // 4) Fournisseurs (Laboratoires pharmaceutiques)
    const suppliers = [
      ['Cooper Pharma', '01 23 45 67 89', 'contact@cooper.ma', 'Zone Industrielle, Casablanca'],
      ['Sanofi Maroc', '01 98 76 54 32', 'commandes@sanofi.ma', 'Boulevard Zerktouni, Casablanca'],
      ['Maphar', '04 56 78 90 12', 'info@maphar.ma', 'Avenue Hassan II, Rabat'],
    ];
    const supplierIds = [];
    for (const [name, phone, email, address] of suppliers) {
      const r = await client.query(
        'INSERT INTO suppliers (name, phone, email, address) VALUES ($1, $2, $3, $4) RETURNING id',
        [name, phone, email, address]
      );
      supplierIds.push(r.rows[0].id);
    }

    // 5) Médicaments (Produits)
    const products = [
      // [name, barcode, category, supplierIndex, cost_price, price, stock, min_stock]
      ['Doliprane 1000mg (Boîte de 8)', '3760000000001', 'Antalgiques', 0, 8.50, 15.00, 80, 20],
      ['Amoxicilline 500mg (Gélules)', '3760000000002', 'Antibiotiques', 1, 25.00, 42.50, 40, 15],
      ['Ibuprofène 400mg', '3760000000003', 'Anti-inflammatoires', 2, 12.00, 22.00, 120, 30],
      ['Vitamine C 500mg (Comprimés)', '3760000000004', 'Vitamines', 0, 18.00, 30.00, 60, 15],
      ['Efferalgan 500mg', '3760000000005', 'Antalgiques', 1, 9.00, 16.50, 5, 20],   // Stock bas (Rouge)
      ['Spasfon Lyoc 80mg', '3760000000006', 'Antalgiques', 2, 15.00, 28.00, 8, 10], // Stock bas (Orange)
      ['Smecta 3g (Sachets)', '3760000000007', 'Antalgiques', 0, 14.00, 25.00, 50, 12],
      ['Paracétamol générique 500mg', '3760000000008', 'Antalgiques', 1, 5.00, 12.00, 25, 8],
    ];
    for (const [name, barcode, category, supplierIndex, costPrice, price, stock, minStock] of products) {
      await client.query(
        `INSERT INTO products
           (name, barcode, category_id, supplier_id, cost_price, price, stock, min_stock)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
        [name, barcode, categoryIds[category], supplierIds[supplierIndex], costPrice, price, stock, minStock]
      );
    }

    console.log('Données de démonstration (Pharmacie) insérées.');
    console.log('');
    console.log('Comptes de démo (mot de passe : password123) :');
    console.log('  admin@stockshop.com    -> admin');
    console.log('  manager@stockshop.com  -> manager');
    console.log('  vendeur@stockshop.com  -> vendeur');
  } finally {
    client.release();
    await pool.end();
  }
}

main().catch((err) => {
  console.error('Erreur initDb :', err.message);
  process.exit(1);
});