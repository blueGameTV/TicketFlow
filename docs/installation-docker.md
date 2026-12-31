# Installation Docker — TicketFlow V1.4.1

[English](#english) · [Installation native](installation.md) · [README](../README.md)

> Version stable `1.4.1`. Ne pas lancer install.sh : Docker Compose est indépendant. Pour une instance existante, conserver ses volumes et secrets et suivre le [guide de mise à jour](upgrade.md).

## Français

Docker est une option, **pas une obligation**. L'installation native Debian/Ubuntu reste disponible. Les cinq fichiers Compose sont regroupés dans `deploy/docker/`. Le script de configuration renseigne `COMPOSE_FILE` dans `.env` ; exécuter les commandes Docker depuis la racine du dépôt.

Docker Compose automatise la création des conteneurs, du réseau privé, des volumes, des secrets, du schéma SQL et du worker de tâches planifiées.

| Serveur web | Base SQL | Choix |
|---|---|---|
| Apache2 | MariaDB | apache2 mariadb |
| Apache2 | PostgreSQL | apache2 postgresql |
| Nginx + PHP-FPM | MariaDB | nginx mariadb |
| Nginx + PHP-FPM | PostgreSQL | nginx postgresql |

### 1. Préparation sur une VM vierge

Prérequis : Docker Engine, Docker Compose **v2** (commande `docker compose`), Git, OpenSSL, accès au démon Docker. Le port 8080 doit être libre. Sur Debian 13 avec les dépôts Debian, depuis une session root :

```bash
apt update
apt install -y docker.io docker-compose git openssl ca-certificates
systemctl enable --now docker
```

Sur Ubuntu ou si Docker Engine provient d'un autre dépôt, utiliser le paquet Compose v2 adapté à cette installation existante ; ne pas mélanger les distributions de Docker. Vérifier :

```bash
docker compose version
git clone --branch v1.4.1 --single-branch https://github.com/blueGameTV/TicketFlow.git
cd TicketFlow
```

Si vous avez uniquement construit les images Docker (aucun déploiement, aucun volume, aucun secret) et que le dépôt ne contient aucune modification locale :

```bash
cd ~/TicketFlow
git pull --ff-only origin v1.4.1
```

### 2. Choisir et démarrer

Lancer **une seule** commande parmi les quatre suivantes ; remplacer l'adresse IP d'exemple par celle de votre VM.

```bash
bash deploy/docker/setup.sh apache2 mariadb http://192.168.1.35:8080
# OU
bash deploy/docker/setup.sh apache2 postgresql http://192.168.1.35:8080
# OU
bash deploy/docker/setup.sh nginx mariadb http://192.168.1.35:8080
# OU
bash deploy/docker/setup.sh nginx postgresql http://192.168.1.35:8080
```

Sans arguments, `bash deploy/docker/setup.sh` propose les choix dans le terminal. La configuration locale `.env` sélectionne les fichiers Compose ; elle ne contient aucun mot de passe. Les secrets aléatoires sont dans `.ticketflow-secrets/` (répertoire privé 0700, fichiers montés en lecture seule). La préparation refuse de les écraser, y compris si un volume du projet existe déjà. Ne pas modifier le moteur SQL d'un projet existant (migration ultérieure).

```bash
docker compose up -d --build --wait
docker compose ps
docker compose exec -u 0:33 app php scripts/setup-admin.php
```

Saisir les informations du premier administrateur dans le terminal. La commande refuse une base contenant déjà des utilisateurs. Ouvrir `http://192.168.1.35:8080` (la racine ; `/ticketflow` redirige vers la racine). Le schéma n'est initialisé que si le volume SQL est vierge. Le service worker exécute les tâches planifiées toutes les 60 secondes sans chevauchement ; n'en lancer qu'un seul.

**Option port/interface** : pour limiter l'écoute à la machine locale, utiliser `TF_HTTP_BIND=127.0.0.1 TF_HTTP_PORT=8081 bash deploy/docker/setup.sh nginx postgresql http://localhost:8081`. Par défaut seul le port HTTP 8080 est publié sur toutes les interfaces ; SQL et FPM ne sont jamais publiés. Le réseau DB est interne. HTTP sans TLS est destiné au test local uniquement.

### 3. Exploitation et persistance

```bash
docker compose ps
docker compose logs -f app
docker compose exec app php scripts/healthcheck.php
docker compose stop
docker compose up -d --wait
# Recréer les conteneurs sans supprimer les données :
docker compose up -d --force-recreate --wait
# Retirer les conteneurs/réseaux en conservant les volumes :
docker compose down
```

Ne pas lancer `docker compose down -v` sur une instance à conserver. Les volumes `app_data` et `db_data` sont propres au nom de projet Compose (par défaut ticketflow). Ne pas supprimer `.ticketflow-secrets/` (clé MFA indispensable au déchiffrement).

### 4. Sauvegarde et restauration

La sauvegarde est **hors ligne pour le service web**, le SQL reste disponible pour un export logique cohérent. SQL, fichiers applicatifs, clé MFA et sommes SHA-256 sont conservés dans un répertoire privé. Les sessions/cache temporaires ne sont pas sauvegardés. La sauvegarde redémarre les services à la fin ; prévoir une interruption.

```bash
bash deploy/docker/backup.sh .ticketflow-backups/sauvegarde-001
```

Restaurer uniquement une sauvegarde de confiance vers un **nouveau projet vierge**, de même version et même moteur SQL. Exemple pour PostgreSQL vers une deuxième copie du dépôt :

```bash
# Dans un NOUVEAU clone de la même version ; port et nom de projet distincts.
COMPOSE_PROJECT_NAME=ticketflow-restauration TF_HTTP_PORT=8081 \
  bash deploy/docker/setup.sh nginx postgresql http://192.168.1.35:8081
bash deploy/docker/restore.sh /chemin/vers/sauvegarde-001 --confirm-empty
```

La commande vérifie l'intégrité, le moteur, la version et l'absence d'utilisateurs avant de restaurer. Les nouveaux secrets SQL sont conservés, mais la clé MFA est restaurée. En cas d'échec, ne pas redémarrer une instance partiellement restaurée ; diagnostiquer et recommencer sur un autre projet vierge. Les sommes SHA-256 détectent une corruption, pas une modification malveillante. Ne jamais partager les sauvegardes ni les secrets, et ne jamais utiliser une sauvegarde de provenance inconnue. Ce mécanisme n'est pas une migration inter-moteurs ni une mise à niveau de version.

### 5. Tests automatisés

Le workflow `v141-dev7-compose.yml` couvre les quatre combinaisons : initialisation SQL, dossiers persistants, contrôles de santé, dashboards des quatre rôles, absence de ports SQL/FPM publics, recréation, tâches cron, sauvegarde/restauration vers une autre instance et refus d'écrasement. Les images sont construites localement, pas publiées dans un registre. TLS et migration inter-moteurs ne sont pas automatisés. Voir le [guide de mise à jour](upgrade.md) pour les installations existantes.

## English

Compose files are in `deploy/docker/`; the generated `.env` selects them, so run Docker Compose from the repository root. Docker is optional and uses its own installer; do not run the native `install.sh`. Keep existing deployment volumes and secrets and follow the [upgrade guide](upgrade.md).

### 1. Prerequisites

Use Docker Engine with Docker Compose **v2**, Git, OpenSSL and access to the Docker daemon. Port 8080 must be free. On Debian 13 using Debian packages, run:

```bash
apt update
apt install -y docker.io docker-compose git openssl ca-certificates
systemctl enable --now docker
docker compose version
git clone --branch v1.4.1 --single-branch https://github.com/blueGameTV/TicketFlow.git
cd TicketFlow
```

On Ubuntu or with Docker Engine installed from another repository, use the matching Compose v2 package; do not mix Docker distributions. If you have only built Docker images and have no existing Compose deployment or secrets, you may fast-forward your clean repository instead.

### 2. Select the independent web and database choices

Run **one** of these commands, replacing the example IP with your server's address:

```bash
bash deploy/docker/setup.sh apache2 mariadb http://192.168.1.35:8080
# OR
bash deploy/docker/setup.sh apache2 postgresql http://192.168.1.35:8080
# OR
bash deploy/docker/setup.sh nginx mariadb http://192.168.1.35:8080
# OR
bash deploy/docker/setup.sh nginx postgresql http://192.168.1.35:8080
```

With no arguments, the script prompts for the choices. It generates `.env` (no passwords) and a private `.ticketflow-secrets/` directory, refusing to overwrite an existing project or its volumes. Then run:

```bash
docker compose up -d --build --wait
docker compose ps
docker compose exec -u 0:33 app php scripts/setup-admin.php
```

Create the first administrator interactively and open `http://192.168.1.35:8080`. The schema is initialized only on an empty SQL volume. A single worker handles scheduled tasks every 60 seconds; do not scale it. Only the HTTP port is published. SQL and FPM stay private. To bind to localhost and a different port, use `TF_HTTP_BIND=127.0.0.1 TF_HTTP_PORT=8081 bash deploy/docker/setup.sh nginx postgresql http://localhost:8081`. HTTP is for local testing only; production TLS is not configured.

### 3. Operating and preserving data

```bash
docker compose ps
docker compose logs -f app
docker compose exec app php scripts/healthcheck.php
docker compose stop
docker compose up -d --wait
docker compose up -d --force-recreate --wait
docker compose down
```

Never use `docker compose down -v` if you need to keep your data. The app_data and db_data volumes belong to the Compose project. Keep the `.ticketflow-secrets/` directory, especially the MFA encryption key. Do not change the database engine or regenerate credentials for an existing project.

### 4. Backup and restore

The backup briefly stops the web application and worker, exports SQL and application files, saves the MFA key and SHA-256 integrity checks, then restarts the services. Session/cache files are excluded. The resulting directory contains private data and must be protected.

```bash
bash deploy/docker/backup.sh .ticketflow-backups/test-001
```

Restore only a trusted backup to a **new empty project**, with the same version and database engine. For example, in a separate clone:

```bash
COMPOSE_PROJECT_NAME=ticketflow-restore TF_HTTP_PORT=8081 \
  bash deploy/docker/setup.sh nginx postgresql http://192.168.1.35:8081
bash deploy/docker/restore.sh /path/to/test-001 --confirm-empty
```

The script verifies the checksum, engine/version and absence of users. New database credentials are retained, and the original MFA key is restored. Checksums detect corruption, not malicious tampering. If restoration fails, do not restart a partly restored deployment. Cross-engine migration and upgrades are not supported by this procedure.

### 5. Automated tests

GitHub Actions exercises all four combinations, authenticated dashboards, private ports, recreation, scheduled tasks, backup and restoration into a new project, and refusal to overwrite a populated database. Images are built locally, not published to a registry. Native installations remain independent.
