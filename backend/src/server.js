// Point d'entrée du serveur StockShop.
require('dotenv').config(); // dotenv en premier

const express = require('express');
const helmet = require('helmet');
const cors = require('cors');
// Vérification stricte du secret JWT avant tout démarrage.
if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
  console.error(
    'ERREUR : JWT_SECRET est absent ou fait moins de 32 caractères. ' +
      'Définissez-le dans le fichier .env (copié depuis .env.example).'
  );
  process.exit(1);
}

// Importation des routes
const authRoutes = require('./routes/auth');
const categoryRoutes = require('./routes/categories');
const supplierRoutes = require('./routes/suppliers');
const productRoutes = require('./routes/products');
const saleRoutes = require('./routes/sales');
const dashboardRoutes = require('./routes/dashboard');
const reportRoutes = require('./routes/reports');
const userRoutes = require('./routes/users');

const { notFound, errorHandler } = require('./middleware/error');

const app = express();

app.use(helmet());
app.use(cors());
app.use(express.json({ limit: '1mb' }));

// Sonde de santé.
app.get('/api/health', (req, res) => {
  res.json({ status: 'ok' });
});

// Routes métier.
app.use('/api/auth', authRoutes);
app.use('/api/categories', categoryRoutes);
app.use('/api/suppliers', supplierRoutes);
app.use('/api/products', productRoutes);
app.use('/api/sales', saleRoutes);
app.use('/api/dashboard', dashboardRoutes);
app.use('/api/reports', reportRoutes);
app.use('/api/users', userRoutes);


// 404 puis gestionnaire d'erreurs (toujours en dernier).
app.use(notFound);
app.use(errorHandler);

const port = process.env.PORT || 3000;
app.listen(port, '0.0.0.0', () => {
  console.log(`StockShop API démarrée sur http://localhost:${port}`);
});