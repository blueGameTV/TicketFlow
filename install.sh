#!/usr/bin/env bash
# TicketFlow V1.4.1 — installateur natif de recette DEV10 (Debian 13, Ubuntu 24.04/26.04 LTS).
# La branche de test est explicitement isolée de main ; ne pas utiliser en production.
set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
DB_NAME="ticketflow"
DB_USER="ticketflow_user"
APACHE_SITE="ticketflow.conf"
INSTALLER_BUILD="1.4.1-dev.10"
BRANCH="${TICKETFLOW_BRANCH:-v1.4.1}"
WEB_ENGINE="${TICKETFLOW_WEB_SERVER:-}"
if [[ -z "$WEB_ENGINE" ]]; then
  if [[ "${1:-}" != "--source-info" && "${1:-}" != "--platform-info" && -t 0 && -t 1 ]]; then
    printf '\n  Choisissez le serveur web :\n  1. Apache2 (par défaut)\n  2. Nginx / PHP-FPM\n'
    read -r -p '  Votre choix [1/2] : ' web_choice
    case "$web_choice" in
      ''|1) WEB_ENGINE=apache2 ;;
      2) WEB_ENGINE=nginx ;;
      *) printf '%s\n' 'Choix invalide.' >&2; exit 1 ;;
    esac
  else
    WEB_ENGINE=apache2
  fi
fi
case "$WEB_ENGINE" in
  apache2|apache) WEB_ENGINE=apache2; WEB_LABEL=Apache2; WEB_PACKAGES=(apache2); WEB_COMMAND=apache2ctl; WEB_SAPI=apache2 ;;
  nginx) WEB_LABEL="Nginx / PHP-FPM"; WEB_PACKAGES=(nginx); WEB_COMMAND=nginx; WEB_SAPI=fpm ;;
  *) printf '%s\n' 'Serveur web non pris en charge.' >&2; exit 1 ;;
esac
DB_ENGINE="${TICKETFLOW_DB_ENGINE:-}"
if [[ -z "$DB_ENGINE" ]]; then
  if [[ "${1:-}" != "--source-info" && "${1:-}" != "--platform-info" && -t 0 && -t 1 ]]; then
    printf '\n  Choisissez le moteur de base de données :\n  1. MariaDB (par défaut)\n  2. PostgreSQL\n'
    read -r -p '  Votre choix [1/2] : ' db_choice
    case "$db_choice" in
      ''|1) DB_ENGINE=mariadb ;;
      2) DB_ENGINE=postgresql ;;
      *) printf '%s\n' 'Choix invalide.' >&2; exit 1 ;;
    esac
  else
    DB_ENGINE=mariadb
  fi
fi
if [[ "$BRANCH" != "v1.4.1" ]]; then
  printf '%s\n' 'Installateur de recette : seule la branche v1.4.1 est autorisée.' >&2
  exit 1
fi
case "$DB_ENGINE" in
  mariadb|mysql) DB_ENGINE="mariadb" ;;
  postgresql|pgsql) DB_ENGINE="postgresql" ;;
  *) printf '%s\n' 'Moteur de base de données non pris en charge.' >&2; exit 1 ;;
esac
if [[ "$DB_ENGINE" == "postgresql" ]]; then
  DB_LABEL=PostgreSQL
  DB_PORT=5432
  DB_DRIVER=pgsql
  DB_SERVICE=postgresql
  DB_PACKAGES=(postgresql postgresql-client postgresql-contrib)
  DB_COMMAND=psql
else
  DB_LABEL=MariaDB
  DB_PORT=3306
  DB_DRIVER=mysql
  DB_SERVICE=mariadb
  DB_PACKAGES=(mariadb-server mariadb-client)
  DB_COMMAND=mariadb
fi
ARCHIVE_URL="https://codeload.github.com/blueGameTV/TicketFlow/tar.gz/refs/heads/$BRANCH"

# Read-only check for CI and test operators; no root or downloads required.
if [[ "${1:-}" == "--source-info" && $# == 1 ]]; then
  printf 'branch=%s\nversion=%s\nengine=%s\nweb=%s\narchive=%s\n' "$BRANCH" "$INSTALLER_BUILD" "$DB_ENGINE" "$WEB_ENGINE" "$ARCHIVE_URL"
  exit 0
fi
# A single package plan is shared by the installer and platform qualification tests.
select_platform() {
  [[ -r /etc/os-release ]] || { echo "Distribution Linux non identifiée." >&2; return 1; }
  . /etc/os-release
  case "${ID:-}:${VERSION_ID:-}" in
    debian:13) PHP_SERIES=8.4 ;;
    ubuntu:24.04) PHP_SERIES=8.3 ;;
    ubuntu:26.04) PHP_SERIES=8.5 ;;
    *) printf 'Distribution non qualifiée : %s %s. Utilisez Debian 13, Ubuntu 24.04 LTS ou Ubuntu 26.04 LTS.\n' "${ID:-?}" "${VERSION_ID:-?}" >&2; return 1 ;;
  esac
  OS_ID="$ID"; OS_VERSION="$VERSION_ID"
  if [[ "$WEB_ENGINE" == nginx ]]; then
    WEB_PACKAGES+=("php${PHP_SERIES}-fpm")
  else
    WEB_PACKAGES+=("libapache2-mod-php${PHP_SERIES}")
  fi
  PHP_PACKAGES=("php${PHP_SERIES}-cli" "php${PHP_SERIES}-mbstring" "php${PHP_SERIES}-xml" "php${PHP_SERIES}-zip" "php${PHP_SERIES}-curl" "php${PHP_SERIES}-${DB_DRIVER}")
  PACKAGES=(curl tar openssl ca-certificates cron "${DB_PACKAGES[@]}" "${WEB_PACKAGES[@]}" "${PHP_PACKAGES[@]}")
}
if [[ "${1:-}" == "--platform-info" && $# == 1 ]]; then
  select_platform || exit 1
  printf 'os=%s\nos_version=%s\nphp=%s\nweb=%s\nengine=%s\npackages=%s\n' "$OS_ID" "$OS_VERSION" "$PHP_SERIES" "$WEB_ENGINE" "$DB_ENGINE" "${PACKAGES[*]}"
  exit 0
fi
if [[ $# -ne 0 ]]; then
  printf '%s\n' 'Argument invalide. Utilisez --source-info, --platform-info ou lancez sans argument.' >&2
  exit 1
fi
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  printf '%s\n' 'Ouvrez une session root (su -) et relancez le script de recette.' >&2
  exit 1
fi

# Journal technique séparé de l'écran utilisateur.
export DEBIAN_FRONTEND=noninteractive
umask 077
LOG_DIR="/var/log/ticketflow"
LOG_FILE="$LOG_DIR/install-$(date +%Y%m%d-%H%M%S).log"
PHASE=0
TOTAL_PHASES=10
COLOR=false
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then COLOR=true; fi

paint() {
  local color="$1"; shift
  if "$COLOR"; then printf '\033[%sm%s\033[0m' "$color" "$*"; else printf '%s' "$*"; fi
}
say() {
  PHASE=$((PHASE+1))
  printf '\n'
  paint '1;36' "[$PHASE/$TOTAL_PHASES] "
  printf '%s\n' "$*"
}
ok()   { paint '1;32' '   ✓ '; printf '%s\n' "$*"; }
warn() { paint '1;33' '   ! '; printf '%s\n' "$*"; }
fail() {
  printf '\n' >&2
  paint '1;31' 'INSTALLATION INTERROMPUE' >&2
  printf '\n%s\n' "$*" >&2
  [[ -f "$LOG_FILE" ]] && printf 'Journal : %s\n' "$LOG_FILE" >&2
  exit 1
}
run_quiet() {
  local label="$1"; shift
  printf '\n=== %s ===\n' "$label" >> "$LOG_FILE"
  if "$@" >>"$LOG_FILE" 2>&1; then ok "$label"; else fail "$label : voir le journal pour le diagnostic."; fi
}
on_failure() {
  local line="$1" code="$2"
  trap - ERR
  printf 'Erreur ligne %s, code %s\n' "$line" "$code" >> "$LOG_FILE" 2>/dev/null || true
  fail "Une étape n'a pas pu se terminer."
}
trap 'on_failure "$LINENO" "$?"' ERR

[[ "$EUID" -eq 0 ]] || { printf 'Des droits administrateur sont nécessaires.\n' >&2; exit 1; }
mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"
touch "$LOG_FILE"
chmod 600 "$LOG_FILE"

printf '\n'
paint '1;36' '  T I C K E T F L O W'
printf '\n'
printf '  Installation de recette TicketFlow · v%s\n' "$INSTALLER_BUILD"
printf '  Branche : %s | %s / %s | TEST UNIQUEMENT\n' "$BRANCH" "$WEB_LABEL" "$DB_LABEL"
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Assistant de configuration pour Debian / Ubuntu\n'
printf '  Une installation existante ne sera jamais remplacée.\n'

say "Vérification de la machine"
[[ "$BRANCH" == "v1.4.1" ]] || fail "Source de distribution non prise en charge."
[[ ! -L "$APP_DIR" ]] || fail "Le chemin d’installation est un lien symbolique : aucun fichier ne sera remplacé."
[[ ! -e "$APP_DIR" || ( -d "$APP_DIR" && -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ) ]] || fail "Une installation existe déjà dans $APP_DIR. Ne relancez pas l'installation sur cette instance ; la mise à jour de recette sera traitée en DEV9."
[[ "$APP_DIR" =~ ^/[a-zA-Z0-9_./-]+$ && "$APP_DIR" != *..* && "$APP_DIR" != / ]] || fail "Chemin d'installation invalide."
command -v apt-get >/dev/null 2>&1 || fail "Debian ou Ubuntu avec apt-get est requis."
command -v systemctl >/dev/null 2>&1 && [[ -d /run/systemd/system ]] || fail "Le système natif doit utiliser systemd."
select_platform || fail "Distribution non qualifiée pour cette recette."
if command -v php >/dev/null 2>&1; then
  [[ "$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')" == "$PHP_SERIES" ]] || fail "Une autre version PHP est déjà configurée. Utilisez un serveur vierge ; aucune alternative PHP ne sera modifiée."
fi
ok "Distribution $OS_ID $OS_VERSION — PHP $PHP_SERIES."
# Do not take over a pre-existing server or site.
if [[ "$WEB_ENGINE" == nginx ]]; then
  if systemctl is-active --quiet apache2 || command -v apache2ctl >/dev/null 2>&1; then
    fail "Apache2 est déjà installé : utilisez une machine vierge pour tester Nginx. Aucun service ne sera désactivé."
  fi
  SITE_DIR=/etc/nginx/sites-enabled
  DEFAULT_SITE=default
  [[ ! -e "$SITE_DIR/default" || -L "$SITE_DIR/default" ]] || fail "Site Nginx default non standard : aucun site ne sera modifié."
  [[ ! -e /etc/nginx/sites-available/ticketflow.conf ]] || fail "Un site TicketFlow Nginx existe déjà."
else
  if systemctl is-active --quiet nginx || command -v nginx >/dev/null 2>&1; then
    fail "Nginx est déjà installé : utilisez une machine vierge pour tester Apache2."
  fi
  SITE_DIR=/etc/apache2/sites-enabled
  DEFAULT_SITE=000-default.conf
  [[ ! -e /etc/apache2/sites-available/ticketflow.conf ]] || fail "Un site TicketFlow Apache existe déjà."
fi
for site in "$SITE_DIR"/*; do
  [[ -e "$site" || -L "$site" ]] || continue
  [[ "$(basename "$site")" == "$DEFAULT_SITE" ]] || fail "Site web existant : $(basename "$site"). Aucun site ne sera modifié."
done
if [[ "$WEB_ENGINE" == nginx ]]; then
  for site in /etc/nginx/conf.d/*.conf; do
    [[ ! -e "$site" ]] || fail "Configuration Nginx personnalisée détectée : $site."
  done
fi
SERVER_IP="$(hostname -I 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/) {print $i; exit}}')"
SERVER_IP="${SERVER_IP:-127.0.0.1}"
SERVER_NAME="${TICKETFLOW_SERVER_NAME:-$SERVER_IP}"
[[ "$SERVER_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || fail "Nom de serveur invalide."
BASE_URL="http://$SERVER_NAME"
ok "Machine compatible, aucun TicketFlow préexistant détecté."
if [[ -t 0 && -t 1 ]]; then
  printf "\n  L'assistant prépare automatiquement $WEB_LABEL, $DB_LABEL et PHP.\n"
  read -r -p '  Démarrer l’installation ? [O/n] ' answer
  case "${answer,,}" in ""|o|oui|y|yes) ;; *) printf 'Installation annulée.\n'; exit 0 ;; esac
fi

say "Préparation des composants nécessaires"
run_quiet "Informations des paquets actualisées" apt-get update -qq
run_quiet "Disponibilité des paquets vérifiée" apt-get -s install "${PACKAGES[@]}"
run_quiet "Composants système installés" apt-get install -y -qq "${PACKAGES[@]}"
for cmd in php curl tar "$DB_COMMAND" openssl "$WEB_COMMAND" systemctl; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Composant manquant : $cmd."
done
if ! php -r 'if (PHP_VERSION_ID < 80300 || PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION !== $argv[1]) exit(1); foreach (["pdo","pdo_".$argv[2],"mbstring","sodium","fileinfo","zip","xml","curl","posix"] as $e) { if (!extension_loaded($e)) { fwrite(STDERR,"Extension manquante : $e\n"); exit(1); } }' "$PHP_SERIES" "$DB_DRIVER" >>"$LOG_FILE" 2>&1; then
  fail "PHP $PHP_SERIES ou ses extensions ne sont pas disponibles ; voir le journal. Aucun dépôt tiers ne sera ajouté."
fi
PHP_VERSION_SHORT="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
if [[ "$WEB_ENGINE" == nginx ]]; then
  FPM_SERVICE="php${PHP_VERSION_SHORT}-fpm"
  FPM_SOCKET="/run/php/php${PHP_VERSION_SHORT}-fpm.sock"
  run_quiet "PHP-FPM démarré" systemctl enable --now "$FPM_SERVICE"
  [[ -S "$FPM_SOCKET" ]] || fail "Socket PHP-FPM introuvable : $FPM_SOCKET."
fi
run_quiet "Serveur $WEB_LABEL démarré" systemctl enable --now "$WEB_ENGINE"
run_quiet "Base $DB_LABEL démarrée" systemctl enable --now "$DB_SERVICE"
run_quiet "Service cron démarré" systemctl enable --now cron
if [[ "$DB_ENGINE" == "postgresql" ]]; then
  # The postgres OS account authenticates locally via peer, without a password.
  pg_admin() { runuser -u postgres -- psql -X -p "$DB_PORT" -d postgres -v ON_ERROR_STOP=1 "$@"; }
  pg_admin -Atqc "SELECT 1" >>"$LOG_FILE" 2>&1 || fail "Connexion administrative locale à PostgreSQL indisponible."
  [[ "$(pg_admin -Atqc "SELECT COUNT(*) FROM pg_database WHERE datname='$DB_NAME'")" == 0 ]] || fail "La base TicketFlow existe déjà ; aucune donnée existante ne sera remplacée."
  [[ "$(pg_admin -Atqc "SELECT COUNT(*) FROM pg_roles WHERE rolname='$DB_USER'")" == 0 ]] || fail "Le compte PostgreSQL existe déjà ; aucun identifiant ne sera remplacé."
else
mariadb --protocol=socket -uroot -N -B -e "SELECT 1" >>"$LOG_FILE" 2>&1 \
  || fail "Connexion administrative locale à MariaDB indisponible."
if [[ "$(mariadb --protocol=socket -uroot -N -B -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='ticketflow'")" != "0" ]]; then
  fail "La base TicketFlow existe déjà ; aucune donnée existante ne sera remplacée."
fi
if [[ "$(mariadb --protocol=socket -uroot -N -B -e "SELECT COUNT(*) FROM mysql.user WHERE User='ticketflow_user' AND Host='localhost'")" != "0" ]]; then
  fail "Le compte SQL local ticketflow_user existe déjà ; aucun identifiant ne sera remplacé."
fi
fi
ok "$WEB_LABEL, $DB_LABEL et PHP sont disponibles."

say "Téléchargement de TicketFlow"
# Téléchargement HTTPS d'une archive de branche (pas de client Git).
# Le nom de branche est explicite : aucun téléchargement de main ni de v1.4.0.
[[ ! -L "$APP_DIR" && ( ! -e "$APP_DIR" || ( -d "$APP_DIR" && -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ) ) ]] \
  || fail "Installation existante détectée. Aucune donnée ne sera remplacée."
TMP_DIR="$(mktemp -d /tmp/ticketflow-setup.XXXXXXXX)"
chmod 700 "$TMP_DIR"
ARCHIVE_FILE="$TMP_DIR/ticketflow.tar.gz"
run_quiet "Archive officielle téléchargée" \
  curl --proto '=https' --tlsv1.2 --fail --location --silent --show-error --retry 2 \
       --output "$ARCHIVE_FILE" "$ARCHIVE_URL"
tar -tzf "$ARCHIVE_FILE" >>"$LOG_FILE" 2>&1 || fail "L'archive téléchargée est endommagée."
mkdir -p "$APP_DIR"
tar --no-same-owner --no-same-permissions -xzf "$ARCHIVE_FILE" \
    --strip-components=1 -C "$APP_DIR" >>"$LOG_FILE" 2>&1 \
  || fail "Impossible d'extraire les fichiers de TicketFlow."
[[ -f "$APP_DIR/VERSION" && -f "$APP_DIR/database/schema.sql" \
   && -f "$APP_DIR/scripts/setup-admin.php" ]] \
  || fail "L'archive ne contient pas les fichiers attendus."
[[ "$(tr -d '[:space:]' < "$APP_DIR/VERSION")" == "$INSTALLER_BUILD" ]] \
  || fail "La version téléchargée ne correspond pas à la recette $INSTALLER_BUILD."
printf 'archive=github-codeload\nbranch=%s\nweb=%s\nos=%s\nos_version=%s\nphp=%s\n' "$BRANCH" "$WEB_ENGINE" "$OS_ID" "$OS_VERSION" "$PHP_SERIES" > "$APP_DIR/.ticketflow-source"
chmod 600 "$APP_DIR/.ticketflow-source"
rm -rf -- "$TMP_DIR"
ok "TicketFlow $INSTALLER_BUILD a été récupéré depuis $BRANCH sans Git."

DB_PASSWORD="$(openssl rand -hex 24)"


say "Création de la base de données"
if [[ "$DB_ENGINE" == "postgresql" ]]; then
  [[ -s "$APP_DIR/database/postgresql/schema.sql" ]] || fail "Schéma PostgreSQL absent."
  # Do not log SQL containing the generated password, including client errors.
  if ! pg_admin >/dev/null 2>&1 <<SQL
CREATE ROLE ${DB_USER} LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD '${DB_PASSWORD}';
CREATE DATABASE ${DB_NAME} OWNER ${DB_USER} ENCODING 'UTF8' TEMPLATE template0;
REVOKE ALL ON DATABASE ${DB_NAME} FROM PUBLIC;
SQL
  then fail "Impossible de créer le rôle ou la base PostgreSQL ; aucune information secrète n’a été journalisée."; fi
  PGPASSWORD="$DB_PASSWORD" psql -X -h 127.0.0.1 -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -v ON_ERROR_STOP=1 < "$APP_DIR/database/postgresql/schema.sql" >>"$LOG_FILE" 2>&1 \
    || fail "Impossible d'initialiser le schéma PostgreSQL."
else
if ! mariadb --protocol=socket -uroot >/dev/null 2>&1 <<SQL
CREATE DATABASE \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL
then fail "Impossible de créer le compte ou la base MariaDB ; aucune information secrète n’a été journalisée."; fi

if ! mariadb -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='roles'" | grep -qx '1'; then
  mariadb --protocol=socket -uroot "$DB_NAME" < "$APP_DIR/database/schema.sql" >>"$LOG_FILE" 2>&1
fi
# Le schéma initial ne contient pas encore la table de récupération ajoutée en v1.3.0
# La migration est idempotente (CREATE TABLE IF NOT EXISTS).
MIGRATION_FILE="$APP_DIR/database/migrations/v130_dev6_password_recovery.sql"
[[ -s "$MIGRATION_FILE" ]] || fail "Fichier de migration v1.3.1 absent ou vide : $MIGRATION_FILE"
if [[ -s "$MIGRATION_FILE" ]]; then
  mariadb --protocol=socket -uroot "$DB_NAME" < "$MIGRATION_FILE" >>"$LOG_FILE" 2>&1 \
    || fail "Impossible d'appliquer la migration v1.3.1."
  TABLE_PRESENT="$(mariadb -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='password_recovery_requests'")"
  [[ "$TABLE_PRESENT" == "1" ]] || fail "Table password_recovery_requests absente après migration."
  ok "Migration de récupération appliquée."
fi
fi
ok "Base de données $DB_LABEL initialisée."

say "Configuration sécurisée de TicketFlow"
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
        'engine' => '${DB_ENGINE}',
        'host' => '127.0.0.1',
        'port' => ${DB_PORT},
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

say "Activation des fonctionnalités de sécurité"
if [[ "$DB_ENGINE" == "postgresql" ]]; then
  ok "Tables de sécurité MFA, récupération et présence intégrées au schéma PostgreSQL."
else
php "$APP_DIR/scripts/mfa-migrate.php" >>"$LOG_FILE" 2>&1 || fail "Création des tables TOTP impossible."
PRESENCE_SQL="$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql"
[[ -s "$PRESENCE_SQL" ]] || fail "Migration de présence manquante."
mariadb --protocol=socket -uroot "$DB_NAME" < "$PRESENCE_SQL" >>"$LOG_FILE" 2>&1 || fail "Migration Ticket Presence impossible."
ok "Migrations MFA et Ticket Presence appliquées."
fi

say "Configuration du serveur web"
PHP_VERSION_SHORT="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
PHP_TICKETFLOW_INI_CONTENT=$'upload_max_filesize = 10M\npost_max_size = 64M\nmax_file_uploads = 10\nmemory_limit = 256M\n'
for PHP_SAPI_DIR in "$WEB_SAPI" cli; do
  PHP_CONF_DIR="/etc/php/${PHP_VERSION_SHORT}/${PHP_SAPI_DIR}/conf.d"
  if [[ -d "$PHP_CONF_DIR" ]]; then
    printf '%s' "$PHP_TICKETFLOW_INI_CONTENT" > "$PHP_CONF_DIR/99-ticketflow.ini"
  fi
done
ok "Limites PHP configurées pour TicketFlow."

if [[ "$WEB_ENGINE" == nginx ]]; then
  printf '\n  Préparation de Nginx et PHP-FPM…\n'
  printf 'cgi.fix_pathinfo = 0\n' > "/etc/php/${PHP_VERSION_SHORT}/fpm/conf.d/98-ticketflow-pathinfo.ini"
  bash "$APP_DIR/deploy/nginx/render-config.sh" "$APP_DIR" "$SERVER_NAME" "$FPM_SOCKET" 80 > /etc/nginx/sites-available/ticketflow.conf
  chmod 644 /etc/nginx/sites-available/ticketflow.conf
  ln -s /etc/nginx/sites-available/ticketflow.conf /etc/nginx/sites-enabled/ticketflow.conf
  # Only the distribution default symlink is disabled; original file stays available.
  if [[ -L /etc/nginx/sites-enabled/default ]]; then
    rm /etc/nginx/sites-enabled/default
  elif [[ -e /etc/nginx/sites-enabled/default ]]; then
    fail "Site Nginx default non standard : configuration à vérifier manuellement."
  fi
  run_quiet "Configuration Nginx vérifiée" nginx -t
  run_quiet "PHP-FPM actualisé" systemctl restart "$FPM_SERVICE"
  run_quiet "Serveur Nginx actualisé" systemctl reload nginx
  ok "Nginx pointe maintenant vers TicketFlow."
else
printf "\n  Préparation d’Apache…\n"
bash "$APP_DIR/deploy/apache/render-config.sh" "$APP_DIR" "$SERVER_NAME" > "/etc/apache2/sites-available/$APACHE_SITE"

cat > /etc/apache2/conf-available/ticketflow-servername.conf <<APACHEGLOBAL
ServerName ${SERVER_NAME}
APACHEGLOBAL

a2enmod rewrite headers >>"$LOG_FILE" 2>&1
a2enconf ticketflow-servername >>"$LOG_FILE" 2>&1 || true
a2dissite 000-default >>"$LOG_FILE" 2>&1 || true
a2ensite "$APACHE_SITE" >>"$LOG_FILE" 2>&1
# Ne pas supprimer ni modifier /var/www/html ou les fichiers d'autres sites.
run_quiet "Configuration Apache vérifiée" apache2ctl configtest
run_quiet "Serveur web actualisé" systemctl restart apache2
ok "Apache pointe maintenant vers TicketFlow."
fi

say "Activation des services automatiques"
cat > /etc/cron.d/ticketflow <<CRON
*/5 * * * * www-data /usr/bin/php ${APP_DIR}/scripts/cron/run.php >> ${APP_DIR}/storage/logs/cron.log 2>&1
CRON
chmod 644 /etc/cron.d/ticketflow
ok "Cron TicketFlow activé toutes les 5 minutes."

# Correction des droits créés lors de l'extraction de l'archive sous umask 077.
# Installation de la commande tfmc. Ni la base ni les secrets ne sont remplacés.
run_quiet "Permissions web et console TFMC configurées" env TICKETFLOW_WEB_SERVER="$WEB_ENGINE" bash "$APP_DIR/scripts/repair-install.sh" --runtime-only

say "Contrôles de fonctionnement"
php "$APP_DIR/scripts/healthcheck.php" >>"$LOG_FILE" 2>&1 || fail "Healthcheck échoué : installation NON validée."
# Un HTTP 403 doit bloquer l'installation plutôt que passer inaperçu.
HTTP_STATUS="$(curl --silent --output /dev/null --max-time 10 --header "Host: $SERVER_NAME" --write-out '%{http_code}' "http://127.0.0.1/login.php" || true)"
case "$HTTP_STATUS" in
  200|302|303) ok "Page de connexion HTTP accessible." ;;
  *) fail "La page de connexion ne répond pas correctement (HTTP $HTTP_STATUS). Vérifiez la configuration du serveur web et les permissions dans le journal." ;;
esac


say "Création du compte Administrateur"
printf '  Définissez le premier compte de votre entreprise.\n'
if [[ -r /dev/tty ]]; then
  # Depuis curl | bash, stdin contient le script ; /dev/tty reste le clavier.
  php "$APP_DIR/scripts/setup-admin.php" < /dev/tty || fail "Compte Administrateur non créé. Reprenez avec : php $APP_DIR/scripts/setup-admin.php"
  ok "Premier compte Administrateur créé."
  # En recette, conserver les sources SQL, la documentation et les tests hors du DocumentRoot.
  ok "Sources et tests conservés pour la recette."
else
  fail "Aucun terminal interactif disponible. Ouvrez la console de Debian et exécutez : php $APP_DIR/scripts/setup-admin.php"
fi

printf '\n'
paint '1;32' '  ✓ INSTALLATION DE TICKETFLOW TERMINÉE'
printf '\n'
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Version      : %s\n' "$(cat "$APP_DIR/VERSION")"
printf '  Système      : %s %s (PHP %s)\n' "$OS_ID" "$OS_VERSION" "$PHP_SERIES"
printf '  Serveur web  : %s\n' "$WEB_LABEL"
printf '  Base SQL     : %s\n' "$DB_LABEL"
printf '  Application  : %s/login.php\n' "$BASE_URL"
printf '  Journal      : %s\n' "$LOG_FILE"
printf '  Commande TFMC : tfmc\n'
printf '  Configurez HTTPS avant toute exposition sur Internet.\n'
printf '  ─────────────────────────────────────────────────────────\n\n'

# TFMC démarre dans la même console une fois le compte créé.
if [[ -r /dev/tty ]]; then
  printf '\nOuverture de TicketFlow Management Console...\n'
  tfmc_rc=0
  /usr/local/bin/tfmc < /dev/tty || tfmc_rc=$?
  if [[ "$tfmc_rc" == 42 ]]; then
    printf "TFMC fermé. Pour une session root dédiée : exec /usr/local/bin/tfmc\n"
  elif [[ "$tfmc_rc" != 0 ]]; then
    warn "TFMC ne s’est pas ouvert. Vous pouvez utiliser : tfmc"
  fi
fi
