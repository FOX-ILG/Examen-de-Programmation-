// Connexion PostgreSQL partagée + utilitaire de transaction.
const { Pool } = require('pg');

// Pool unique pour toute l'application.
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
});

// Exécute une requête SQL paramétrée ($1, $2, ...).
async function query(text, params) {
  return pool.query(text, params);
}

// Exécute fn(client) dans une transaction : BEGIN / COMMIT, ROLLBACK en cas d'erreur.
async function withTransaction(fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err; // on relance l'erreur pour que la route la traite
  } finally {
    client.release(); // toujours libérer le client
  }
}

module.exports = { pool, query, withTransaction };