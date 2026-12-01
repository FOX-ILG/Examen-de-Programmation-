const express = require('express');
const { query } = require('../db');
const { authenticate, authorize } = require('../middleware/auth');
const { validate } = require('../middleware/validate');
const { wrap, HttpError } = require('../middleware/error');

// Fabrique un CRUD pour une table simple.
// Lecture : tous les rôles connectés. Écriture : admin & manager.
function simpleCrud({ table, label, schema, fields, searchField = 'name' }) {
  const router = express.Router();
  router.use(authenticate);
  const cols = fields.join(', ');

  router.get('/', wrap(async (req, res) => {
    const { q } = req.query;
    const params = [];
    let sql = `SELECT id, ${cols} FROM ${table}`;
    if (q) { params.push(`%${q}%`); sql += ` WHERE ${searchField} ILIKE $1`; }
    const { rows } = await query(sql + ' ORDER BY name', params);
    res.json(rows);
  }));

  router.get('/:id', wrap(async (req, res) => {
    const { rows } = await query(`SELECT id, ${cols} FROM ${table} WHERE id = $1`, [req.params.id]);
    if (!rows[0]) throw new HttpError(404, `${label} introuvable`);
    res.json(rows[0]);
  }));

  router.post('/', authorize('admin', 'manager'), validate(schema), wrap(async (req, res) => {
    const values = fields.map((f) => req.body[f] ?? null);
    const placeholders = fields.map((_, i) => `$${i + 1}`).join(', ');
    const { rows } = await query(
      `INSERT INTO ${table} (${cols}) VALUES (${placeholders}) RETURNING id, ${cols}`, values);
    res.status(201).json(rows[0]);
  }));

  router.put('/:id', authorize('admin', 'manager'), validate(schema), wrap(async (req, res) => {
    const values = fields.map((f) => req.body[f] ?? null);
    const sets = fields.map((f, i) => `${f} = $${i + 1}`).join(', ');
    const { rows } = await query(
      `UPDATE ${table} SET ${sets} WHERE id = $${fields.length + 1} RETURNING id, ${cols}`,
      [...values, req.params.id]);
    if (!rows[0]) throw new HttpError(404, `${label} introuvable`);
    res.json(rows[0]);
  }));

  router.delete('/:id', authorize('admin', 'manager'), wrap(async (req, res) => {
    const { rowCount } = await query(`DELETE FROM ${table} WHERE id = $1`, [req.params.id]);
    if (!rowCount) throw new HttpError(404, `${label} introuvable`);
    res.status(204).end();
  }));

  return router;
}

module.exports = simpleCrud;
