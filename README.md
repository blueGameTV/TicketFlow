<p align="center"><img src="docs/image/ticketflow-banner.svg" alt="TicketFlow" width="100%"></p>

# TicketFlow V1.4.0 — Security Update (développement)

> **Version de développement / non destinée à la production.** La dernière version stable publiée reste **V1.3.2** sur [`main`](https://github.com/blueGameTV/TicketFlow/tree/main). Les tests d'installation, de migration, de restauration et de sécurité de V1.4.0 ne sont pas encore tous validés.

TicketFlow est une application web de gestion des demandes et incidents informatiques pour les entreprises : collaborateurs, Support IT, Manageurs et Administrateurs.

**Langues :** [Français](docs/v1.4.0/README.fr.md) · [English](docs/v1.4.0/README.en.md)

## Fonctionnalités

- Tickets, pièces jointes, conversations, notifications, workflow et validation Manager à deux niveaux.
- Tableaux de bord, statistiques, exports Excel, SLA, alertes et maintenance.
- Droits par rôle, paramètres utilisateur, interface adaptative en français et anglais.
- **V1.4.0 en développement :** politique des mots de passe et sessions configurables, prévention des tentatives abusives, MFA/TOTP et codes de récupération, page d'administration **Services**, présence sur les tickets, journal d'audit enrichi, et console locale **TFMC**.
- Refonte des écrans de connexion/MFA, de la sidebar et des menus déroulants.

## Nouveautés V1.4.0

| Phase | Évolution | État |
| --- | --- | --- |
| DEV1–DEV3 | Durcissement serveur, préparation, configuration et premier Administrateur par CLI | En recette |
| DEV4–DEV6 | Mots de passe, limitation des connexions, durée de session | En recette |
| DEV7 | MFA/TOTP et codes de récupération | En recette |
| DEV8 | MFA par e-mail | **Reportée** (e-mail BETA) |
| DEV9–DEV9.4 | TicketFlow Management Console (TFMC) | En recette |
| DEV10 | Update Manager, sauvegardes, gestion d'archives | **Migrations et restauration à valider** |
| DEV11 | Présence temporaire sur les tickets | En recette |
| DEV12 + FIX1–FIX8 | Prévalidation, corrections UI, Services, audit et sécurité | En cours |

Pour le détail, consulter [CHANGELOG.md](CHANGELOG.md) et [l'inventaire DEV/FIX](docs/v1.4.0/INVENTAIRE.md).

## Installation et mise à jour

**Ne lancez pas la branche V1.4.0 sur un serveur de production.** Elle est destinée à une machine Debian/Ubuntu de recette isolée. Les scripts de cette branche nécessitent une autorisation explicite de développement et refusent de remplacer une instance existante sans sauvegarde et contrôles.

- [Installation V1.4.0 en environnement de test](docs/installation.md)
- [Migration V1.3.2 → V1.4.0 et sauvegardes](docs/upgrade.md)
- [Guide de validation de la release](docs/v1.4.0/RELEASE-GATES.fr.md)

Pour une **installation stable V1.3.2**, consultez [la branche main](https://github.com/blueGameTV/TicketFlow/tree/main).

## Premier Administrateur

La création du premier Administrateur de V1.4.0 doit se faire **localement en CLI** :

```bash
cd /var/www/ticketflow
sudo php scripts/setup-status.php
sudo php scripts/setup-admin.php
```

**L'ancien `setup.php?token` n'est plus disponible.** Ne partagez jamais les secrets locaux.

## Sécurité

- Déployer sous HTTPS pour les tests réseau et la production future.
- Protéger `config/config.php`, `config/mfa.key` et les sauvegardes.
- Vérifier les politiques MFA/mots de passe côté serveur, les contrôles d'accès, les migrations et le rollback.
- Ne pas considérer le succès de `php -l` comme une validation de sécurité.

Voir [SECURITY.md](SECURITY.md).

## Documentation

[Documentation générale](docs/README.md) · [Guide V1.4 FR](docs/v1.4.0/README.fr.md) · [Guide V1.4 EN](docs/v1.4.0/README.en.md) · [Contribuer](CONTRIBUTING.md)

## Statut de publication

`v1.4.0` est une branche de développement. **Aucune fusion vers `main` ni release stable n'est annoncée.** Des tests sur installation vierge, montée de version, intégrité des sauvegardes et récupération sont encore nécessaires.
