# TicketFlow V1.4.0 — Security Update (notes de développement)

> **Préversion : non publiée, non destinée à la production.** La release stable reste V1.3.2 sur `main`.

## Fonctionnalités du cycle

- **Sécurité** : premiers comptes créés en CLI, limites des tentatives de connexion, mots de passe configurables (12 caractères minimum, règles complexes par défaut), inactivité de session, MFA/TOTP et codes de récupération.
- **Administration** : page Services regroupant les politiques de sécurité et les paramètres entreprise.
- **Console** : TFMC, état serveur (mémoire, disque, IP), menus administrateur et préparation du gestionnaire de mises à jour.
- **Tickets** : présence des intervenants sur les tickets, prise en compte des rôles et des autorisations.
- **Audit** : recherche par période, pagination, export CSV et améliorations de l'interface.
- **Interface** : login et écran MFA sur deux panneaux, vague et responsive, corrections des menus Statut/Importance, sidebar, dashboard, paramètres, page À propos.
- **Installation** : préparation de l'installation Debian et de la migration, nouvelle migration de présence, chiffrement local MFA.

## Changements planifiés et reportés

- MFA par e-mail (DEV8) : reportée car le système e-mail reste BETA.
- Update Manager (DEV10) : vérifier migrations, signature des archives et restauration complète avant production.
- Déploiement d'une V1.4.0 stable : **pas encore autorisé**.

## Tests attendus

- Installation Debian vierge, création Administrateur CLI.
- Migration depuis V1.3.2 avec sauvegarde/restauration vérifiée.
- Tests MFA, politiques Services, sessions, TFMC, audit et présence des tickets.
- Revue responsive 1920×1080, 2560×1290 et mobile.
- Absence de secrets dans le dépôt et audit final sans FAIL.

Le fichier `VERSION` porte `1.4.0-dev` jusqu'à publication. Lire [la checklist](RELEASE-GATES.fr.md).
