# Plan de groupe — présentation le 4 décembre

> Règle du sujet : **chaque membre doit pouvoir expliquer n'importe quelle partie du code.**
> Chacun a donc une partie « principale » à maîtriser à fond, mais tout le monde lit le reste.
> (Prévu pour 4 personnes — à adapter. À 3 : fusionner les parts C et D. À 5 : séparer A en base de données / API.)

## Répartition

| Part | Sujet | Fichiers principaux |
|---|---|---|
| **A — Backend & sécurité** | Serveur Express, JWT, rôles, validation, transactions | `backend/src/server.js`, `middleware/*`, `routes/auth.js`, `routes/users.js`, `routes/sales.js` |
| **B — Base de données & données métier** | Schéma SQL, produits, catégories, fournisseurs, mouvements de stock | `backend/schema.sql`, `routes/products.js`, `routes/simpleCrud.js`, `initDb.js` |
| **C — App : produits, caisse, scan** | Écrans produits, formulaire, caisse, scanner | `screens/products_screen.dart`, `product_form_screen.dart`, `pos_screen.dart`, `scanner_screen.dart` |
| **D — App : auth, dashboard, PDF, UX** | Connexion, navigation par rôle, graphiques, rapports, APK | `main.dart`, `providers/`, `services/api.dart`, `screens/login, home, dashboard, sales, more, users, manage`, `routes/dashboard.js`, `routes/reports.js`, `pdf.js` |

## Calendrier (28 nov → 4 déc)

| Jour | Objectif |
|---|---|
| Sam 28 | Installer l'environnement, lancer le backend + l'app en local, chacun se connecte avec les 3 rôles |
| Dim 29 | Chacun lit et teste **sa** partie, note 3 questions/réponses sur son code |
| Lun 30 | Corrections / ajustements (nom, couleurs, données de démo réalistes) |
| Mar 1 | Chacun lit les parties des autres (échange 15 min par part) |
| Mer 2 | Build de l'APK, installation sur **tous** les téléphones, test de la démo complète |
| Jeu 3 | Répétition de la présentation chronométrée, plan B si pas de Wi-Fi |
| **Ven 4** | **Présentation** |

## Déroulé de démo conseillé (≈ 10 min)

1. **Contexte** (1 min) : boutique, problème résolu, architecture Flutter → API → PostgreSQL.
2. **Connexion vendeur** : faire une vente par scan de code-barres, ouvrir le reçu PDF. Montrer qu'il n'a pas accès au dashboard.
3. **Connexion gérant** : dashboard (KPI, graphiques), alerte de stock bas, réapprovisionnement d'un produit, recherche/filtres, rapport PDF.
4. **Connexion admin** : création d'un utilisateur, changement de rôle.
5. **Backend** : montrer le schéma, une route protégée par rôle, la transaction de vente, la sécurité.
6. **Innovations** citées explicitement : scan, alertes, historique de stock, annulation avec remise en stock, thème sombre.

## Questions probables du jury (à préparer)

- Pourquoi JWT ? Où est stocké le token sur le téléphone ?
- Comment évitez-vous de vendre plus que le stock disponible quand deux vendeurs vendent en même temps ? (→ `FOR UPDATE` + transaction)
- Comment protégez-vous contre l'injection SQL ? (→ requêtes paramétrées, liste blanche pour `ORDER BY`)
- Que se passe-t-il si un vendeur appelle directement l'URL du dashboard ? (→ 403, contrôle côté serveur)
- Comment l'app sait-elle quels onglets afficher ? (→ `HomeScreen`, selon `auth.role`)
- Comment est généré le PDF ? Où ? (→ `pdfkit` côté serveur, affiché par `printing` côté app)
