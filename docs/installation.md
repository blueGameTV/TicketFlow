# Installation native — TicketFlow V1.4.1 (DEV10)

[English](#english) · [Installation Docker](installation-docker.md) · [README](../README.md)

> Branche de développement `v1.4.1`, réservée aux tests. Pour la version publiée, consulter la [branche stable main](https://github.com/blueGameTV/TicketFlow/tree/main). Ne pas relancer l'installation sur une instance existante. Docker est une autre méthode, facultative.

## Français

### 1. Prérequis

Utiliser une machine ou VM **vierge et dédiée**, avec systemd, une connexion Internet, APT et un accès root. Les distributions qualifiées en recette sont :

| Système | PHP natif |
|---|---|
| Debian 13 (Trixie) | 8.4 |
| Ubuntu 24.04 LTS | 8.3 |
| Ubuntu 26.04 LTS | 8.5 |

Les paquets proviennent des dépôts de la distribution. Aucun dépôt tiers ou PPA n'est ajouté automatiquement. Une autre version PHP préconfigurée ou un serveur web incompatible provoque un arrêt. Pour Ubuntu, les dépôts nécessaires, dont Universe si requis, doivent être disponibles.

L'installateur sélectionne **un seul serveur web** et **un seul moteur SQL**, indépendamment :

| Serveur web | Base de données |
|---|---|
| Apache2 | MariaDB |
| Apache2 | PostgreSQL |
| Nginx + PHP-FPM | MariaDB |
| Nginx + PHP-FPM | PostgreSQL |

### 2. Télécharger l'installateur

Dans un terminal root (`su -` sur Debian ou élévation autorisée sur Ubuntu) :

```bash
apt update
apt install -y curl ca-certificates
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/install.sh -o install.sh
```

Le téléchargement ne lance pas l'installation. Examiner le script avant de l'exécuter. Ne pas préinstaller manuellement Apache ou MariaDB si vous voulez choisir Nginx ou PostgreSQL.

### 3. Installer TicketFlow

```bash
bash install.sh
```

Choisir le serveur web et le moteur SQL puis confirmer le récapitulatif. L'assistant installe uniquement les dépendances sélectionnées, télécharge une archive de la branche et prépare le schéma SQL. Il demande ensuite le premier administrateur dans le terminal. Git n'est pas nécessaire.

Autre possibilité : sélectionner explicitement **une** configuration (sur une VM vierge par test) :

```bash
TICKETFLOW_WEB_SERVER=apache2 TICKETFLOW_DB_ENGINE=mariadb bash install.sh
# OU
TICKETFLOW_WEB_SERVER=apache2 TICKETFLOW_DB_ENGINE=postgresql bash install.sh
# OU
TICKETFLOW_WEB_SERVER=nginx TICKETFLOW_DB_ENGINE=mariadb bash install.sh
# OU
TICKETFLOW_WEB_SERVER=nginx TICKETFLOW_DB_ENGINE=postgresql bash install.sh
```

Pour afficher les paquets sans modifier le système :

```bash
TICKETFLOW_WEB_SERVER=nginx TICKETFLOW_DB_ENGINE=postgresql bash install.sh --platform-info
bash install.sh --source-info
```

Le mode interactif nécessite un terminal : télécharger le fichier puis lancer Bash, plutôt que passer le script dans un pipe.

### 4. Connexion et exploitation

Ouvrir l'adresse affichée, par exemple `http://192.168.1.35/login.php`. Le serveur web écoute sur le port 80. Le nom de serveur peut être défini avant l'installation avec `TICKETFLOW_SERVER_NAME`. L'adresse canonique est à la racine du site.

```bash
php /var/www/ticketflow/scripts/healthcheck.php
tfmc
```

- Application : `/var/www/ticketflow` par défaut.
- Configuration SQL et clé MFA : `config/config.php` et `config/mfa.key` dans le dossier applicatif, accès restreint.
- Données applicatives : `storage/`.
- Journaux d'installation : `/var/log/ticketflow/`.
- Tâches planifiées : `/etc/cron.d/ticketflow` (toutes les 5 minutes).

En cas d'erreur, vérifier le journal et l'état du service choisi : `systemctl status apache2` ou `systemctl status nginx`, et `systemctl status mariadb` ou `systemctl status postgresql`. Pour Nginx, vérifier également `php8.4-fpm` (adapter à la version du système). Ne jamais publier les mots de passe, les fichiers de configuration ou la clé MFA.

L'installation est destinée à la recette. Configurer TLS et les règles réseau avant toute exposition Internet. Ne pas relancer install.sh sur une installation existante, même après un échec partiel : diagnostiquer et conserver les données. Pour les instances existantes, consulter le [guide de mise à jour](upgrade.md).

## English

### 1. Requirements

Use a **fresh dedicated VM or server** with systemd, Internet access, APT and root privileges. Native test targets are Debian 13/PHP 8.4, Ubuntu 24.04 LTS/PHP 8.3 and Ubuntu 26.04 LTS/PHP 8.5. Packages come from distribution repositories; no external PPA is automatically added. The installer refuses an incompatible preconfigured PHP version or conflicting web server. Ensure required repositories are available.

Choose Apache2 or Nginx/PHP-FPM independently of MariaDB or PostgreSQL. Docker is optional and has a [separate installation guide](installation-docker.md).

### 2. Download and install

Open a root terminal and run:

```bash
apt update
apt install -y curl ca-certificates
curl -fsSL https://raw.githubusercontent.com/blueGameTV/TicketFlow/v1.4.1/install.sh -o install.sh
bash install.sh
```

Review the downloaded script first. Select the web server and database, then confirm the summary. Only the selected dependencies are installed. The archive is downloaded without Git and the schema is initialized. Enter the first administrator's details in the terminal. Do not pipe the installer into Bash if you want interactive infrastructure choices.

Alternatively, set `TICKETFLOW_WEB_SERVER=apache2` or `nginx` and `TICKETFLOW_DB_ENGINE=mariadb` or `postgresql` before `bash install.sh`. All four combinations are shown above. Use `--platform-info` to print the package plan without installing or `--source-info` to inspect the branch/version.

### 3. Access and operation

Open the displayed address, such as `http://192.168.1.35/login.php`. The native web server uses port 80. Set `TICKETFLOW_SERVER_NAME` before installation to specify a hostname. Run `php /var/www/ticketflow/scripts/healthcheck.php` for diagnostics and `tfmc` for the management console. Application files live under `/var/www/ticketflow` by default, protected SQL/MFA secrets under `config/`, data under `storage/`, installation logs under `/var/log/ticketflow/`, and scheduled tasks under `/etc/cron.d/ticketflow`.

If something fails, inspect the selected systemd services (web server, database, and PHP-FPM if applicable) and the installation log. Never disclose secrets. Set up TLS and network access controls before Internet exposure. Do not rerun the installer on an existing or partially installed instance; see the [upgrade guide](upgrade.md). This branch is for testing only; the stable release remains on main.
