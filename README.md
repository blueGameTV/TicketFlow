<p align="center">
  <img src="docs/image/ticketflow-banner.svg" alt="Bannière TicketFlow" width="100%">
</p>

<p align="center">
  <strong>TicketFlow 1.4.1 — Infrastructure &amp; Compatibility Update (DEV8)</strong><br>
  La plateforme de gestion des demandes informatiques pour les équipes, les entreprises et les organisations.
</p>

<p align="center">
  <img alt="Version de recette 1.4.1-dev.8" src="https://img.shields.io/badge/version-1.4.1--dev.8-3156d9">
  <img alt="PHP 8.3 ou supérieur" src="https://img.shields.io/badge/PHP-8.3%2B-777BB4">
  <img alt="Apache2 ou Nginx" src="https://img.shields.io/badge/web-Apache2%20%7C%20Nginx-D22128">
  <img alt="MariaDB ou PostgreSQL" src="https://img.shields.io/badge/SQL-MariaDB%20%7C%20PostgreSQL-336791">
  <img alt="Debian 13, Ubuntu 24.04 et 26.04" src="https://img.shields.io/badge/Linux-Debian%20%7C%20Ubuntu-A81D33">
  <img alt="Docker facultatif" src="https://img.shields.io/badge/Docker-optionnel-2496ED">
  <img alt="Développement" src="https://img.shields.io/badge/status-development-orange">
</p>

# Découvrir TicketFlow

**TicketFlow** permet de centraliser les incidents, les demandes d'accès et les demandes de service dans un outil unique. Les collaborateurs peuvent signaler un problème, suivre son traitement et communiquer avec l'équipe informatique, sans perdre les échanges dans une boîte mail.

Exemples : un ordinateur en panne, un accès à créer, un logiciel à installer ou une demande devant être validée par un responsable.

## Pour qui ?

| Rôle | Ce qu'il peut faire |
| --- | --- |
| **Collaborateur** | Créer et suivre ses demandes, répondre au support et confirmer une résolution. |
| **Manager** | Créer des demandes et traiter les validations de son équipe. |
| **Support IT** | Prendre en charge les tickets autorisés, échanger avec les demandeurs et traiter les incidents. |
| **Administrateur** | Gérer les comptes et les groupes, configurer les paramètres, consulter les statistiques et superviser le service. |

Les droits sont contrôlés par le serveur. Les données visibles dépendent du rôle et des autorisations de l'utilisateur.

## Fonctionnalités

- Tickets avec statut, importance, attribution, échanges et pièces jointes.
- Liste des tickets pris en charge, notifications, suivi des délais et validations Manager.
- Tableau de bord avec indicateurs, listes et graphiques adaptés au rôle.
- Gestion des comptes et des groupes, ajout de plusieurs membres et imports/exports CSV ou Excel.
- Thèmes clair et sombre, interface française et anglaise (certaines traductions peuvent encore évoluer).
- Gestion des mots de passe, limitation des tentatives de connexion, MFA/TOTP et codes de récupération.
- Console d'administration locale **TFMC** et outils de diagnostic.

La **MFA** est une seconde vérification lors de la connexion : après le mot de passe, l'utilisateur saisit un code généré par une application d'authentification.

## Version 1.4.0 — nouveautés

**Security Update** améliore la sécurité et la facilité d'exploitation :

- Installation guidée et configuration automatique des dépendances sur un serveur compatible, sans cloner GitHub.
- Création sécurisée du premier compte Administrateur dans le terminal.
- Mots de passe de 12 caractères minimum et politiques configurables.
- MFA/TOTP obligatoire ou facultative selon les règles de l'organisation et les comptes.
- Gestion des sessions, console TFMC et sauvegardes avant les mises à jour.
- Dashboard modernisé, présence des personnes qui consultent un ticket et interface d'administration améliorée.

**Version précédente : 1.3.2.** Le détail des modifications figure dans [CHANGELOG.md](CHANGELOG.md).

# Installer TicketFlow / Install TicketFlow

**Branche de développement `v1.4.1` — DEV8** : recette uniquement. La version publiée reste sur [main](https://github.com/blueGameTV/TicketFlow/tree/main).

Deux méthodes indépendantes, sans imposer Docker ni modifier votre infrastructure existante :

| Installation | Serveur web | Base SQL | Guide FR / EN |
|---|---|---|---|
| Native Debian 13 / Ubuntu 24.04 ou 26.04 LTS | Apache2 ou Nginx | MariaDB ou PostgreSQL | [Installation native](docs/installation.md) |
| Docker Compose v2 | Apache2 ou Nginx/PHP-FPM | MariaDB ou PostgreSQL | [Installation Docker](docs/installation-docker.md) |

## Installation native

Sur une VM vierge, dans un terminal root :

```bash
apt update
apt install -y curl ca-certificates
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/install.sh -o install.sh
bash install.sh
```

L'assistant propose les deux choix indépendants, installe les dépendances et crée le premier administrateur. Lire le [guide natif](docs/installation.md) avant l'installation.

## Installation Docker (facultative)

Avec Docker Engine, Docker Compose v2, Git et OpenSSL déjà installés :

```bash
git clone --branch v1.4.1 --single-branch https://github.com/blueGameTV/TicketFlow.git
cd TicketFlow
bash deploy/docker/setup.sh
docker compose up -d --build --wait
docker compose exec -u 0:33 app php scripts/setup-admin.php
```

L'assistant Docker est indépendant de `install.sh`. Voir le [guide Docker](docs/installation-docker.md) pour les prérequis, le port, la sauvegarde et la restauration.

**English:** This development branch offers two independent installation methods. Use the [native guide](docs/installation.md#english) for Debian/Ubuntu and the [Docker Compose guide](docs/installation-docker.md#english) for container-based deployment. Both support independent Apache2/Nginx and MariaDB/PostgreSQL choices. Docker is optional. Do not expose HTTP to the Internet without TLS; do not reinstall over existing data.

# Mettre TicketFlow à jour

**Vous avez déjà TicketFlow ? Ne relancez pas l'installateur.** La mise à jour native et Docker vers v1.4.1 relève de DEV9. Conservez vos données, volumes, configuration et secrets ; n'utilisez pas la procédure stable pour mettre à jour une instance de recette. Pour les versions stables, consulter le [guide de mise à jour sur main](https://github.com/blueGameTV/TicketFlow/blob/main/docs/upgrade.md).

# Utiliser TicketFlow au quotidien

**Créer un ticket :** ouvrez « Mes tickets » ou « Nouveau ticket », décrivez votre besoin, ajoutez si nécessaire une pièce jointe et envoyez la demande. Le Support IT peut ensuite la prendre en charge et vous répondre. Vous recevez des notifications et pouvez confirmer la résolution.

**Mot de passe oublié :** utilisez le lien sur la page de connexion. Selon les méthodes activées, un lien e-mail ou une demande de code au support peut être proposé. Ne communiquez jamais vos codes de récupération.

**Gérer une équipe :** l'Administrateur peut créer des comptes, constituer des groupes, désigner un Manager, sélectionner plusieurs membres et consulter les informations autorisées.

# Aide, sécurité et participation

- [Installation native (FR/EN)](docs/installation.md) et [installation Docker (FR/EN)](docs/installation-docker.md).
- [Rôles et permissions](docs/roles-permissions.md), [workflow des tickets](docs/ticket-workflow.md) et [import des utilisateurs](docs/user-import.md).
- [CHANGELOG.md](CHANGELOG.md) : historique public des versions, dont 1.3.2 et 1.4.0.
- [SECURITY.md](SECURITY.md) : conseils de sécurité et signalement **privé** d'une vulnérabilité.
- [CONTRIBUTING.md](CONTRIBUTING.md) : comment signaler un bug, proposer une idée ou contribuer au code.

Un problème fonctionnel ou une idée d'amélioration peut être publié dans les [Issues GitHub](https://github.com/blueGameTV/TicketFlow/issues). **N'y publiez ni mots de passe, ni informations personnelles, ni détails permettant d'exploiter une faille.**

---

<p align="center"><strong>TicketFlow</strong> — Simplifier les demandes informatiques sans sacrifier la sécurité ni la traçabilité.</p>
