<p align="center"><img src="docs/image/ticketflow-banner.svg" alt="TicketFlow v1.4.0" width="100%"></p>

<p align="center"><strong>TicketFlow v1.4.0 — Security Update</strong><br>Une plateforme de gestion des demandes et incidents informatiques pour les entreprises.</p>

<p align="center">
<img alt="Version" src="https://img.shields.io/badge/version-1.4.0-3156d9">
<img alt="PHP" src="https://img.shields.io/badge/PHP-8.4%2B-777BB4">
<img alt="Apache" src="https://img.shields.io/badge/Apache-2.4%2B-D22128">
<img alt="MariaDB" src="https://img.shields.io/badge/MariaDB-compatible-003545">
</p>

---

# Présentation

TicketFlow centralise les demandes informatiques de votre organisation, de leur création à leur validation et résolution.

| Rôle | Fonctions |
| --- | --- |
| **Administrateur** | Configuration, sécurité, comptes, groupes, Services, statistiques et maintenance |
| **Support IT** | Gestion, affectation, suivi, conversations et résolution des tickets |
| **Manager** | Création de tickets et validation de demandes |
| **Collaborateur** | Création et suivi de ses demandes et confirmation des résolutions |

Le rôle technique `IT` désigne le Support IT dans le code.

# Fonctionnalités

- Tickets, catégories, priorités, statuts, pièces jointes et conversations.
- Affectation au Support IT, workflow de validation Manager et notifications en direct.
- Présence en temps réel sur les tickets, tableaux de bord et statistiques.
- SLA, exports Excel, alertes globales et maintenances.
- Rôles, groupes, comptes, journal d'audit enrichi, filtres, export CSV et pagination.
- Thèmes clair/sombre et prise en charge du français et de l'anglais.

## V1.4.0 — Security Update

- **MFA/TOTP** avec configuration par QR code, codes de récupération et vérification supplémentaire à la connexion.
- **Services** : politiques d'entreprise pour la MFA globale/par rôle, les sessions et les mots de passe.
- Politique des mots de passe : **12 caractères minimum**, complexité activée par défaut, durée d'inactivité administrable et protections contre les tentatives répétées.
- **Installation CLI sécurisée** : premier Administrateur créé en ligne de commande, sans `setup.php?token`.
- **TFMC** : console locale d'administration système et outils de diagnostic.
- Contrôles de sauvegarde et mise à jour, fonctionnalités de présence des tickets.
- Refonte des pages connexion, MFA, assistance aux accès et de l'interface responsive.

La **MFA par e-mail** n'est pas comprise dans la V1.4.0 (le système e-mail reste BETA). Consultez le [CHANGELOG complet](CHANGELOG.md).

# Installation

## Prérequis

Serveur Debian/Ubuntu, Apache 2.4+, MariaDB/MySQL, Git, OpenSSL, PHP **8.4+**, extensions `pdo_mysql`, `mbstring`, `sodium`, `xml`, `zip` et `curl`. L'assistant `install.sh` installe automatiquement les composants système manquants via `apt` sur Debian/Ubuntu et configure Apache, MariaDB et PHP 8.4+. Il conserve un journal technique dans `/var/log/ticketflow/`.

```bash
sudo apt update
sudo apt install apache2 mariadb-server git openssl php php-mysql php-mbstring php-xml php-zip php-curl
sudo systemctl enable --now apache2 mariadb
```

Selon la distribution, Sodium est fourni directement par PHP. Vérifiez avec `php -m`.

## Nouvelle installation

```bash
git clone --branch v1.4.0 --single-branch https://github.com/blueGameTV/TicketFlow.git /root/ticketflow-installer
cd /root/ticketflow-installer
sudo bash install.sh
```

L'assistant d'installation présente dix étapes simples, masque les sorties techniques des commandes et prépare automatiquement les dépendances, la base, la configuration, les migrations et Apache. Il refuse de remplacer une installation existante ou un autre site Apache. Après les vérifications, il lance directement la création du premier Administrateur sur le terminal.

### Premier Administrateur

L'assistant vous demande automatiquement les informations du premier Administrateur (prénom, nom, identifiant, e-mail et mot de passe masqué). Aucune commande supplémentaire n'est nécessaire lorsque l'installation est lancée depuis un terminal interactif.

En cas d'interruption ou d'installation non interactive, vous pouvez terminer cette étape localement :

```bash
sudo php /var/www/ticketflow/scripts/setup-admin.php
```

Connectez-vous ensuite via `http://IP_DU_SERVEUR/login.php`, ou via votre URL HTTPS après configuration du certificat. L'ancien lien `setup.php?token` n'est plus utilisé.

[Guide complet d'installation](docs/installation.md)

# Mettre TicketFlow à jour

**Ne relancez pas l'installateur** sur une instance déjà utilisée. Effectuez une sauvegarde et testez d'abord la migration sur une machine de recette.

```bash
cd /var/www/ticketflow
sudo TICKETFLOW_BRANCH=v1.4.0 bash update.sh
```

L'outil crée des sauvegardes des données et de la configuration avant de mettre à jour le code et d'appliquer les migrations. Il refuse les modifications Git suivies qui risqueraient d'être écrasées.

[Guide de mise à jour](docs/upgrade.md)

# Sécurité

- Ne publiez pas `config/config.php`, `config/mfa.key`, les sauvegardes, dumps SQL, journaux ou fichiers clients.
- Servez **uniquement** le répertoire `public/` avec Apache.
- Configurez HTTPS, appliquez les mises à jour de sécurité et testez une restauration.
- Vérifiez les règles MFA, les permissions et les politiques de mot de passe avant tout déploiement.

[Politique de sécurité](SECURITY.md)

# Vérifier l'installation

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/route_check.php
php scripts/security_audit.php
php scripts/release_check.php
```

Ces contrôles ne remplacent pas les tests fonctionnels d'installation, de migration et de restauration.

# Documentation et contribution

[Documentation](docs/README.md) · [Installation](docs/installation.md) · [Mise à jour](docs/upgrade.md) · [Guide V1.4.0 FR](docs/v1.4.0/README.fr.md) · [English](docs/v1.4.0/README.en.md) · [Contribuer](CONTRIBUTING.md)

# Branches et publication

La branche [`v1.4.0`](https://github.com/blueGameTV/TicketFlow/tree/v1.4.0) contient le développement de la **Security Update**. La branche `main` reste la référence stable précédente jusqu'à la validation et la publication officielle de cette version.

---

<p align="center"><strong>TicketFlow v1.4.0 — Security Update</strong><br>Centraliser les demandes IT et simplifier la collaboration.</p>
