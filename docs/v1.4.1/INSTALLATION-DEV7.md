# TicketFlow V1.4.1 DEV7 — Docker Compose

> Historique DEV7 : le guide d'installation Docker actuel, complet en français et anglais, est [docs/installation-docker.md](../installation-docker.md). Pour reproduire strictement la DEV7, utiliser le commit `ec3237fe36d22ea52172373247f70232e47f7e65`.

## Français

Docker est une option, **pas une obligation**. L'installation native Debian/Ubuntu reste disponible. DEV7 automatise la création des conteneurs, du réseau privé, des volumes, des secrets, du schéma SQL et du worker de tâches planifiées.

| Serveur web | Base SQL | Choix |
|---|---|---|
| Apache2 | MariaDB | apache2 mariadb |
| Apache2 | PostgreSQL | apache2 postgresql |
| Nginx + PHP-FPM | MariaDB | nginx mariadb |
| Nginx + PHP-FPM | PostgreSQL | nginx postgresql |

### 1. Préparation sur une VM de test vierge

Prérequis : Docker Engine, Docker Compose **v2** (commande `docker compose`), Git, OpenSSL, accès au démon Docker. Le port 8080 doit être libre. En root si nécessaire :

```bash
docker compose version
git clone --branch v1.4.1 --single-branch https://github.com/blueGameTV/TicketFlow.git
cd TicketFlow
```

Si le dépôt de la DEV6 existe déjà et ne contient aucune modification locale :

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
bash deploy/docker/backup.sh .ticketflow-backups/recette-001
```

Restaurer uniquement une sauvegarde de confiance vers un **nouveau projet vierge**, de même version et même moteur SQL. Exemple pour PostgreSQL vers une deuxième copie du dépôt :

```bash
# Dans un NOUVEAU clone DEV7 ; port et nom de projet distincts.
COMPOSE_PROJECT_NAME=ticketflow-restauration TF_HTTP_PORT=8081 \
  bash deploy/docker/setup.sh nginx postgresql http://192.168.1.35:8081
bash deploy/docker/restore.sh /chemin/vers/recette-001 --confirm-empty
```

La commande vérifie l'intégrité, le moteur, la version et l'absence d'utilisateurs avant de restaurer. Les nouveaux secrets SQL sont conservés, mais la clé MFA est restaurée. En cas d'échec, ne pas redémarrer une instance partiellement restaurée ; diagnostiquer et recommencer sur un autre projet vierge. Les sommes SHA-256 détectent une corruption, pas une modification malveillante. Ne jamais partager les sauvegardes ni les secrets, et ne jamais utiliser une sauvegarde de provenance inconnue. Ce mécanisme n'est pas une migration inter-moteurs ni une mise à niveau de version.

### 5. Recette automatisée

Le workflow `v141-dev7-compose.yml` couvre les quatre combinaisons : initialisation SQL, dossiers persistants, contrôles de santé, dashboards des quatre rôles, absence de ports SQL/FPM publics, recréation, tâches cron, sauvegarde/restauration vers une autre instance et refus d'écrasement. Les images sont construites localement, pas publiées dans un registre. TLS et migration des installations existantes ne font pas partie de cette recette.

## English

DEV7 adds optional Docker Compose orchestration. Native Debian/Ubuntu deployment remains available. Run `bash deploy/docker/setup.sh apache2 mariadb http://localhost:8080` (or choose any of the four web/database combinations above), then `docker compose up -d --build --wait`. Create the first admin interactively with `docker compose exec -u 0:33 app php scripts/setup-admin.php`. The database schema is created only on an empty data volume, and passwords/MFA key are generated in a private local directory. Only HTTP is published; SQL and PHP-FPM ports stay private. A single worker runs scheduled application tasks. Use `docker compose stop`, `up -d --wait`, and `down` without `-v` to preserve volumes. Use the backup and restore scripts above: backups are sensitive, require brief service downtime, and may only be restored to an empty project using the same engine and version. Do not edit the database engine or regenerate secrets on an existing deployment. HTTP is for local testing; production TLS and cross-engine migration are outside DEV7.
