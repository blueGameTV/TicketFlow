# Installer TicketFlow V1.4.0

Ce guide présente la nouvelle installation de TicketFlow sur un serveur Debian ou Ubuntu. Pour une instance existante, consultez le [guide de mise à jour](upgrade.md).

## Préparation

Utilisez un serveur ou une VM dédié(e) avec accès root, Apache 2.4+, MariaDB/MySQL, Git, OpenSSL, PHP **8.4+** et les extensions `pdo_mysql`, `mbstring`, `sodium`, `xml`, `zip` et `curl`.

```bash
sudo apt update
sudo apt install apache2 mariadb-server git openssl php php-mysql php-mbstring php-xml php-zip php-curl
sudo systemctl enable --now apache2 mariadb
php -v
php -m
```

Selon la distribution, Sodium est fourni directement par PHP. L'assistant V1.4.0 peut installer automatiquement les paquets système requis avec `apt`. Les commandes de préparation ci-dessus sont facultatives sur une machine Debian/Ubuntu compatible. Les détails d'installation sont enregistrés dans `/var/log/ticketflow/` (accès root).

## Installation

```bash
git clone --branch v1.4.0 --single-branch https://github.com/blueGameTV/TicketFlow.git /root/ticketflow-installer
cd /root/ticketflow-installer
sudo bash install.sh
```

Le script affiche un assistant de **dix étapes** (vérification, dépendances, récupération des fichiers, base de données, sécurité, serveur web, tâches automatiques, vérifications et création du compte). Les sorties techniques sont enregistrées dans un journal réservé à root. Le script configure TicketFlow dans `/var/www/ticketflow`, prépare MariaDB et le VirtualHost Apache, initialise les tables et les migrations, et protège les secrets locaux.

**Attention :** il refuse d'écraser une base TicketFlow existante, un répertoire non vide ou un serveur Apache accueillant d'autres sites actifs.

## Premier Administrateur

Le formulaire de création du premier Administrateur se lance **automatiquement à la fin de `install.sh`** lorsque le terminal est interactif. Les champs demandés sont le prénom, le nom, l'identifiant, l'adresse e-mail et le mot de passe (masqué). Si cette étape a été interrompue, reprenez-la avec :

```bash
sudo php /var/www/ticketflow/scripts/setup-admin.php
```

Le compte est créé **localement en CLI** : aucun `setup.php?token` n'est nécessaire. Une fois le compte créé, configurez l'accès HTTPS, puis ouvrez `login.php`.

## Contrôles

```bash
cd /var/www/ticketflow
php scripts/healthcheck.php
php scripts/route_check.php
php scripts/security_audit.php
php scripts/release_check.php
```

Testez également les rôles, la MFA, les options Services, TFMC, les tickets et les sauvegardes. Une installation neuve doit être validée sur une VM de test avant production.

[Politique de sécurité](../SECURITY.md) · [Plan de tests V1.4.0](v1.4.0/TESTS.fr.md)
