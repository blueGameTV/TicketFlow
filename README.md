<p align="center">
  <img src="docs/image/ticketflow-banner.svg" alt="TicketFlow v1.4.0" width="100%">
</p>

<p align="center">
  <strong>TicketFlow v1.4.0 — Security Update</strong><br>
  Une plateforme simple pour créer, suivre et gérer les demandes informatiques d'une entreprise.
</p>

<p align="center">
  <img alt="Version" src="https://img.shields.io/badge/version-1.4.0-3156d9">
  <img alt="PHP" src="https://img.shields.io/badge/PHP-8.4%2B-777BB4">
  <img alt="Apache" src="https://img.shields.io/badge/Apache-2.4%2B-D22128">
  <img alt="MariaDB" src="https://img.shields.io/badge/MariaDB-compatible-003545">
  <img alt="Status" src="https://img.shields.io/badge/status-v1.4.0%20branch-2563eb">
</p>

---

# TicketFlow, c'est quoi ?

TicketFlow est un outil de **support informatique interne**.

Un salarié peut créer une demande lorsqu'il rencontre un problème ou a besoin d'un accès. L'équipe informatique peut ensuite prendre en charge la demande, discuter avec l'utilisateur, demander une validation à un Manager si nécessaire, puis proposer une résolution.

Exemples de demandes :

- « Je n'arrive plus à me connecter au VPN »
- « J'ai besoin d'un accès à une application »
- « Outlook ne fonctionne plus »
- « Je dois faire installer un logiciel »
- « Je souhaite signaler un incident informatique »

TicketFlow permet donc de remplacer les demandes dispersées par e-mail, téléphone ou messagerie par un suivi centralisé.

## Les 4 rôles

| Rôle | À quoi sert-il ? |
| --- | --- |
| **Administrateur** | Configure TicketFlow, gère les comptes, les groupes, les statistiques, les imports, les exports, les maintenances et les alertes |
| **Support IT** | Prend en charge les tickets, échange avec les utilisateurs et propose les solutions |
| **Manager** | Peut créer ses propres tickets et valider certaines demandes |
| **Collaborateur** | Crée ses tickets, suit leur avancement et confirme la résolution |

> Dans le code, le rôle **Support IT** conserve la valeur technique historique `IT`. C'est normal et cela permet de rester compatible avec les anciennes versions.

# Ce que TicketFlow sait faire

TicketFlow permet notamment de :

- créer et suivre des tickets ;
- classer une demande comme incident, requête ou changement ;
- affecter un ticket à un membre du Support IT ;
- discuter directement dans le ticket ;
- ajouter des pièces jointes ;
- envoyer des notifications ;
- suivre des délais SLA ;
- demander une validation Manager ;
- utiliser une validation Manager à deux niveaux ;
- importer plusieurs utilisateurs depuis CSV ou Excel ;
- exporter des données au format Excel ;
- consulter des statistiques ;
- gérer des alertes de service ;
- programmer une maintenance ;
- utiliser un thème clair, sombre ou automatique ;
- utiliser TicketFlow en Français ou en English (Beta).

## Nouveautés de la version v1.4.0 — Security Update

La V1.4.0 renforce l'authentification, les politiques d'entreprise et les outils d'exploitation, tout en modernisant les interfaces.

- **MFA/TOTP** : configuration par QR code, codes de récupération et vérification supplémentaire à la connexion.
- **Services** : paramètres de durée d'inactivité, obligations MFA par rôle, renouvellement et complexité des mots de passe.
- **Mots de passe** : minimum 12 caractères, complexité activée par défaut, prévention des tentatives de connexion excessives.
- **Installation simplifiée** : assistant de terminal, dépendances automatisées, création du premier Administrateur par CLI sans lien `setup.php?token`.
- **TFMC** : console de gestion locale pour les opérations d'administration et de diagnostic.
- **Présence sur les tickets** en temps réel, audit amélioré avec filtres, pagination et export CSV.
- **Interfaces révisées** : connexion, MFA, assistance aux accès, sidebar, menus et pages d'administration.
- **MFA par e-mail reportée** : le sous-système e-mail reste BETA.

Voir le [CHANGELOG](CHANGELOG.md) et les [documents V1.4.0](docs/v1.4.0/README.fr.md).

## Historique : nouveautés v1.3.2

**Bug Fixes & UI Update** améliore l'interface et sa compatibilité avec les différentes tailles d'écran.

- Corrections du positionnement de la sidebar et du contenu du dashboard.
- Ajustements responsive pour les écrans 1920 × 1080 et 2560 × 1290.
- Ajustements des interfaces de connexion (`login.php`) et d'installation (`setup.php`).
- Suppression du fond indésirable de `tf-recovery-layout`.
- Amélioration de l'espacement des messages d'erreur dans `forgot-password.php`.

Consultez le [journal des modifications](CHANGELOG.md) pour plus d'informations.

## Nouveautés de la version stable v1.3.0

**Experience Update** apporte notamment :

- **Nouvelle page de connexion** et finitions visuelles pour les thèmes clair et sombre ;
- **Récupération de mot de passe par e-mail** ou par **code temporaire à six chiffres** après validation d'une demande par l'Administrateur ou le Support IT (pour les Collaborateurs et Managers) ;
- **Nouvelle interface de suivi des demandes de récupération**, avec contrôles d'autorisation et traçabilité ;
- **Catalogue de codes d'erreur techniques** consultable par l'Administrateur et le Support IT ;
- **Interface de maintenance améliorée**, avec meilleure présentation et gestion des interventions actives ;
- **Harmonisation du design** des menus, formulaires, tickets et pages d'administration, notamment sur les écrans étroits ;
- **Améliorations des traductions** françaises et anglaises (anglais toujours en bêta).

Consultez les [notes de version v1.3.0](docs/release-notes-v130.md) pour davantage de détails.

# Installation rapide

## 1. Préparer une machine Debian / Ubuntu

L'installateur V1.4.0 détecte les prérequis, installe automatiquement les composants manquants via `apt`, configure Apache, MariaDB et PHP 8.4+ et affiche un assistant lisible. Il ne remplace jamais une instance TicketFlow existante.

## 2. Installer TicketFlow

```bash
git clone --branch v1.4.0 --single-branch https://github.com/blueGameTV/TicketFlow.git /root/ticketflow-installer
cd /root/ticketflow-installer
sudo bash install.sh
```

L'installation configure la base de données, l'application, les permissions, les migrations de sécurité, le serveur web et les tâches automatiques. Les informations techniques détaillées sont conservées dans `/var/log/ticketflow/`.

À la fin, l'assistant demande directement le prénom, le nom, l'identifiant, l'e-mail et le mot de passe du **premier Administrateur**, avec une saisie masquée. Aucune page `setup.php?token` n'est nécessaire.

Si la création du compte est interrompue, reprenez-la localement :

```bash
sudo php /var/www/ticketflow/scripts/setup-admin.php
```

Guide complet : [Installation](docs/installation.md).

# Mettre TicketFlow à jour

**Ne relancez pas l'installation complète sur une instance existante.** Sauvegardez les données et testez la migration sur un serveur de recette.

```bash
cd /var/www/ticketflow
sudo TICKETFLOW_BRANCH=v1.4.0 bash update.sh
```

Le script de mise à jour réalise une sauvegarde de la configuration, des données et de MariaDB, synchronise le code et lance les migrations prévues. Les sauvegardes sont stockées dans `/var/backups/ticketflow/`.

Attention : le code sur une branche ne vaut pas validation d'une release. Effectuez une installation vierge, une migration depuis V1.3.2 et une restauration sur machine de recette avant tout déploiement.

Guide complet : [Mise à jour](docs/upgrade.md).

# Comment fonctionne un ticket ?

Exemple simple :

```text
Collaborateur
    │
    ▼
Crée un ticket
    │
    ▼
Support IT
    │
    ├── échange avec l'utilisateur
    ├── peut demander une validation Manager
    └── travaille sur la demande
    │
    ▼
Proposition de résolution
    │
    ▼
L'utilisateur confirme
    │
    ▼
Ticket résolu / archivé
```

# Validation Manager à deux niveaux

Certaines demandes peuvent nécessiter deux validations.

```text
Support IT
    │
    ├── choisit le Manager final
    │
    ▼
Manager N+1 du demandeur
    │
    ├── refuse → la validation s'arrête
    │
    └── accepte
          │
          ▼
Manager sélectionné
    │
    ├── accepte
    └── refuse
```

Le second Manager n'est contacté qu'après l'accord du Manager N+1.

# Importer plusieurs utilisateurs

Un Administrateur peut importer des utilisateurs depuis :

- un fichier CSV ;
- un fichier Excel `.xlsx`.

TicketFlow fournit des modèles prêts à remplir.

Avant de créer les comptes, TicketFlow vérifie les données et affiche les erreurs éventuelles.

Guide complet : [Import utilisateurs CSV / Excel](docs/user-import.md).

# Alertes et maintenance

TicketFlow peut afficher une alerte à tous les utilisateurs lorsqu'un service rencontre un problème.

Exemple :

> Microsoft 365 est actuellement perturbé. L'équipe Support IT analyse l'incident.

L'Administrateur peut également activer ou programmer une maintenance TicketFlow.

Guide : [Alertes de service et maintenance](docs/service-alerts-maintenance.md).

# Thème et langue

Chaque utilisateur peut choisir :

- **Clair**
- **Sombre**
- **Système** : TicketFlow suit automatiquement le thème de l'appareil

Langues disponibles :

- **Français**
- **English**

Ces préférences sont enregistrées dans le compte utilisateur.

# Se connecter

Après installation :

```text
http://IP_DU_SERVEUR/login.php
```

Utilisez l'identifiant ou l'adresse e-mail de votre compte TicketFlow.

# Vérifier que TicketFlow fonctionne correctement

Pour un Administrateur système :

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/security_audit.php
php scripts/route_check.php
php scripts/release_check.php
```

Si vous n'êtes pas informaticien, vous n'avez normalement pas besoin d'utiliser ces commandes.

# Sécurité

Quelques règles importantes :

- ne partagez jamais votre mot de passe TicketFlow ;
- n'envoyez jamais le fichier `config/config.php` publiquement ;
- ne publiez pas les sauvegardes de TicketFlow ;
- utilisez HTTPS pour un serveur accessible en production ;
- maintenez Debian/Ubuntu, Apache, PHP et MariaDB à jour ;
- effectuez régulièrement des sauvegardes.

Pour les détails : [SECURITY.md](SECURITY.md).

# Documentation

La documentation complète est disponible ici :

[Documentation TicketFlow](docs/README.md)

Guides principaux :

- [Installation](docs/installation.md)
- [Mise à jour](docs/upgrade.md)
- [Rôles et permissions](docs/roles-permissions.md)
- [Workflow des tickets](docs/ticket-workflow.md)
- [Import CSV / Excel](docs/user-import.md)
- [Alertes et maintenance](docs/service-alerts-maintenance.md)
- [Notes de version v1.3.0](docs/release-notes-v130.md)
- [Récupération de mot de passe](docs/password-recovery.md)
- [Notes de version v1.2.0](docs/release-notes-v120.md)

# Contribuer

Vous souhaitez corriger un bug, améliorer la documentation ou proposer une fonctionnalité ?

Consultez [CONTRIBUTING.md](CONTRIBUTING.md).

# Version actuelle

**TicketFlow v1.4.0 — Security Update** est la version du code dans la branche `v1.4.0`. La branche `main` conserve V1.3.2 jusqu'à la fusion et la publication officielle de la V1.4.0.

Avant un déploiement en production, une vérification d'installation et de migration reste indispensable.

---

<p align="center">
  <strong>TicketFlow</strong><br>
  Centraliser les demandes IT, suivre leur traitement et simplifier les échanges entre utilisateurs, Managers et Support IT.
</p>
