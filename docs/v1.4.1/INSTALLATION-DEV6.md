# TicketFlow V1.4.1 DEV6 — Docker

## Français

DEV6 fournit des images de développement à construire depuis la branche `v1.4.1`. Docker reste facultatif : les installations natives DEV5 restent disponibles. Les deux moteurs SQL sont pris en charge indépendamment du choix du serveur web.

| Cible Docker | Service | Port interne |
|---|---|---|
| apache | Apache2 + PHP 8.4 | 8080 |
| fpm | PHP 8.4-FPM | 9000 (réseau privé uniquement) |
| nginx | Nginx (avec service FPM nommé app) | 8080 |

Sur une VM de test, installer Docker Engine et Git, puis :

```bash
git clone --branch v1.4.1 --single-branch https://github.com/blueGameTV/TicketFlow.git
cd TicketFlow
docker build --target apache -t ticketflow:1.4.1-dev.6-apache .
docker build --target fpm -t ticketflow:1.4.1-dev.6-fpm .
docker build --target nginx -t ticketflow:1.4.1-dev.6-nginx .
```

Ne construire que la cible Apache **ou** les cibles nginx et fpm selon le choix. Ces commandes ne démarrent pas encore une instance. Les images utilisent Debian 13 et ses paquets PHP 8.4 ; les tags sont versionnés, mais les dépôts APT et le tag de base évoluent. Pour verrouiller la base, utiliser `--build-arg DEBIAN_IMAGE=debian:13-slim@sha256:<digest-vérifié>` ; un verrouillage complet des paquets nécessiterait également un dépôt APT figé.

### Démarrage manuel sur une VM vierge

Exécuter en root, depuis la racine du dépôt. Choisir **une base** et **un serveur web**. Ne pas réutiliser les noms/volumes d'une installation existante.

```bash
docker network create ticketflow-dev6
docker volume create ticketflow-dev6-storage
docker volume create ticketflow-dev6-db
install -d -m 700 /root/ticketflow-dev6-secrets
install -d -m 750 -o root -g 33 /root/ticketflow-dev6-secrets/app
umask 077
openssl rand -hex 24 > /root/ticketflow-dev6-secrets/app/ticketflow_db_password
openssl rand -base64 32 > /root/ticketflow-dev6-secrets/app/ticketflow_mfa_key
openssl rand -hex 24 > /root/ticketflow-dev6-secrets/db_root
chgrp 33 /root/ticketflow-dev6-secrets/app/*
chmod 440 /root/ticketflow-dev6-secrets/app/*
# Copies destinées uniquement au conteneur SQL, lisibles par son UID.
cp /root/ticketflow-dev6-secrets/app/ticketflow_db_password /root/ticketflow-dev6-secrets/db_app
chmod 444 /root/ticketflow-dev6-secrets/db_root /root/ticketflow-dev6-secrets/db_app
```

Conserver ce répertoire privé (notamment la clé MFA) pour les sauvegardes. Ne jamais régénérer les secrets d'une instance existante. Les fichiers individuels montés dans la base sont protégés côté hôte par le répertoire root 0700.

**Option MariaDB** :

```bash
docker run -d --name ticketflow-db --network ticketflow-dev6 --network-alias db \
  -v ticketflow-dev6-db:/var/lib/mysql \
  -v /root/ticketflow-dev6-secrets/db_root:/run/secrets/db_root:ro \
  -v /root/ticketflow-dev6-secrets/db_app:/run/secrets/db_app:ro \
  -e MARIADB_DATABASE=ticketflow -e MARIADB_USER=ticketflow_user \
  -e MARIADB_PASSWORD_FILE=/run/secrets/db_app \
  -e MARIADB_ROOT_PASSWORD_FILE=/run/secrets/db_root mariadb:11.4
until docker exec ticketflow-db healthcheck.sh --connect --innodb_initialized; do sleep 2; done
docker exec -i ticketflow-db sh -c 'MYSQL_PWD="$(cat /run/secrets/db_root)" mariadb -uroot' < database/schema.sql
for m in v130_dev6_password_recovery v140_dev11_ticket_presence; do
  docker exec -i ticketflow-db sh -c 'MYSQL_PWD="$(cat /run/secrets/db_root)" mariadb -uroot ticketflow' < "database/migrations/$m.sql"
done
DB_ENGINE=mariadb
```

**Option PostgreSQL** (à la place de MariaDB) :

```bash
docker run -d --name ticketflow-db --network ticketflow-dev6 --network-alias db \
  -v ticketflow-dev6-db:/var/lib/postgresql/data \
  -v /root/ticketflow-dev6-secrets/db_root:/run/secrets/db_root:ro \
  -v /root/ticketflow-dev6-secrets/db_app:/run/secrets/db_app:ro \
  -e POSTGRES_PASSWORD_FILE=/run/secrets/db_root postgres:16
until docker exec ticketflow-db pg_isready -h 127.0.0.1 -U postgres; do sleep 2; done
# La valeur est générée en hexadécimal ; elle ne contient pas de caractères SQL spéciaux.
docker exec -i ticketflow-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 <<SQL
CREATE ROLE ticketflow_user LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD '$(cat /root/ticketflow-dev6-secrets/db_app)';
CREATE DATABASE ticketflow OWNER ticketflow_user;
REVOKE ALL ON DATABASE ticketflow FROM PUBLIC;
SQL
docker exec -i ticketflow-db sh -c 'PGPASSWORD="$(cat /run/secrets/db_app)" psql -h 127.0.0.1 -U ticketflow_user -d ticketflow -v ON_ERROR_STOP=1' < database/postgresql/schema.sql
DB_ENGINE=postgresql
```

**Choisir le serveur web**. Remplacer l'adresse IP d'exemple par celle de la VM (port hôte 8080 libre).

```bash
BASE_URL=http://192.168.1.35:8080
COMMON=(--name ticketflow-app --network ticketflow-dev6 --network-alias app
  --cap-drop ALL --security-opt no-new-privileges
  -v ticketflow-dev6-storage:/var/www/ticketflow/storage
  -v /root/ticketflow-dev6-secrets/app:/run/secrets:ro
  -e TF_DB_ENGINE="$DB_ENGINE" -e TF_BASE_URL="$BASE_URL")
# Option Apache
docker run -d "${COMMON[@]}" -p 8080:8080 ticketflow:1.4.1-dev.6-apache
# OU option Nginx + PHP-FPM (ne pas exécuter les deux options)
# docker run -d "${COMMON[@]}" ticketflow:1.4.1-dev.6-fpm
# docker run -d --name ticketflow-nginx --network ticketflow-dev6 --cap-drop ALL --security-opt no-new-privileges -p 8080:8080 ticketflow:1.4.1-dev.6-nginx
```

Pour Nginx, décommenter les deux lignes correspondantes et ne pas lancer Apache. Ne jamais publier le port 9000 ou les ports SQL. Finaliser :

```bash
if [ "$DB_ENGINE" = mariadb ]; then docker exec ticketflow-app php scripts/mfa-migrate.php; fi
docker exec ticketflow-app php scripts/healthcheck.php
docker exec -u 0:33 -it ticketflow-app php scripts/setup-admin.php
docker ps
```

Ouvrir l'URL définie dans BASE_URL. La racine `/` est l'adresse canonique ; `/ticketflow` redirige vers elle. L'accès HTTP est destiné à la recette locale, pas à la production sur Internet. TLS, démarrage orchestré, sauvegardes/restauration et planification du cron seront traités dans les étapes suivantes. Les conteneurs applicatifs ne s'exécutent pas en root ; seule l'initialisation CLI du premier administrateur utilise temporairement root (groupe 33).

Les données applicatives sont dans `ticketflow-dev6-storage`, les données SQL dans `ticketflow-dev6-db`. Pour arrêter sans perdre les données : `docker stop ticketflow-app ticketflow-db` (et `docker stop ticketflow-nginx` si utilisé). Ne pas supprimer les volumes. Pour les diagnostics : `docker logs ticketflow-app`, `docker exec ticketflow-app php scripts/healthcheck.php`, `docker exec ticketflow-app tail -n 50 storage/logs/php-error.log`.

### Configuration

`TF_DB_ENGINE` (mariadb/postgresql), `TF_DB_HOST` (db), `TF_DB_PORT` (3306/5432), `TF_DB_NAME` (ticketflow), `TF_DB_USER` (ticketflow_user), `TF_DB_PASSWORD_FILE` (chemin du secret), `TF_BASE_URL` (URL racine), `TF_TIMEZONE` (Europe/Paris). Le courrier utilise le transport log par défaut ; SMTP peut être configuré avec TF_MAIL_* et TF_MAIL_PASSWORD_FILE.

DEV7 simplifiera ce démarrage à l'aide de Docker Compose. Les tests CI de DEV6 couvrent les 4 combinaisons et les dashboards authentifiés des 4 rôles. Ils se trouvent dans `tests/dev6`.

## English

DEV6 introduces optional versioned Docker images using Debian 13 and PHP 8.4. Native installations are unchanged. Build the `apache` target or both `fpm` and `nginx` targets using the commands above. Both MariaDB and PostgreSQL are supported independently. The application runs as UID 33, keeps storage on a volume and reads database/MFA secrets from read-only runtime mounts. The database and FPM ports are private; only the HTTP service is published. Follow the manual development-only deployment above, choosing one database and web server. The first admin must be created interactively through the CLI; never expose setup scripts over HTTP. Preserve volumes and secrets, especially the MFA key. DEV7 will provide Docker Compose orchestration. The base tag and APT repositories may evolve: pin an approved image digest and package snapshot for fully locked rebuilds. No production TLS or scheduled cron is provided by DEV6 alone.
