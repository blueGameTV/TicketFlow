#!/usr/bin/env bash
set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
REPO_URL="${TICKETFLOW_REPO:-https://github.com/blueGameTV/TicketFlow.git}"
BRANCH="${TICKETFLOW_BRANCH:-v1.4.0}"
DB_NAME="ticketflow"
DB_USER="ticketflow_user"
APACHE_SITE="ticketflow.conf"
INSTALLER_BUILD="1.4.0-dev"

say() { printf '\n\033[1;34m[TicketFlow]\033[0m %s\n' "$*"; }
ok()  { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
fail(){ printf '\033[1;31m[ERREUR]\033[0m %s\n' "$*" >&2; exit 1; }

[[ ${EUID:-$(id -u)} -eq 0 ]] || fail "L'installateur doit être exécuté avec sudo/root."
[[ "${TICKETFLOW_ALLOW_DEV:-0}" == "1" ]] || fail "V1.4.0-dev : ajoutez TICKETFLOW_ALLOW_DEV=1 sur une VM de test dédiée."
[[ "$BRANCH" == "v1.4.0" ]] || fail "Cet installateur de développement cible uniquement la branche v1.4.0."
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] || fail "Installation existante : arrêt sans modification."
command -v apt-get >/dev/null 2>&1 || fail "Cet installateur cible Debian/Ubuntu."
for c in php git mysql openssl apache2ctl systemctl; do command -v "$c" >/dev/null || fail "Prérequis absent : $c"; done
php -r 'if (PHP_VERSION_ID < 80400 || !extension_loaded("pdo_mysql") || !extension_loaded("mbstring") || !extension_loaded("sodium")) exit(1);' || fail "PHP 8.4+ avec pdo_mysql, mbstring et sodium requis."
mysql --protocol=socket -uroot -N -B -e "SELECT 1" >/dev/null || fail "MariaDB root via socket indisponible."
if [[ "$(mysql --protocol=socket -uroot -N -B -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='ticketflow'")" != "0" ]]; then
  fail "La base ticketflow existe déjà ; installation vierge refusée. Utilisez une VM de test propre."
fi
if [[ -f /etc/apache2/sites-enabled/ticketflow.conf ]]; then fail "VirtualHost TicketFlow déjà actif."; fi
# VM dédiée uniquement : ne pas désactiver les sites Apache d'autres applications.
for site in /etc/apache2/sites-enabled/*; do
  [[ -e "$site" ]] || continue
  case "$(basename "$site")" in
    000-default.conf) ;;
    *) fail "Un autre site Apache est actif ($(basename "$site")). Installation DEV refusée." ;;
  esac
done

say "Vérification des prérequis déjà installés"
printf 'Installateur      : %s\n' "$INSTALLER_BUILD"
systemctl is-active --quiet mariadb || fail "MariaDB doit être démarré."
systemctl is-active --quiet apache2 || fail "Apache doit être démarré."
ok "Pré-requis présents. Aucun paquet ajouté ou mis à jour."

say "Récupération de TicketFlow (branche $BRANCH)"
# L'installation initiale ne doit jamais écraser une instance existante.
if [[ -d "$APP_DIR/.git" ]]; then
  fail "$APP_DIR contient déjà TicketFlow. Utilisez update.sh (ou sauvegardez et réinstallez sur une VM vierge)."
elif [[ -e "$APP_DIR" && -n "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]]; then
  fail "$APP_DIR existe déjà et n'est pas vide. Installation arrêtée sans supprimer son contenu."
fi

# La branche téléchargée pour install.sh doit aussi être celle du dépôt installé.
git ls-remote --exit-code --heads "$REPO_URL" "refs/heads/$BRANCH" >/dev/null \
  || fail "Branche $BRANCH introuvable dans $REPO_URL."
mkdir -p "$(dirname "$APP_DIR")"
git clone --branch "$BRANCH" --single-branch "$REPO_URL" "$APP_DIR"
INSTALLED_BRANCH="$(git -C "$APP_DIR" branch --show-current)"
[[ "$INSTALLED_BRANCH" == "$BRANCH" ]] || fail "Mauvaise branche clonée : $INSTALLED_BRANCH (attendu : $BRANCH)."
[[ -f "$APP_DIR/VERSION" ]] || fail "VERSION manquant après clonage."
ok "Code installé depuis $BRANCH dans $APP_DIR (version $(cat "$APP_DIR/VERSION"))."

DB_PASSWORD="$(openssl rand -hex 24)"

SERVER_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
[[ -n "$SERVER_IP" ]] || SERVER_IP="127.0.0.1"
BASE_URL="http://$SERVER_IP"

say "Création de la base de données"
mysql --protocol=socket -uroot <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL

if ! mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='roles'" | grep -qx '1'; then
  mysql --protocol=socket -uroot "$DB_NAME" < "$APP_DIR/database/schema.sql"
fi
# Le schéma initial ne contient pas encore la table de récupération ajoutée en v1.3.0
# La migration est idempotente (CREATE TABLE IF NOT EXISTS).
MIGRATION_FILE="$APP_DIR/database/migrations/v130_dev6_password_recovery.sql"
if [[ -s "$MIGRATION_FILE" ]]; then
  [[ -s "$MIGRATION_FILE" ]] || fail "Fichier de migration v1.3.1 absent ou vide : $MIGRATION_FILE"
  mysql --protocol=socket -uroot "$DB_NAME" < "$MIGRATION_FILE" \
    || fail "Impossible d'appliquer la migration v1.3.1."
  TABLE_PRESENT="$(mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='password_recovery_requests'")"
  [[ "$TABLE_PRESENT" == "1" ]] || fail "Table password_recovery_requests absente après migration."
  ok "Migration de récupération appliquée."
fi
ok "Base de données initialisée."

say "Génération de la configuration"
cat > "$APP_DIR/config/config.php" <<PHP
<?php
return [
    'app' => [
        'name' => 'TicketFlow',
        'base_url' => '${BASE_URL}',
        'environment' => 'production',
        'timezone' => 'Europe/Paris',
    ],
    'mail' => [
        'transport' => 'log',
        'host' => '127.0.0.1',
        'port' => 1025,
        'encryption' => 'none',
        'username' => '',
        'password' => '',
        'from_email' => 'ticketflow@example.local',
        'from_name' => 'TicketFlow',
        'timeout' => 15,
    ],
    'uploads' => [
        'max_file_size' => 10 * 1024 * 1024,
        'max_files_per_upload' => 5,
    ],
    'database' => [
        'host' => '127.0.0.1',
        'port' => 3306,
        'name' => '${DB_NAME}',
        'user' => '${DB_USER}',
        'password' => '${DB_PASSWORD}',
        'charset' => 'utf8mb4',
    ],
];
PHP

mkdir -p "$APP_DIR/storage/logs" "$APP_DIR/storage/uploads" "$APP_DIR/storage/cache" "$APP_DIR/storage/sessions"
# Aucun setup Web ni jeton d'installation : initialisation administrative locale par CLI.
chown -R www-data:www-data "$APP_DIR/storage"
find "$APP_DIR/storage" -type d -exec chmod 770 {} +
find "$APP_DIR/storage" -type f -exec chmod 660 {} +
chown root:www-data "$APP_DIR/config/config.php"
chmod 640 "$APP_DIR/config/config.php"
# Clé de chiffrement MFA par instance, hors du suivi Git.
umask 077
php -r 'echo base64_encode(random_bytes(SODIUM_CRYPTO_SECRETBOX_KEYBYTES)), PHP_EOL;' > "$APP_DIR/config/mfa.key"
chown root:www-data "$APP_DIR/config/mfa.key"
chmod 640 "$APP_DIR/config/mfa.key"
ok "Configuration locale et clé MFA créées."

say "Migrations V1.4.0"
php "$APP_DIR/scripts/mfa-migrate.php" || fail "Création des tables TOTP impossible."
PRESENCE_SQL="$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql"
[[ -s "$PRESENCE_SQL" ]] || fail "Migration de présence manquante."
mysql --protocol=socket -uroot "$DB_NAME" < "$PRESENCE_SQL" || fail "Migration Ticket Presence impossible."
ok "Migrations MFA et Ticket Presence appliquées."

say "Configuration PHP"
PHP_VERSION_SHORT="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
PHP_TICKETFLOW_INI_CONTENT=$'upload_max_filesize = 10M\npost_max_size = 64M\nmax_file_uploads = 10\nmemory_limit = 256M\n'
for PHP_SAPI_DIR in apache2 cli; do
  PHP_CONF_DIR="/etc/php/${PHP_VERSION_SHORT}/${PHP_SAPI_DIR}/conf.d"
  if [[ -d "$PHP_CONF_DIR" ]]; then
    printf '%s' "$PHP_TICKETFLOW_INI_CONTENT" > "$PHP_CONF_DIR/99-ticketflow.ini"
  fi
done
ok "Limites PHP configurées pour TicketFlow."

say "Configuration d'Apache"
cat > "/etc/apache2/sites-available/$APACHE_SITE" <<APACHE
<VirtualHost *:80>
    ServerName ${SERVER_IP}
    DocumentRoot ${APP_DIR}/public

    <Directory ${APP_DIR}/public>
        Options -Indexes +FollowSymLinks
        AllowOverride All
        Require all granted
        DirectoryIndex index.php
    </Directory>

    ErrorLog /var/log/apache2/ticketflow-error.log
    CustomLog /var/log/apache2/ticketflow-access.log combined
</VirtualHost>
APACHE

cat > /etc/apache2/conf-available/ticketflow-servername.conf <<APACHEGLOBAL
ServerName ${SERVER_IP}
APACHEGLOBAL

a2enmod rewrite headers >/dev/null
a2enconf ticketflow-servername >/dev/null 2>&1 || true
a2dissite 000-default >/dev/null 2>&1 || true
a2ensite "$APACHE_SITE" >/dev/null
# Ne pas supprimer ni modifier /var/www/html ou les fichiers d'autres sites.
apache2ctl configtest
systemctl restart apache2
ok "Apache pointe maintenant vers TicketFlow."

say "Activation des tâches automatiques"
cat > /etc/cron.d/ticketflow <<CRON
*/5 * * * * www-data /usr/bin/php ${APP_DIR}/scripts/cron/run.php >> ${APP_DIR}/storage/logs/cron.log 2>&1
CRON
chmod 644 /etc/cron.d/ticketflow
ok "Cron TicketFlow activé toutes les 5 minutes."

say "Vérification finale"
php "$APP_DIR/scripts/healthcheck.php" || fail "Healthcheck échoué : installation NON validée."

printf '\n\033[1;32m============================================================\033[0m\n'
printf '\033[1;32m TicketFlow est installé.\033[0m\n'
printf '\033[1;32m============================================================\033[0m\n\n'
printf 'Créer le premier Administrateur localement sur la VM :\n\n'
printf '  sudo php %s/scripts/setup-status.php\n' "$APP_DIR"
printf '  sudo php %s/scripts/setup-admin.php\n\n' "$APP_DIR"
printf 'Puis ouvrir %s/login.php dans votre navigateur.\n' "$BASE_URL"
printf 'La page Web setup.php?token n\x27est plus utilisée.\n'
