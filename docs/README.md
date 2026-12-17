> **⚠️ BRANCHE DE DÉVELOPPEMENT — TicketFlow V1.4.0 (Security Update)**
> Cette branche n'est **pas une version stable**. Les modifications DEV1–DEV12 et FIX1–FIX8 ont été testées sur une machine Debian de développement ; le code final de cette machine doit être synchronisé et validé avant toute installation depuis GitHub. **Ne pas utiliser cette branche en production.** La branche `main` reste la référence stable V1.3.2.
>
> Documentation : [Guide V1.4.0 (FR)](docs/v1.4.0/README.fr.md) · [V1.4.0 Guide (EN)](docs/v1.4.0/README.en.md) · [Checklist](docs/v1.4.0/RELEASE-GATES.fr.md)

# Documentation TicketFlow

Cette documentation couvre les fonctionnalités présentes dans la branche **TicketFlow v1.3.0**. La publication stable reste soumise aux vérifications indiquées dans les notes de version.

## Installation et exploitation

- [Installation](installation.md) — nouvelle installation Debian / Ubuntu.
- [Mise à jour](upgrade.md) — mise à jour depuis v1.0.0, v1.1.0 ou une préversion v1.2.
- [Déploiement Apache](deployment-apache.md) — VirtualHost, modules et journaux.
- [Architecture](architecture.md) — organisation du projet et fonctionnement général.

## Utilisateurs, sécurité et workflow

- [Authentification](authentication.md) — connexion, sessions, mots de passe et premier Administrateur.
- [Récupération de mot de passe v1.3.0](password-recovery.md) — e-mail et récupération assistée par Support IT.
- [Rôles et permissions](roles-permissions.md) — Administrateur, Support IT, Manager et Collaborateur.
- [Workflow des tickets](ticket-workflow.md) — statuts, résolution et validation Manager à deux niveaux.
- [Notifications](notifications.md) — centre de notifications et événements couverts.
- [SLA](sla.md) — objectifs de prise en charge et de résolution.

## Administration

- [Import utilisateurs CSV / Excel](user-import.md)
- [Extractions Excel](exports.md)
- [Statistiques](statistics.md)
- [Alertes de service et maintenance](service-alerts-maintenance.md)

## Maintenance du projet

- [Préparer une release GitHub](github-release.md)

## Notes de version

- [v1.3.0 — évolutions et vérifications avant publication](release-notes-v130.md)

- [v1.2.0 Stable](release-notes-v120.md)
- [v1.1.0 Stable](release-notes-v110.md)

Les anciennes notes de développement pré-v1.0 et les documents de migration intermédiaires ont été retirés de la documentation principale afin d'éviter de mélanger les procédures historiques avec les procédures actuellement supportées.
