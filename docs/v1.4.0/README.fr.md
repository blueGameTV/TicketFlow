# TicketFlow V1.4.0 — Documentation de développement

**Statut : développement et recette, pas de release stable.** Dernière version stable connue de ce projet : V1.3.2 sur `main`. Les travaux DEV1 à DEV12 et les correctifs UI/Security FIX1 à FIX8 ont été réalisés sur une instance Debian de développement.

## Objectifs du cycle

- **DEV1** : renforcement Apache/MariaDB, sauvegarde et diagnostic.
- **DEV2–DEV3** : initialisation administrative sécurisée par CLI et installateur autonome.
- **DEV4–DEV6** : exigences des mots de passe, limitation des connexions et durée d'inactivité administrable.
- **DEV7** : MFA/TOTP, QR, codes de récupération et deuxième étape de connexion.
- **DEV8** : MFA par e-mail reportée (système e-mail en BETA).
- **DEV9 et DEV9.1–DEV9.4** : TFMC, console administrateur root, logo, informations système et accès terminal.
- **DEV10** : gestionnaire de mises à jour et sauvegardes. Installation par archives et migrations automatisées à revalider.
- **DEV11** : présence des intervenants sur les tickets, rafraîchissement et contrôle des accès.
- **DEV12** : audit de prévalidation et documentation de recette.
- **FIX1–FIX8** : Services (politiques d'entreprise), login et MFA responsive, sidebar, menus, audit, codes d'erreur, changement et récupération de mots de passe.

## État du dépôt

Les opérations réalisées sur une machine Debian de développement **ne sont pas automatiquement répliquées dans GitHub**. La synchronisation doit prendre comme source les fichiers finaux de cette machine, et non reconstituer le résultat à partir de `main` au risque de supprimer des correctifs. Voir [Synchronisation](SYNCHRONISATION.fr.md).

Le dépôt peut contenir des éléments préparatoires avant que l'ensemble des sources de développement soit réconcilié : vérifier la présence des fichiers et ne pas supposer qu'une fonction documentée est déjà publiable.

## Sécurité

- Aucun secret (notamment `config/config.php`, `config/mfa.key`), dump SQL, données client, session ou journal sensible ne doit entrer dans Git.
- Réaliser sauvegarde **et restauration réelle** sur machine de recette avant les migrations.
- Exécuter `php scripts/healthcheck.php`, `php scripts/route_check.php`, les tests sécurité et PHP lint.
- Vérifier les droits Administrateur, IT, Manager et Collaborateur, MFA obligatoire et récupération de compte.
- Vérifier le chargement de `public/assets/css/app.css` (les anciennes feuilles `v013.css` et `v110.css` ne sont plus utilisées).

## Guides

- [Guide de synchronisation](SYNCHRONISATION.fr.md)
- [Sécurité et politiques](SECURITE.fr.md)
- [Plan de test](TESTS.fr.md)
- [Conditions de publication](RELEASE-GATES.fr.md)
- [Version anglaise](README.en.md)

**Aucune publication stable ni fusion dans `main` n'est autorisée à ce stade.**
