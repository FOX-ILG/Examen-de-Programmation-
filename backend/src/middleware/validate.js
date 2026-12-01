// Validation du corps de requête avec un schéma zod.
function validate(schemaZod) {
  return (req, res, next) => {
    const result = schemaZod.safeParse(req.body);
    if (!result.success) {
      // Format "champ: message" pour chaque erreur.
      const details = result.error.issues.map((issue) => {
        const field = issue.path.length ? issue.path.join('.') : 'corps';
        return `${field}: ${issue.message}`;
      });
      return res.status(400).json({ error: 'Données invalides', details });
    }
    // On remplace le corps par la version validée et typée.
    req.body = result.data;
    return next();
  };
}

module.exports = { validate };