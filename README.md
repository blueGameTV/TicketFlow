<p align="center">
  <img src="docs/image/ticketflow-banner.svg" alt="Bannière TicketFlow" width="100%">
</p>

<p align="center">
  <strong>TicketFlow 1.4.0 — Security Update</strong><br>
  La plateforme de gestion des demandes informatiques pour les équipes, les entreprises et les organisations.
</p>

<p align="center">
  <img alt="Version TicketFlow" src="https://img.shields.io/badge/version-1.4.0-3156d9">
  <img alt="PHP 8.4 ou supérieur" src="https://img.shields.io/badge/PHP-8.4%2B-777BB4">
  <img alt="Apache 2.4 ou supérieur" src="https://img.shields.io/badge/Apache-2.4%2B-D22128">
  <img alt="MariaDB compatible" src="https://img.shields.io/badge/MariaDB-compatible-003545">
  <img alt="Debian 13" src="https://img.shields.io/badge/Debian-13%20Trixie-A81D33">
  <img alt="Statut prévu après publication sur main : stable" src="https://img.shields.io/badge/status-stable-16a34a">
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

# Installer TicketFlow

> **Branche de développement v1.4.1 — DEV7 :** Docker Compose est désormais proposé en complément de l'installation native. Choisissez indépendamment Apache2/Nginx et MariaDB/PostgreSQL. Voir la [recette DEV7 Docker Compose](docs/v1.4.1/INSTALLATION-DEV7.md). Les instructions stables 1.4.0 ci-dessous restent inchangées.

## Pour commencer : ce qu'il vous faut

**Vous n'avez pas besoin de connaître Git, PHP ou MariaDB pour suivre l'assistant.** Prévoyez :

1. Une machine ou une machine virtuelle **Debian 13 (Trixie)**, recommandée pour TicketFlow 1.4.0.
2. Un accès Internet, le programme `curl` et un compte autorisé à administrer le serveur.
3. Une machine dédiée à TicketFlow : l'assistant évite de remplacer une installation ou un autre site existant.

> **Avant de copier les commandes :** ouvrez un terminal **Administrateur / root** sur le serveur Debian. Si vous utilisez un compte standard et connaissez le mot de passe root, tapez `su -` et saisissez le mot de passe demandé. Le mot de passe ne s'affiche pas : c'est normal. Sans accès administrateur, demandez à la personne responsable du serveur. L'installation de logiciels système nécessite ces droits, même si les commandes ci-dessous ne contiennent pas `sudo`.

## 1. Installer les paquets nécessaires avec APT

Sur **Debian 13**, copiez-collez ces commandes dans le terminal administrateur. Elles installent les logiciels nécessaires au fonctionnement de TicketFlow :

```bash
apt update
apt install -y apache2 mariadb-server mariadb-client curl tar openssl ca-certificates php php-cli libapache2-mod-php php-mysql php-mbstring php-xml php-zip php-curl
```

- **Apache** : affiche l'application dans votre navigateur.
- **MariaDB** : conserve les comptes, les groupes et les tickets.
- **PHP et ses extensions** : exécutent TicketFlow.
- **curl, tar, OpenSSL et les certificats** : téléchargent et préparent l'application.

Le script d'installation vérifie également ces composants et peut installer ceux qui manquent. **Git n'est pas nécessaire.** Sur Debian 13, vérifiez que PHP **8.4 ou supérieur** est disponible.

## 2. Installer TicketFlow

Toujours dans le même terminal, copiez-collez :

```bash
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/main/install.sh | bash
```

L'assistant vérifie ensuite la machine, installe les dépendances, télécharge TicketFlow depuis une archive officielle, configure le serveur web et la base de données, applique les migrations et demande les informations du **premier Administrateur**. Il ouvre ensuite la console TFMC.

**Aucune commande Git n'est nécessaire.** La préparation APT ci-dessus est proposée pour que chacun sache exactement quels logiciels sont installés ; l'assistant vérifie également les dépendances. Pour une utilisation en entreprise, examinez le [script d'installation](install.sh) avant de l'exécuter : cette commande télécharge et exécute du code distant.

> **Publication :** cette commande est celle de la branche stable `main`. Elle installera **1.4.0 uniquement lorsque cette version aura été fusionnée et publiée sur `main`**. Avant la publication, la branche `main` reste sur la version stable antérieure. Ne confondez pas la préparation de la documentation et la publication du logiciel.

### Après l'installation

L'assistant fournit une adresse comme :

```text
http://ADRESSE_IP_DU_SERVEUR/login.php
```

Connectez-vous avec le compte créé pendant l'installation. **Configurez HTTPS avant de donner accès à TicketFlow par Internet.** Une installation terminée n'implique pas que le serveur soit prêt à être exposé publiquement.

Guide pas à pas : [Installer TicketFlow](docs/installation.md).

## Pour comprendre les composants installés

L'assistant utilise **APT**, le gestionnaire de paquets de Debian, pour préparer le serveur :

| Catégorie | Paquets principaux |
| --- | --- |
| Serveur web | `apache2` |
| Base de données | `mariadb-server`, `mariadb-client` |
| PHP | `php`, `php-cli`, `libapache2-mod-php` |
| Extensions PHP | `php-mysql`, `php-mbstring`, `php-xml`, `php-zip`, `php-curl` |
| Utilitaires | `curl`, `tar`, `openssl`, `ca-certificates` |

**PHP 8.4 ou plus récent** et les extensions indispensables (notamment PDO MySQL, mbstring et Sodium) doivent être disponibles. Sur un système incompatible, l'installation doit s'arrêter plutôt que forcer un remplacement de PHP.

Le fonctionnement repose sur Apache, PHP et MariaDB. Les fichiers de l'application sont installés dans `/var/www/ticketflow` par défaut, et les informations sensibles restent dans les fichiers de configuration et de stockage protégés. Les journaux techniques d'installation sont placés sous `/var/log/ticketflow/`.

# Mettre TicketFlow à jour

**Vous avez déjà TicketFlow ? Ne relancez pas l'installateur.** La mise à jour conserve les données et crée une sauvegarde avant les opérations.

Depuis une **session administrateur du serveur**, lancez :

```bash
bash /var/www/ticketflow/update.sh
```

Les sauvegardes se trouvent normalement dans `/var/backups/ticketflow/`. Pour une machine en production, sauvegardez-la aussi au niveau de la VM, testez la restauration et vérifiez les migrations avant la mise à jour.

L'outil gère les installations réalisées par archive et certaines installations historiques utilisant Git. Voir le [guide de mise à jour](docs/upgrade.md).

# Utiliser TicketFlow au quotidien

**Créer un ticket :** ouvrez « Mes tickets » ou « Nouveau ticket », décrivez votre besoin, ajoutez si nécessaire une pièce jointe et envoyez la demande. Le Support IT peut ensuite la prendre en charge et vous répondre. Vous recevez des notifications et pouvez confirmer la résolution.

**Mot de passe oublié :** utilisez le lien sur la page de connexion. Selon les méthodes activées, un lien e-mail ou une demande de code au support peut être proposé. Ne communiquez jamais vos codes de récupération.

**Gérer une équipe :** l'Administrateur peut créer des comptes, constituer des groupes, désigner un Manager, sélectionner plusieurs membres et consulter les informations autorisées.

# Aide, sécurité et participation

- [Installation détaillée](docs/installation.md) et [mise à jour](docs/upgrade.md).
- [Rôles et permissions](docs/roles-permissions.md), [workflow des tickets](docs/ticket-workflow.md) et [import des utilisateurs](docs/user-import.md).
- [CHANGELOG.md](CHANGELOG.md) : historique public des versions, dont 1.3.2 et 1.4.0.
- [SECURITY.md](SECURITY.md) : conseils de sécurité et signalement **privé** d'une vulnérabilité.
- [CONTRIBUTING.md](CONTRIBUTING.md) : comment signaler un bug, proposer une idée ou contribuer au code.

Un problème fonctionnel ou une idée d'amélioration peut être publié dans les [Issues GitHub](https://github.com/blueGameTV/TicketFlow/issues). **N'y publiez ni mots de passe, ni informations personnelles, ni détails permettant d'exploiter une faille.**

---

<p align="center"><strong>TicketFlow</strong> — Simplifier les demandes informatiques sans sacrifier la sécurité ni la traçabilité.</p>
