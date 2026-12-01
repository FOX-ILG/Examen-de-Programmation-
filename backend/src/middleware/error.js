// Gestion centralisée des erreurs : HttpError, wrap, 404 et gestionnaire global.

// Erreur métier avec code HTTP.
class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

// Enveloppe une route async pour transmettre les erreurs à next().
function wrap(fn) {
  return (req, res, next) => {
    Promise.resolve(fn(req, res, next)).catch(next);
  };
}

// Route inconnue.
function notFound(req, res) {
  res.status(404).json({ error: 'Route introuvable' });
}

// Gestionnaire d'erreurs final : jamais de stack trace envoyée au client.
function errorHandler(err, req, res, next) {
  if (res.headersSent) {
    return next(err);
  }

  // Erreurs métier explicites.
  if (err.status) {
    return res.status(err.status).json({ error: err.message });
  }

  // Violation d'unicité PostgreSQL.
  if (err.code === '23505') {
    return res.status(409).json({ error: 'Cette valeur existe déjà (doublon)' });
  }

  // Violation de clé étrangère PostgreSQL.
  if (err.code === '23503') {
    return res.status(409).json({ error: "Opération impossible : élément lié à d'autres données" });
  }

  // Corps JSON mal formé.
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: 'JSON invalide' });
  }

  // Tout le reste : 500 sans détail technique côté client.
  console.error(err);
  return res.status(500).json({ error: 'Erreur interne du serveur' });
}

module.exports = { HttpError, wrap, notFound, errorHandler };