// Script destructif : recrée le schéma et insère les données de démonstration.
const fs = require('fs');
const path = require('path');
const bcrypt = require('bcryptjs');
require('dotenv').config();

const { pool } = require('./db');

async function main() {
  const client = await pool.connect();
  try {
    // 1) Lecture et exécution de schema.sql (le fichier est déjà valide).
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

    // 3) Catégories.
    const categories = ['Boissons', 'Alimentation', 'Hygiène', 'Électronique'];
    const categoryIds = {};
    for (const name of categories) {
      const r = await client.query(
        'INSERT INTO categories (name) VALUES ($1) RETURNING id',
        [name]
      );
      categoryIds[name] = r.rows[0].id;
    }

    // 4) Fournisseurs.
    const suppliers = [
      ['Distriboissons SARL', '01 23 45 67 89', 'contact@distriboissons.fr', '12 rue des Vignes, 75011 Paris'],
      ['Fraîche Attitude', '01 98 76 54 32', 'commandes@fraiche-attitude.fr', '45 avenue du Marché, 69002 Lyon'],
      ['ÉlectroPlus', '04 56 78 90 12', 'info@electroplus.fr', '8 boulevard Voltaire, 33000 Bordeaux'],
    ];
    const supplierIds = [];
    for (const [name, phone, email, address] of suppliers) {
      const r = await client.query(
        'INSERT INTO suppliers (name, phone, email, address) VALUES ($1, $2, $3, $4) RETURNING id',
        [name, phone, email, address]
      );
      supplierIds.push(r.rows[0].id);
    }

    // 5) Produits : 8 produits, codes-barres 13 chiffres distincts,
    //    prix d'achat < prix de vente, stock 3..120, min_stock 5..30,
    //    au moins 2 en stock bas (stock <= min_stock).
    const products = [
      ['Eau minérale 1,5 L (pack de 6)', '3760000000001', 'Boissons', 0, 2.10, 3.50, 80, 20],
      ['Café moulu 250 g', '3760000000002', 'Alimentation', 1, 3.20, 5.90, 40, 15],
      ['Savon de Marseille', '3760000000003', 'Hygiène', 1, 0.90, 1.80, 120, 30],
      ['Câble USB-C 1 m', '3760000000004', 'Électronique', 2, 2.50, 6.90, 60, 15],
      ['Jus d\'orange 1 L', '3760000000005', 'Boissons', 0, 1.20, 2.30, 5, 20],   // stock bas
      ['Riz long grain 1 kg', '3760000000006', 'Alimentation', 1, 1.40, 2.60, 3, 10], // stock bas
      ['Dentifrice 75 ml', '3760000000007', 'Hygiène', 1, 1.10, 2.20, 50, 12],
      ['Chargeur USB 5 W', '3760000000008', 'Électronique', 2, 3.00, 7.50, 25, 8],
    ];
    for (const [name, barcode, category, supplierIndex, costPrice, price, stock, minStock] of products) {
      await client.query(
        `INSERT INTO products
           (name, barcode, category_id, supplier_id, cost_price, price, stock, min_stock)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)`,
        [name, barcode, categoryIds[category], supplierIds[supplierIndex], costPrice, price, stock, minStock]
      );
    }

    console.log('Données de démonstration insérées.');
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