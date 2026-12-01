// tests/smoke.js — Test automatique de l'API StockShop.
// Node 22, zéro dépendance (fetch natif). Prérequis : serveur + base démarrés.
// Usage : npm test   (ou node tests/smoke.js depuis backend/)
//
// Ce script crée puis supprime ses propres données (suffixe unique) : il peut
// être relancé plusieurs fois sans polluer la base. Il sort en code 1 dès
// qu'un test échoue, pour intégration dans une CI.

const BASE = process.env.API_URL || 'http://127.0.0.1:3000/api';

// Compteurs globaux.
let ok = 0;
let ko = 0;

// Appel HTTP JSON. Ajoute Authorization si un token est fourni.
// raw=true → on garde les premiers octets (pour vérifier %PDF des rapports).
async function call(method, path, { body, token, raw } = {}) {
  const headers = { Accept: 'application/json' };
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (token) headers.Authorization = `Bearer ${token}`;

  let res;
  try {
    res = await fetch(BASE + path, {
      method,
      headers,
      body: body !== undefined ? JSON.stringify(body) : undefined,
    });
  } catch (err) {
    // Erreur réseau : le serveur n'est probablement pas lancé.
    throw new Error(`Serveur injoignable (${method} ${path}) : ${err.message}`);
  }

  const contentType = res.headers.get('content-type') || '';
  let data = null;
  let bytes = null;

  if (res.status === 204) {
    // Pas de corps : ne pas tenter de lire (fetch lèverait une erreur).
    return { status: 204, data: null, contentType, bytes: null };
  }

  if (raw) {
    const buf = Buffer.from(await res.arrayBuffer());
    bytes = buf.subarray(0, 5).toString('latin1');
    // Certains JSON d'erreur peuvent être renvoyés même avec raw=true.
    if (contentType.includes('application/json')) {
      try { data = JSON.parse(buf.toString('utf8')); } catch { data = null; }
    }
  } else if (contentType.includes('application/json')) {
    data = await res.json().catch(() => null);
  } else {
    // Réponse non JSON et non raw : on consomme pour ne pas laisser le socket ouvert.
    await res.text().catch(() => {});
  }

  return { status: res.status, data, contentType, bytes };
}

// Vérifie une condition et met à jour les compteurs. Affiche toujours le nom.
function check(name, condition, detail) {
  if (condition) {
    ok++;
    console.log(`${name}`);
  } else {
    ko++;
    console.log(`${name}${detail ? ` — ${detail}` : ''}`);
  }
}

// Détail utile pour un échec : statut + corps JSON sérialisé.
function dbg(res) {
  const body = res.data ? JSON.stringify(res.data) : '<pas de JSON>';
  return `statut=${res.status} corps=${body}`;
}

// --------------------------------------------------------------------------
// Programme principal.
// --------------------------------------------------------------------------
(async () => {
  console.log(`Cible : ${BASE}`);

  // 1. Santé
  {
    const r = await call('GET', '/health');
    check('1. GET /health → 200 et status=ok', r.status === 200 && r.data?.status === 'ok', dbg(r));
  }

  // 2. Connexions admin, manager, vendeur
  const tokens = {};
  let vendeurId = null;
  {
    for (const who of ['admin', 'manager', 'vendeur']) {
      const r = await call('POST', '/auth/login', {
        body: { email: `${who}@stockshop.com`, password: 'password123' },
      });
      check(`2. POST /auth/login ${who} → 200 + token`, r.status === 200 && typeof r.data?.token === 'string', dbg(r));
      if (r.status === 200) {
        tokens[who] = r.data.token;
        if (who === 'vendeur') vendeurId = r.data.user?.id;
      }
    }
    check('2b. id du vendeur récupéré', Number.isInteger(vendeurId), `vendeurId=${vendeurId}`);
  }

  // 3. Mauvais mot de passe → 401
  {
    const r = await call('POST', '/auth/login', {
      body: { email: 'admin@stockshop.com', password: 'wrong' },
    });
    check('3. Login mauvais mdp → 401 + message', r.status === 401 && r.data?.error === 'Email ou mot de passe incorrect', dbg(r));
  }

  // 4. /auth/me
  {
    const good = await call('GET', '/auth/me', { token: tokens.admin });
    check('4a. GET /auth/me (admin) → 200 role=admin', good.status === 200 && good.data?.role === 'admin', dbg(good));

    const none = await call('GET', '/auth/me');
    check('4b. GET /auth/me sans token → 401', none.status === 401, dbg(none));

    const bad = await call('GET', '/auth/me', { token: 'abc' });
    check('4c. GET /auth/me token invalide → 401', bad.status === 401, dbg(bad));
  }

  // 5. POST /products corps invalide → 400
  {
    const r = await call('POST', '/products', {
      token: tokens.manager,
      body: { name: 'x' }, // prix manquant
    });
    check('5. POST /products invalide → 400 "Données invalides"', r.status === 400 && r.data?.error === 'Données invalides', dbg(r));
  }

  // Suffixe unique pour toutes les données créées dans cette exécution.
  const suffix = Date.now();

  // 6. Liste paginée
  {
    const r = await call('GET', '/products?limit=3', { token: tokens.vendeur });
    check('6. GET /products?limit=3 → 3 éléments, total >= 8',
      r.status === 200 && Array.isArray(r.data?.data) && r.data.data.length === 3 && r.data.total >= 8,
      dbg(r));
  }

  // 7. Recherche
  {
    const r = await call('GET', '/products?q=eau', { token: tokens.vendeur });
    check('7. GET /products?q=eau → total >= 1', r.status === 200 && r.data.total >= 1, dbg(r));
  }

  // 8. Low stock
  {
    const r = await call('GET', '/products?low_stock=true', { token: tokens.manager });
    const rows = r.data?.data || [];
    const allLow = rows.every((p) => Number(p.stock) <= Number(p.min_stock));
    check('8. GET /products?low_stock=true → tous low, >= 2',
      r.status === 200 && rows.length >= 2 && allLow, dbg(r));
  }

  // 9. Tri prix décroissant
  {
    const r = await call('GET', '/products?sort=price&order=desc&limit=2');
    const rows = r.data?.data || [];
    const okSort = rows.length === 2 && Number(rows[0].price) >= Number(rows[1].price);
    check('9. GET /products?sort=price&order=desc → 1er >= 2e', okSort, dbg(r));
  }

  // 10. Recherche code-barres
  {
    const r = await call('GET', '/products/barcode/3760000000001', { token: tokens.vendeur });
    check('10. GET /products/barcode/3760000000001 → 200 + même barcode',
      r.status === 200 && r.data?.barcode === '3760000000001', dbg(r));
  }

  // 11. POST /products avec vendeur → 403
  {
    const r = await call('POST', '/products', {
      token: tokens.vendeur,
      body: { name: 'Nope', price: 1, cost_price: 0, stock: 0, min_stock: 0 },
    });
    check('11. POST /products (vendeur) → 403', r.status === 403, dbg(r));
  }

  // 12. POST /products manager → 201 (id conservé pour la suite)
  let productId = null;
  const productBarcode = `T${suffix}`;
  {
    const r = await call('POST', '/products', {
      token: tokens.manager,
      body: {
        name: `Test ${suffix}`,
        barcode: productBarcode,
        price: 5,
        cost_price: 2,
        stock: 10,
        min_stock: 3,
      },
    });
    check('12. POST /products (manager) → 201', r.status === 201 && Number.isInteger(r.data?.id), dbg(r));
    if (r.status === 201) productId = r.data.id;
  }

  // 13. Barcode en doublon → 409
  {
    const r = await call('POST', '/products', {
      token: tokens.manager,
      body: { name: 'Doublon', barcode: productBarcode, price: 1, cost_price: 0, stock: 0, min_stock: 0 },
    });
    check('13. POST /products barcode doublon → 409', r.status === 409, dbg(r));
  }

  // 14. PUT /products/:id
  {
    const r = await call('PUT', `/products/${productId}`, {
      token: tokens.manager,
      body: { name: `Test ${suffix} modifié`, barcode: productBarcode, price: 6, cost_price: 2, min_stock: 3 },
    });
    check('14. PUT /products/:id → 200 + nom modifié',
      r.status === 200 && r.data?.name === `Test ${suffix} modifié`, dbg(r));
  }

  // 15. Entrée de stock
  {
    const r = await call('POST', `/products/${productId}/stock`, {
      token: tokens.manager,
      body: { type: 'in', quantity: 5, note: 'réappro' },
    });
    check('15. POST /products/:id/stock in 5 → stock=15',
      r.status === 200 && Number(r.data?.stock) === 15, dbg(r));
  }

  // 16. Sortie trop grande → 400
  {
    const r = await call('POST', `/products/${productId}/stock`, {
      token: tokens.manager,
      body: { type: 'out', quantity: 99 },
    });
    check('16. POST /products/:id/stock out 99 → 400', r.status === 400, dbg(r));
  }

  // 17. Historique des mouvements
  {
    const r = await call('GET', `/products/${productId}/movements`, { token: tokens.manager });
    const rows = Array.isArray(r.data) ? r.data : [];
    check('17. GET /products/:id/movements → >= 2 mouvements',
      r.status === 200 && rows.length >= 2, dbg(r));
  }

  // 18. Création d'une vente (4 unités)
  let saleId = null;
  {
    const r = await call('POST', '/sales', {
      token: tokens.vendeur,
      body: { customer_name: 'Client test', items: [{ product_id: productId, quantity: 4 }] },
    });
    check('18. POST /sales (vendeur) → 201', r.status === 201 && Number.isInteger(r.data?.id), dbg(r));
    if (r.status === 201) saleId = r.data.id;
  }

  // 19. Stock décrémenté de 4 → 11
  {
    const r = await call('GET', `/products/${productId}`, { token: tokens.manager });
    check('19. GET /products/:id → stock=11', Number(r.data?.stock) === 11, dbg(r));
  }

  // 20. Vente avec quantité excessive → 400
  {
    const r = await call('POST', '/sales', {
      token: tokens.vendeur,
      body: { customer_name: 'X', items: [{ product_id: productId, quantity: 500 }] },
    });
    check('20. POST /sales quantité 500 → 400', r.status === 400, dbg(r));
  }

  // 21. GET /sales côté vendeur : uniquement ses ventes
  {
    const r = await call('GET', '/sales?limit=50', { token: tokens.vendeur });
    const rows = r.data?.data || [];
    const allMine = rows.every((s) => s.user_id === vendeurId);
    check('21. GET /sales (vendeur) → uniquement ses ventes',
      r.status === 200 && rows.length > 0 && allMine, dbg(r));
  }

  // 22. GET /sales côté manager : au moins la nôtre
  {
    const r = await call('GET', '/sales?limit=50', { token: tokens.manager });
    check('22. GET /sales (manager) → total >= 1', r.status === 200 && r.data.total >= 1, dbg(r));
  }

  // 23. Reçu PDF
  {
    const r = await call('GET', `/sales/${saleId}/receipt.pdf`, { token: tokens.vendeur, raw: true });
    check('23. GET /sales/:id/receipt.pdf → %PDF',
      r.status === 200 && r.contentType.includes('pdf') && r.bytes === '%PDF-', dbg(r));
  }

  // 24. DELETE sale côté vendeur → 403
  {
    const r = await call('DELETE', `/sales/${saleId}`, { token: tokens.vendeur });
    check('24. DELETE /sales/:id (vendeur) → 403', r.status === 403, dbg(r));
  }

  // 25. DELETE sale côté manager → 204
  {
    const r = await call('DELETE', `/sales/${saleId}`, { token: tokens.manager });
    check('25. DELETE /sales/:id (manager) → 204', r.status === 204, dbg(r));
  }

  // 26. Stock remis à 15
  {
    const r = await call('GET', `/products/${productId}`, { token: tokens.manager });
    check('26. GET /products/:id après annulation → stock=15', Number(r.data?.stock) === 15, dbg(r));
  }

  // 27. Dashboard manager
  {
    const r = await call('GET', '/dashboard', { token: tokens.manager });
    check('27. GET /dashboard (manager) → champs attendus',
      r.status === 200 && Array.isArray(r.data?.sales_last_7_days) && Array.isArray(r.data?.low_stock), dbg(r));
  }

  // 28. Dashboard vendeur → 403
  {
    const r = await call('GET', '/dashboard', { token: tokens.vendeur });
    check('28. GET /dashboard (vendeur) → 403', r.status === 403, dbg(r));
  }

  // 29. Rapport stock PDF
  {
    const r = await call('GET', '/reports/stock.pdf', { token: tokens.manager, raw: true });
    check('29. GET /reports/stock.pdf → %PDF',
      r.status === 200 && r.bytes === '%PDF-', dbg(r));
  }

  // 30. Rapport ventes PDF
  {
    const r = await call('GET', '/reports/sales.pdf?from=2026-01-01&to=2026-12-31', {
      token: tokens.manager, raw: true,
    });
    check('30. GET /reports/sales.pdf → %PDF',
      r.status === 200 && r.bytes === '%PDF-', dbg(r));
  }

  // 31. Catégories : création manager, suppression vendeur interdite
  let categoryId = null;
  {
    const c = await call('POST', '/categories', {
      token: tokens.manager, body: { name: `Cat ${suffix}` },
    });
    check('31a. POST /categories (manager) → 201', c.status === 201 && Number.isInteger(c.data?.id), dbg(c));
    if (c.status === 201) categoryId = c.data.id;

    const d = await call('DELETE', `/categories/${categoryId}`, { token: tokens.vendeur });
    check('31b. DELETE /categories/:id (vendeur) → 403', d.status === 403, dbg(d));
  }

  // 32. Fournisseurs : création valide + email invalide
  let supplierId = null;
  {
    const okRes = await call('POST', '/suppliers', {
      token: tokens.manager,
      body: { name: `Four ${suffix}`, phone: '1', email: 'a@b.cd', address: 'x' },
    });
    check('32a. POST /suppliers → 201', okRes.status === 201 && Number.isInteger(okRes.data?.id), dbg(okRes));
    if (okRes.status === 201) supplierId = okRes.data.id;

    const badRes = await call('POST', '/suppliers', {
      token: tokens.manager,
      body: { name: `Four ${suffix}2`, email: 'nimportequoi' },
    });
    check('32b. POST /suppliers email invalide → 400', badRes.status === 400, dbg(badRes));
  }

  // 33. Création utilisateur : pas de hash exposé, doublon interdit
  let userId = null;
  const testEmail = `t${suffix}@x.com`;
  {
    const r = await call('POST', '/users', {
      token: tokens.admin,
      body: { name: `User ${suffix}`, email: testEmail, password: 'secret12', role: 'vendeur' },
    });
    check('33a. POST /users → 201 sans password_hash',
      r.status === 201 && Number.isInteger(r.data?.id) && !('password_hash' in (r.data || {})), dbg(r));
    if (r.status === 201) userId = r.data.id;

    const dup = await call('POST', '/users', {
      token: tokens.admin,
      body: { name: 'Dup', email: testEmail, password: 'secret12', role: 'vendeur' },
    });
    check('33b. POST /users email doublon → 409', dup.status === 409, dbg(dup));
  }

  // 34. GET /users : manager interdit, admin OK sans hash
  {
    const badRes = await call('GET', '/users', { token: tokens.manager });
    check('34a. GET /users (manager) → 403', badRes.status === 403, dbg(badRes));

    const okRes = await call('GET', '/users', { token: tokens.admin });
    const rows = okRes.data?.data || [];
    const noHash = rows.every((u) => !('password_hash' in u));
    check('34b. GET /users (admin) → 200, aucun hash', okRes.status === 200 && noHash, dbg(okRes));
  }

  // 35. Nettoyage
  {
    const steps = [
      ['DELETE produit', 'DELETE', `/products/${productId}`, tokens.manager],
      ['DELETE catégorie', 'DELETE', `/categories/${categoryId}`, tokens.manager],
      ['DELETE fournisseur', 'DELETE', `/suppliers/${supplierId}`, tokens.manager],
      ['DELETE utilisateur', 'DELETE', `/users/${userId}`, tokens.admin],
    ];
    for (const [label, method, path, token] of steps) {
      const r = await call(method, path, { token });
      check(`35. ${label} → 204`, r.status === 204, dbg(r));
    }
  }

  // Bilan
  console.log('');
  console.log(`RÉSULTAT : ${ok} réussis, ${ko} échoués`);
  process.exit(ko > 0 ? 1 : 0);
})().catch((err) => {
  console.error('');
  if (err.message.startsWith('Serveur injoignable')) {
    console.error('❌ Serveur injoignable : lancez `npm start` dans un autre terminal.');
  } else {
    console.error(`❌ Erreur fatale pendant les tests : ${err.message}`);
  }
  console.error(`RÉSULTAT : ${ok} réussis, ${ko + 1} échoués`);
  process.exit(1);
});