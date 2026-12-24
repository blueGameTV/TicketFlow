#!/usr/bin/env bash
# TicketFlow V1.4.0 — bootstrap non privilégié.
# L'utilisateur lance "curl .../install.sh | bash" sans sudo explicite.
# Installation Apache/MariaDB : privilèges root toujours nécessaires.
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  printf '%s\n' '' 'TicketFlow nécessite une autorisation administrateur pour configurer le serveur.'
  if ! command -v sudo >/dev/null 2>&1; then
    printf '%s\n' 'Aucun mécanisme d’élévation disponible. Ouvrez une session administrateur (su -) et relancez la commande.' >&2
    exit 1
  fi
  if ! command -v curl >/dev/null 2>&1; then
    printf '%s\n' 'curl est nécessaire pour télécharger le programme d’installation.' >&2
    exit 1
  fi
  # L'exécution depuis un tube ne permet pas de rejouer bash "$0".
  # Le programme complet est récupéré par HTTPS puis relancé avec privilèges.
  _ticketflow_source_ref="v1.4.0"
  _ticketflow_main_version="$(curl --proto '=https' --tlsv1.2 -fsSL --max-time 8 'https://raw.githubusercontent.com/blueGameTV/TicketFlow/main/VERSION' 2>/dev/null || true)"
  if [[ "${_ticketflow_main_version//[
    printf '%s\n' 'Téléchargement de l’installateur impossible. Aucune modification du système.' >&2
    exit 1
  }
  exec sudo -- bash -c "$_ticketflow_installer"
fi

set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
DB_NAME="ticketflow"
DB_USER="ticketflow_user"
APACHE_SITE="ticketflow.conf"
INSTALLER_BUILD="1.4.0"
# La branche stable est utilisée automatiquement lorsque main publie 1.4.0.
# Tant que main contient 1.3.2, les essais v1.4.0 restent isolés.
BRANCH="${TICKETFLOW_BRANCH:-v1.4.0}"
if [[ -z "${TICKETFLOW_BRANCH:-}" ]]; then
  MAIN_VERSION="$(curl --proto '=https' --tlsv1.2 -fsSL --max-time 8 'https://raw.githubusercontent.com/blueGameTV/TicketFlow/main/VERSION' 2>/dev/null || true)"
  if [[ "${MAIN_VERSION//[

# Assistant TicketFlow v1.4.0 — journal technique séparé de l'écran utilisateur.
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
printf '  Installation de TicketFlow · Security Update v%s\n' "$INSTALLER_BUILD"
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Assistant de configuration pour Debian / Ubuntu\n'
printf '  Une installation existante ne sera jamais remplacée.\n'

say "Vérification de la machine"
[[ "$BRANCH" == "v1.4.0" || "$BRANCH" == "main" ]] || fail "Source de distribution non prise en charge."
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] || fail "Une installation existe déjà dans $APP_DIR. Utilisez update.sh."
command -v apt-get >/dev/null 2>&1 || fail "Debian ou Ubuntu avec apt-get est requis."
command -v systemctl >/dev/null 2>&1 || fail "Le système doit utiliser systemd."
[[ -f /etc/os-release ]] || fail "Distribution Linux non identifiée."
. /etc/os-release
case "$ID" in debian|ubuntu) ;; *) fail "Distribution non prise en charge : $ID." ;; esac
[[ ! -e /etc/apache2/sites-enabled/ticketflow.conf ]] || fail "Un site TicketFlow existe déjà."
for site in /etc/apache2/sites-enabled/*; do
  [[ -e "$site" ]] || continue
  case "$(basename "$site")" in
    000-default.conf) ;;
    *) fail "Site Apache détecté : $(basename "$site"). Installation arrêtée pour ne pas le modifier." ;;
  esac
done
ok "Machine compatible, aucun TicketFlow préexistant détecté."
if [[ -t 0 && -t 1 ]]; then
  printf "\n  L'assistant prépare automatiquement Apache, MariaDB et PHP.\n"
  read -r -p '  Démarrer l’installation ? [O/n] ' answer
  [[ "$answer" != 'n' && "$answer" != 'N' && "$answer" != 'non' ]] || { printf 'Installation annulée.\n'; exit 0; }
fi

say "Préparation des composants nécessaires"
run_quiet "Informations des paquets actualisées" apt-get update -qq
run_quiet "Composants système installés" apt-get install -y -qq \
  apache2 mariadb-server mariadb-client curl tar openssl ca-certificates \
  php php-cli libapache2-mod-php php-mysql php-mbstring php-xml php-zip php-curl
for cmd in php curl tar mysql openssl apache2ctl systemctl; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Composant manquant : $cmd."
done
if ! php -r 'if (PHP_VERSION_ID < 80400 || !extension_loaded("pdo_mysql") || !extension_loaded("mbstring") || !extension_loaded("sodium")) exit(1);' >>"$LOG_FILE" 2>&1; then
  fail "PHP 8.4+ indisponible sur ce système. Utilisez Debian 13 (Trixie) ou une distribution avec PHP 8.4 et les extensions pdo_mysql, mbstring et sodium."
fi
run_quiet "Serveur Apache démarré" systemctl enable --now apache2
run_quiet "Base MariaDB démarrée" systemctl enable --now mariadb
mysql --protocol=socket -uroot -N -B -e "SELECT 1" >>"$LOG_FILE" 2>&1 \
  || fail "Connexion administrative locale à MariaDB indisponible."
if [[ "$(mysql --protocol=socket -uroot -N -B -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='ticketflow'")" != "0" ]]; then
  fail "La base TicketFlow existe déjà ; aucune donnée existante ne sera remplacée."
fi
ok "Apache, MariaDB et PHP sont disponibles."

say "Téléchargement de TicketFlow"
# Téléchargement HTTPS d'une archive de branche (pas de client Git).
# Le nom de branche est explicite : un tag v1.4.0 peut aussi exister.
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] \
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
[[ "$(tr -d '[:space:]' < "$APP_DIR/VERSION")" == "1.4.0" ]] \
  || fail "La version téléchargée ne correspond pas à V1.4.0."
printf 'archive=github-codeload\nbranch=%s\n' "$BRANCH" > "$APP_DIR/.ticketflow-source"
chmod 600 "$APP_DIR/.ticketflow-source"
rm -rf -- "$TMP_DIR"
ok "TicketFlow v1.4.0 a été récupéré sans Git."

DB_PASSWORD="$(openssl rand -hex 24)"

SERVER_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
[[ -n "$SERVER_IP" ]] || SERVER_IP="127.0.0.1"
BASE_URL="http://$SERVER_IP"

say "Création de la base de données"
mysql --protocol=socket -uroot >>"$LOG_FILE" 2>&1 <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL

if ! mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='roles'" | grep -qx '1'; then
  mysql --protocol=socket -uroot "$DB_NAME" < "$APP_DIR/database/schema.sql" >>"$LOG_FILE" 2>&1
fi
# Le schéma initial ne contient pas encore la table de récupération ajoutée en v1.3.0
# La migration est idempotente (CREATE TABLE IF NOT EXISTS).
MIGRATION_FILE="$APP_DIR/database/migrations/v130_dev6_password_recovery.sql"
if [[ -s "$MIGRATION_FILE" ]]; then
  [[ -s "$MIGRATION_FILE" ]] || fail "Fichier de migration v1.3.1 absent ou vide : $MIGRATION_FILE"
  mysql --protocol=socket -uroot "$DB_NAME" < "$MIGRATION_FILE" >>"$LOG_FILE" 2>&1 \
    || fail "Impossible d'appliquer la migration v1.3.1."
  TABLE_PRESENT="$(mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='password_recovery_requests'")"
  [[ "$TABLE_PRESENT" == "1" ]] || fail "Table password_recovery_requests absente après migration."
  ok "Migration de récupération appliquée."
fi
ok "Base de données initialisée."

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

say "Activation des fonctionnalités de sécurité"
php "$APP_DIR/scripts/mfa-migrate.php" >>"$LOG_FILE" 2>&1 || fail "Création des tables TOTP impossible."
PRESENCE_SQL="$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql"
[[ -s "$PRESENCE_SQL" ]] || fail "Migration de présence manquante."
mysql --protocol=socket -uroot "$DB_NAME" < "$PRESENCE_SQL" >>"$LOG_FILE" 2>&1 || fail "Migration Ticket Presence impossible."
ok "Migrations MFA et Ticket Presence appliquées."

say "Configuration du serveur web"
PHP_VERSION_SHORT="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
PHP_TICKETFLOW_INI_CONTENT=$'upload_max_filesize = 10M\npost_max_size = 64M\nmax_file_uploads = 10\nmemory_limit = 256M\n'
for PHP_SAPI_DIR in apache2 cli; do
  PHP_CONF_DIR="/etc/php/${PHP_VERSION_SHORT}/${PHP_SAPI_DIR}/conf.d"
  if [[ -d "$PHP_CONF_DIR" ]]; then
    printf '%s' "$PHP_TICKETFLOW_INI_CONTENT" > "$PHP_CONF_DIR/99-ticketflow.ini"
  fi
done
ok "Limites PHP configurées pour TicketFlow."

printf "\n  Préparation d’Apache…\n"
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

a2enmod rewrite headers >>"$LOG_FILE" 2>&1
a2enconf ticketflow-servername >>"$LOG_FILE" 2>&1 || true
a2dissite 000-default >>"$LOG_FILE" 2>&1 || true
a2ensite "$APACHE_SITE" >>"$LOG_FILE" 2>&1
# Ne pas supprimer ni modifier /var/www/html ou les fichiers d'autres sites.
run_quiet "Configuration Apache vérifiée" apache2ctl configtest
run_quiet "Serveur web actualisé" systemctl restart apache2
ok "Apache pointe maintenant vers TicketFlow."

say "Activation des services automatiques"
cat > /etc/cron.d/ticketflow <<CRON
*/5 * * * * www-data /usr/bin/php ${APP_DIR}/scripts/cron/run.php >> ${APP_DIR}/storage/logs/cron.log 2>&1
CRON
chmod 644 /etc/cron.d/ticketflow
ok "Cron TicketFlow activé toutes les 5 minutes."

# Correction des droits créés lors de l'extraction de l'archive sous umask 077.
# Installation de la commande sudo tfmc. Ni la base ni les secrets ne sont remplacés.
run_quiet "Permissions web et console TFMC configurées" bash "$APP_DIR/scripts/repair-install.sh" --runtime-only

say "Contrôles de fonctionnement"
php "$APP_DIR/scripts/healthcheck.php" >>"$LOG_FILE" 2>&1 || fail "Healthcheck échoué : installation NON validée."
# Un HTTP 403 doit bloquer l'installation plutôt que passer inaperçu.
HTTP_STATUS="$(curl --silent --output /dev/null --max-time 10 --write-out '%{http_code}' "http://127.0.0.1/login.php" || true)"
case "$HTTP_STATUS" in
  200|302|303) ok "Page de connexion HTTP accessible." ;;
  *) fail "La page de connexion ne répond pas correctement (HTTP $HTTP_STATUS). Vérifiez la configuration Apache et les permissions dans le journal." ;;
esac


say "Création du compte Administrateur"
printf '  Définissez le premier compte de votre entreprise.\n'
if [[ -r /dev/tty ]]; then
  # Depuis curl | bash, stdin contient le script ; /dev/tty reste le clavier.
  php "$APP_DIR/scripts/setup-admin.php" < /dev/tty || fail "Compte Administrateur non créé. Reprenez avec : sudo php $APP_DIR/scripts/setup-admin.php"
  ok "Premier compte Administrateur créé."
  # Une fois tous les contrôles et la création du compte réussis,
  # supprimer uniquement les documents et sources SQL inutiles au runtime.
  run_quiet "Nettoyage des fichiers non nécessaires" bash "$APP_DIR/scripts/cleanup-install.sh"
else
  fail "Aucun terminal interactif disponible. Ouvrez la console de Debian et exécutez : sudo php $APP_DIR/scripts/setup-admin.php"
fi

printf '\n'
paint '1;32' '  ✓ INSTALLATION DE TICKETFLOW TERMINÉE'
printf '\n'
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Version      : %s\n' "$(cat "$APP_DIR/VERSION")"
printf '  Application  : %s/login.php\n' "$BASE_URL"
printf '  Journal      : %s\n' "$LOG_FILE"
printf '  Commande TFMC : sudo tfmc\n'
printf '  Configurez HTTPS avant toute exposition sur Internet.\n'
printf '  ─────────────────────────────────────────────────────────\n\n'

# TFMC démarre dans la même console une fois le compte créé.
if [[ -r /dev/tty ]]; then
  printf '\nOuverture de TicketFlow Management Console...\n'
  /usr/local/bin/tfmc < /dev/tty || warn "TFMC ne s’est pas ouvert. Vous pouvez utiliser : sudo tfmc"
fi
\\r\\n\\t ']/}" == '1.4.0' ]]; then
    _ticketflow_source_ref="main"
  fi
  _ticketflow_installer="$(curl --proto '=https' --tlsv1.2 -fsSL --retry 2 "https://raw.githubusercontent.com/blueGameTV/TicketFlow/${_ticketflow_source_ref}/install.sh")" || {
    printf '%s\n' 'Téléchargement de l’installateur impossible. Aucune modification du système.' >&2
    exit 1
  }
  exec sudo -- bash -c "$_ticketflow_installer"
fi

set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
ARCHIVE_URL="https://codeload.github.com/blueGameTV/TicketFlow/tar.gz/refs/heads/v1.4.0"
BRANCH="${TICKETFLOW_BRANCH:-v1.4.0}"
DB_NAME="ticketflow"
DB_USER="ticketflow_user"
APACHE_SITE="ticketflow.conf"
INSTALLER_BUILD="1.4.0"

# Assistant TicketFlow v1.4.0 — journal technique séparé de l'écran utilisateur.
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
printf '  Installation de TicketFlow · Security Update v%s\n' "$INSTALLER_BUILD"
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Assistant de configuration pour Debian / Ubuntu\n'
printf '  Une installation existante ne sera jamais remplacée.\n'

say "Vérification de la machine"
[[ "$BRANCH" == "v1.4.0" ]] || fail "Seule la branche v1.4.0 est prise en charge."
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] || fail "Une installation existe déjà dans $APP_DIR. Utilisez update.sh."
command -v apt-get >/dev/null 2>&1 || fail "Debian ou Ubuntu avec apt-get est requis."
command -v systemctl >/dev/null 2>&1 || fail "Le système doit utiliser systemd."
[[ -f /etc/os-release ]] || fail "Distribution Linux non identifiée."
. /etc/os-release
case "$ID" in debian|ubuntu) ;; *) fail "Distribution non prise en charge : $ID." ;; esac
[[ ! -e /etc/apache2/sites-enabled/ticketflow.conf ]] || fail "Un site TicketFlow existe déjà."
for site in /etc/apache2/sites-enabled/*; do
  [[ -e "$site" ]] || continue
  case "$(basename "$site")" in
    000-default.conf) ;;
    *) fail "Site Apache détecté : $(basename "$site"). Installation arrêtée pour ne pas le modifier." ;;
  esac
done
ok "Machine compatible, aucun TicketFlow préexistant détecté."
if [[ -t 0 && -t 1 ]]; then
  printf "\n  L'assistant prépare automatiquement Apache, MariaDB et PHP.\n"
  read -r -p '  Démarrer l’installation ? [O/n] ' answer
  [[ "$answer" != 'n' && "$answer" != 'N' && "$answer" != 'non' ]] || { printf 'Installation annulée.\n'; exit 0; }
fi

say "Préparation des composants nécessaires"
run_quiet "Informations des paquets actualisées" apt-get update -qq
run_quiet "Composants système installés" apt-get install -y -qq \
  apache2 mariadb-server mariadb-client curl tar openssl ca-certificates \
  php php-cli libapache2-mod-php php-mysql php-mbstring php-xml php-zip php-curl
for cmd in php curl tar mysql openssl apache2ctl systemctl; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Composant manquant : $cmd."
done
if ! php -r 'if (PHP_VERSION_ID < 80400 || !extension_loaded("pdo_mysql") || !extension_loaded("mbstring") || !extension_loaded("sodium")) exit(1);' >>"$LOG_FILE" 2>&1; then
  fail "PHP 8.4+ indisponible sur ce système. Utilisez Debian 13 (Trixie) ou une distribution avec PHP 8.4 et les extensions pdo_mysql, mbstring et sodium."
fi
run_quiet "Serveur Apache démarré" systemctl enable --now apache2
run_quiet "Base MariaDB démarrée" systemctl enable --now mariadb
mysql --protocol=socket -uroot -N -B -e "SELECT 1" >>"$LOG_FILE" 2>&1 \
  || fail "Connexion administrative locale à MariaDB indisponible."
if [[ "$(mysql --protocol=socket -uroot -N -B -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='ticketflow'")" != "0" ]]; then
  fail "La base TicketFlow existe déjà ; aucune donnée existante ne sera remplacée."
fi
ok "Apache, MariaDB et PHP sont disponibles."

say "Téléchargement de TicketFlow"
# Téléchargement HTTPS d'une archive de branche (pas de client Git).
# Le nom de branche est explicite : un tag v1.4.0 peut aussi exister.
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] \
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
[[ "$(tr -d '[:space:]' < "$APP_DIR/VERSION")" == "1.4.0" ]] \
  || fail "La version téléchargée ne correspond pas à V1.4.0."
printf 'archive=github-codeload\nbranch=v1.4.0\n' > "$APP_DIR/.ticketflow-source"
chmod 600 "$APP_DIR/.ticketflow-source"
rm -rf -- "$TMP_DIR"
ok "TicketFlow v1.4.0 a été récupéré sans Git."

DB_PASSWORD="$(openssl rand -hex 24)"

SERVER_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
[[ -n "$SERVER_IP" ]] || SERVER_IP="127.0.0.1"
BASE_URL="http://$SERVER_IP"

say "Création de la base de données"
mysql --protocol=socket -uroot >>"$LOG_FILE" 2>&1 <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL

if ! mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='roles'" | grep -qx '1'; then
  mysql --protocol=socket -uroot "$DB_NAME" < "$APP_DIR/database/schema.sql" >>"$LOG_FILE" 2>&1
fi
# Le schéma initial ne contient pas encore la table de récupération ajoutée en v1.3.0
# La migration est idempotente (CREATE TABLE IF NOT EXISTS).
MIGRATION_FILE="$APP_DIR/database/migrations/v130_dev6_password_recovery.sql"
if [[ -s "$MIGRATION_FILE" ]]; then
  [[ -s "$MIGRATION_FILE" ]] || fail "Fichier de migration v1.3.1 absent ou vide : $MIGRATION_FILE"
  mysql --protocol=socket -uroot "$DB_NAME" < "$MIGRATION_FILE" >>"$LOG_FILE" 2>&1 \
    || fail "Impossible d'appliquer la migration v1.3.1."
  TABLE_PRESENT="$(mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='password_recovery_requests'")"
  [[ "$TABLE_PRESENT" == "1" ]] || fail "Table password_recovery_requests absente après migration."
  ok "Migration de récupération appliquée."
fi
ok "Base de données initialisée."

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

say "Activation des fonctionnalités de sécurité"
php "$APP_DIR/scripts/mfa-migrate.php" >>"$LOG_FILE" 2>&1 || fail "Création des tables TOTP impossible."
PRESENCE_SQL="$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql"
[[ -s "$PRESENCE_SQL" ]] || fail "Migration de présence manquante."
mysql --protocol=socket -uroot "$DB_NAME" < "$PRESENCE_SQL" >>"$LOG_FILE" 2>&1 || fail "Migration Ticket Presence impossible."
ok "Migrations MFA et Ticket Presence appliquées."

say "Configuration du serveur web"
PHP_VERSION_SHORT="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
PHP_TICKETFLOW_INI_CONTENT=$'upload_max_filesize = 10M\npost_max_size = 64M\nmax_file_uploads = 10\nmemory_limit = 256M\n'
for PHP_SAPI_DIR in apache2 cli; do
  PHP_CONF_DIR="/etc/php/${PHP_VERSION_SHORT}/${PHP_SAPI_DIR}/conf.d"
  if [[ -d "$PHP_CONF_DIR" ]]; then
    printf '%s' "$PHP_TICKETFLOW_INI_CONTENT" > "$PHP_CONF_DIR/99-ticketflow.ini"
  fi
done
ok "Limites PHP configurées pour TicketFlow."

printf "\n  Préparation d’Apache…\n"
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

a2enmod rewrite headers >>"$LOG_FILE" 2>&1
a2enconf ticketflow-servername >>"$LOG_FILE" 2>&1 || true
a2dissite 000-default >>"$LOG_FILE" 2>&1 || true
a2ensite "$APACHE_SITE" >>"$LOG_FILE" 2>&1
# Ne pas supprimer ni modifier /var/www/html ou les fichiers d'autres sites.
run_quiet "Configuration Apache vérifiée" apache2ctl configtest
run_quiet "Serveur web actualisé" systemctl restart apache2
ok "Apache pointe maintenant vers TicketFlow."

say "Activation des services automatiques"
cat > /etc/cron.d/ticketflow <<CRON
*/5 * * * * www-data /usr/bin/php ${APP_DIR}/scripts/cron/run.php >> ${APP_DIR}/storage/logs/cron.log 2>&1
CRON
chmod 644 /etc/cron.d/ticketflow
ok "Cron TicketFlow activé toutes les 5 minutes."

# Correction des droits créés lors de l'extraction de l'archive sous umask 077.
# Installation de la commande sudo tfmc. Ni la base ni les secrets ne sont remplacés.
run_quiet "Permissions web et console TFMC configurées" bash "$APP_DIR/scripts/repair-install.sh" --runtime-only

say "Contrôles de fonctionnement"
php "$APP_DIR/scripts/healthcheck.php" >>"$LOG_FILE" 2>&1 || fail "Healthcheck échoué : installation NON validée."
# Un HTTP 403 doit bloquer l'installation plutôt que passer inaperçu.
HTTP_STATUS="$(curl --silent --output /dev/null --max-time 10 --write-out '%{http_code}' "http://127.0.0.1/login.php" || true)"
case "$HTTP_STATUS" in
  200|302|303) ok "Page de connexion HTTP accessible." ;;
  *) fail "La page de connexion ne répond pas correctement (HTTP $HTTP_STATUS). Vérifiez la configuration Apache et les permissions dans le journal." ;;
esac


say "Création du compte Administrateur"
printf '  Définissez le premier compte de votre entreprise.\n'
if [[ -r /dev/tty ]]; then
  # Depuis curl | bash, stdin contient le script ; /dev/tty reste le clavier.
  php "$APP_DIR/scripts/setup-admin.php" < /dev/tty || fail "Compte Administrateur non créé. Reprenez avec : sudo php $APP_DIR/scripts/setup-admin.php"
  ok "Premier compte Administrateur créé."
  # Une fois tous les contrôles et la création du compte réussis,
  # supprimer uniquement les documents et sources SQL inutiles au runtime.
  run_quiet "Nettoyage des fichiers non nécessaires" bash "$APP_DIR/scripts/cleanup-install.sh"
else
  fail "Aucun terminal interactif disponible. Ouvrez la console de Debian et exécutez : sudo php $APP_DIR/scripts/setup-admin.php"
fi

printf '\n'
paint '1;32' '  ✓ INSTALLATION DE TICKETFLOW TERMINÉE'
printf '\n'
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Version      : %s\n' "$(cat "$APP_DIR/VERSION")"
printf '  Application  : %s/login.php\n' "$BASE_URL"
printf '  Journal      : %s\n' "$LOG_FILE"
printf '  Commande TFMC : sudo tfmc\n'
printf '  Configurez HTTPS avant toute exposition sur Internet.\n'
printf '  ─────────────────────────────────────────────────────────\n\n'

# TFMC démarre dans la même console une fois le compte créé.
if [[ -r /dev/tty ]]; then
  printf '\nOuverture de TicketFlow Management Console...\n'
  /usr/local/bin/tfmc < /dev/tty || warn "TFMC ne s’est pas ouvert. Vous pouvez utiliser : sudo tfmc"
fi
\\r\\n\\t ']/}" == "$INSTALLER_BUILD" ]]; then BRANCH="main"; fi
fi
ARCHIVE_URL="https://codeload.github.com/blueGameTV/TicketFlow/tar.gz/refs/heads/$BRANCH"

# Assistant TicketFlow v1.4.0 — journal technique séparé de l'écran utilisateur.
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
printf '  Installation de TicketFlow · Security Update v%s\n' "$INSTALLER_BUILD"
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Assistant de configuration pour Debian / Ubuntu\n'
printf '  Une installation existante ne sera jamais remplacée.\n'

say "Vérification de la machine"
[[ "$BRANCH" == "v1.4.0" ]] || fail "Seule la branche v1.4.0 est prise en charge."
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] || fail "Une installation existe déjà dans $APP_DIR. Utilisez update.sh."
command -v apt-get >/dev/null 2>&1 || fail "Debian ou Ubuntu avec apt-get est requis."
command -v systemctl >/dev/null 2>&1 || fail "Le système doit utiliser systemd."
[[ -f /etc/os-release ]] || fail "Distribution Linux non identifiée."
. /etc/os-release
case "$ID" in debian|ubuntu) ;; *) fail "Distribution non prise en charge : $ID." ;; esac
[[ ! -e /etc/apache2/sites-enabled/ticketflow.conf ]] || fail "Un site TicketFlow existe déjà."
for site in /etc/apache2/sites-enabled/*; do
  [[ -e "$site" ]] || continue
  case "$(basename "$site")" in
    000-default.conf) ;;
    *) fail "Site Apache détecté : $(basename "$site"). Installation arrêtée pour ne pas le modifier." ;;
  esac
done
ok "Machine compatible, aucun TicketFlow préexistant détecté."
if [[ -t 0 && -t 1 ]]; then
  printf "\n  L'assistant prépare automatiquement Apache, MariaDB et PHP.\n"
  read -r -p '  Démarrer l’installation ? [O/n] ' answer
  [[ "$answer" != 'n' && "$answer" != 'N' && "$answer" != 'non' ]] || { printf 'Installation annulée.\n'; exit 0; }
fi

say "Préparation des composants nécessaires"
run_quiet "Informations des paquets actualisées" apt-get update -qq
run_quiet "Composants système installés" apt-get install -y -qq \
  apache2 mariadb-server mariadb-client curl tar openssl ca-certificates \
  php php-cli libapache2-mod-php php-mysql php-mbstring php-xml php-zip php-curl
for cmd in php curl tar mysql openssl apache2ctl systemctl; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Composant manquant : $cmd."
done
if ! php -r 'if (PHP_VERSION_ID < 80400 || !extension_loaded("pdo_mysql") || !extension_loaded("mbstring") || !extension_loaded("sodium")) exit(1);' >>"$LOG_FILE" 2>&1; then
  fail "PHP 8.4+ indisponible sur ce système. Utilisez Debian 13 (Trixie) ou une distribution avec PHP 8.4 et les extensions pdo_mysql, mbstring et sodium."
fi
run_quiet "Serveur Apache démarré" systemctl enable --now apache2
run_quiet "Base MariaDB démarrée" systemctl enable --now mariadb
mysql --protocol=socket -uroot -N -B -e "SELECT 1" >>"$LOG_FILE" 2>&1 \
  || fail "Connexion administrative locale à MariaDB indisponible."
if [[ "$(mysql --protocol=socket -uroot -N -B -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='ticketflow'")" != "0" ]]; then
  fail "La base TicketFlow existe déjà ; aucune donnée existante ne sera remplacée."
fi
ok "Apache, MariaDB et PHP sont disponibles."

say "Téléchargement de TicketFlow"
# Téléchargement HTTPS d'une archive de branche (pas de client Git).
# Le nom de branche est explicite : un tag v1.4.0 peut aussi exister.
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] \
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
[[ "$(tr -d '[:space:]' < "$APP_DIR/VERSION")" == "1.4.0" ]] \
  || fail "La version téléchargée ne correspond pas à V1.4.0."
printf 'archive=github-codeload\nbranch=v1.4.0\n' > "$APP_DIR/.ticketflow-source"
chmod 600 "$APP_DIR/.ticketflow-source"
rm -rf -- "$TMP_DIR"
ok "TicketFlow v1.4.0 a été récupéré sans Git."

DB_PASSWORD="$(openssl rand -hex 24)"

SERVER_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
[[ -n "$SERVER_IP" ]] || SERVER_IP="127.0.0.1"
BASE_URL="http://$SERVER_IP"

say "Création de la base de données"
mysql --protocol=socket -uroot >>"$LOG_FILE" 2>&1 <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL

if ! mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='roles'" | grep -qx '1'; then
  mysql --protocol=socket -uroot "$DB_NAME" < "$APP_DIR/database/schema.sql" >>"$LOG_FILE" 2>&1
fi
# Le schéma initial ne contient pas encore la table de récupération ajoutée en v1.3.0
# La migration est idempotente (CREATE TABLE IF NOT EXISTS).
MIGRATION_FILE="$APP_DIR/database/migrations/v130_dev6_password_recovery.sql"
if [[ -s "$MIGRATION_FILE" ]]; then
  [[ -s "$MIGRATION_FILE" ]] || fail "Fichier de migration v1.3.1 absent ou vide : $MIGRATION_FILE"
  mysql --protocol=socket -uroot "$DB_NAME" < "$MIGRATION_FILE" >>"$LOG_FILE" 2>&1 \
    || fail "Impossible d'appliquer la migration v1.3.1."
  TABLE_PRESENT="$(mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='password_recovery_requests'")"
  [[ "$TABLE_PRESENT" == "1" ]] || fail "Table password_recovery_requests absente après migration."
  ok "Migration de récupération appliquée."
fi
ok "Base de données initialisée."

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

say "Activation des fonctionnalités de sécurité"
php "$APP_DIR/scripts/mfa-migrate.php" >>"$LOG_FILE" 2>&1 || fail "Création des tables TOTP impossible."
PRESENCE_SQL="$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql"
[[ -s "$PRESENCE_SQL" ]] || fail "Migration de présence manquante."
mysql --protocol=socket -uroot "$DB_NAME" < "$PRESENCE_SQL" >>"$LOG_FILE" 2>&1 || fail "Migration Ticket Presence impossible."
ok "Migrations MFA et Ticket Presence appliquées."

say "Configuration du serveur web"
PHP_VERSION_SHORT="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
PHP_TICKETFLOW_INI_CONTENT=$'upload_max_filesize = 10M\npost_max_size = 64M\nmax_file_uploads = 10\nmemory_limit = 256M\n'
for PHP_SAPI_DIR in apache2 cli; do
  PHP_CONF_DIR="/etc/php/${PHP_VERSION_SHORT}/${PHP_SAPI_DIR}/conf.d"
  if [[ -d "$PHP_CONF_DIR" ]]; then
    printf '%s' "$PHP_TICKETFLOW_INI_CONTENT" > "$PHP_CONF_DIR/99-ticketflow.ini"
  fi
done
ok "Limites PHP configurées pour TicketFlow."

printf "\n  Préparation d’Apache…\n"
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

a2enmod rewrite headers >>"$LOG_FILE" 2>&1
a2enconf ticketflow-servername >>"$LOG_FILE" 2>&1 || true
a2dissite 000-default >>"$LOG_FILE" 2>&1 || true
a2ensite "$APACHE_SITE" >>"$LOG_FILE" 2>&1
# Ne pas supprimer ni modifier /var/www/html ou les fichiers d'autres sites.
run_quiet "Configuration Apache vérifiée" apache2ctl configtest
run_quiet "Serveur web actualisé" systemctl restart apache2
ok "Apache pointe maintenant vers TicketFlow."

say "Activation des services automatiques"
cat > /etc/cron.d/ticketflow <<CRON
*/5 * * * * www-data /usr/bin/php ${APP_DIR}/scripts/cron/run.php >> ${APP_DIR}/storage/logs/cron.log 2>&1
CRON
chmod 644 /etc/cron.d/ticketflow
ok "Cron TicketFlow activé toutes les 5 minutes."

# Correction des droits créés lors de l'extraction de l'archive sous umask 077.
# Installation de la commande sudo tfmc. Ni la base ni les secrets ne sont remplacés.
run_quiet "Permissions web et console TFMC configurées" bash "$APP_DIR/scripts/repair-install.sh" --runtime-only

say "Contrôles de fonctionnement"
php "$APP_DIR/scripts/healthcheck.php" >>"$LOG_FILE" 2>&1 || fail "Healthcheck échoué : installation NON validée."
# Un HTTP 403 doit bloquer l'installation plutôt que passer inaperçu.
HTTP_STATUS="$(curl --silent --output /dev/null --max-time 10 --write-out '%{http_code}' "http://127.0.0.1/login.php" || true)"
case "$HTTP_STATUS" in
  200|302|303) ok "Page de connexion HTTP accessible." ;;
  *) fail "La page de connexion ne répond pas correctement (HTTP $HTTP_STATUS). Vérifiez la configuration Apache et les permissions dans le journal." ;;
esac


say "Création du compte Administrateur"
printf '  Définissez le premier compte de votre entreprise.\n'
if [[ -r /dev/tty ]]; then
  # Depuis curl | bash, stdin contient le script ; /dev/tty reste le clavier.
  php "$APP_DIR/scripts/setup-admin.php" < /dev/tty || fail "Compte Administrateur non créé. Reprenez avec : sudo php $APP_DIR/scripts/setup-admin.php"
  ok "Premier compte Administrateur créé."
  # Une fois tous les contrôles et la création du compte réussis,
  # supprimer uniquement les documents et sources SQL inutiles au runtime.
  run_quiet "Nettoyage des fichiers non nécessaires" bash "$APP_DIR/scripts/cleanup-install.sh"
else
  fail "Aucun terminal interactif disponible. Ouvrez la console de Debian et exécutez : sudo php $APP_DIR/scripts/setup-admin.php"
fi

printf '\n'
paint '1;32' '  ✓ INSTALLATION DE TICKETFLOW TERMINÉE'
printf '\n'
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Version      : %s\n' "$(cat "$APP_DIR/VERSION")"
printf '  Application  : %s/login.php\n' "$BASE_URL"
printf '  Journal      : %s\n' "$LOG_FILE"
printf '  Commande TFMC : sudo tfmc\n'
printf '  Configurez HTTPS avant toute exposition sur Internet.\n'
printf '  ─────────────────────────────────────────────────────────\n\n'

# TFMC démarre dans la même console une fois le compte créé.
if [[ -r /dev/tty ]]; then
  printf '\nOuverture de TicketFlow Management Console...\n'
  /usr/local/bin/tfmc < /dev/tty || warn "TFMC ne s’est pas ouvert. Vous pouvez utiliser : sudo tfmc"
fi
\\r\\n\\t ']/}" == '1.4.0' ]]; then
    _ticketflow_source_ref="main"
  fi
  _ticketflow_installer="$(curl --proto '=https' --tlsv1.2 -fsSL --retry 2 "https://raw.githubusercontent.com/blueGameTV/TicketFlow/${_ticketflow_source_ref}/install.sh")" || {
    printf '%s\n' 'Téléchargement de l’installateur impossible. Aucune modification du système.' >&2
    exit 1
  }
  exec sudo -- bash -c "$_ticketflow_installer"
fi

set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
ARCHIVE_URL="https://codeload.github.com/blueGameTV/TicketFlow/tar.gz/refs/heads/v1.4.0"
BRANCH="${TICKETFLOW_BRANCH:-v1.4.0}"
DB_NAME="ticketflow"
DB_USER="ticketflow_user"
APACHE_SITE="ticketflow.conf"
INSTALLER_BUILD="1.4.0"

# Assistant TicketFlow v1.4.0 — journal technique séparé de l'écran utilisateur.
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
printf '  Installation de TicketFlow · Security Update v%s\n' "$INSTALLER_BUILD"
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Assistant de configuration pour Debian / Ubuntu\n'
printf '  Une installation existante ne sera jamais remplacée.\n'

say "Vérification de la machine"
[[ "$BRANCH" == "v1.4.0" ]] || fail "Seule la branche v1.4.0 est prise en charge."
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] || fail "Une installation existe déjà dans $APP_DIR. Utilisez update.sh."
command -v apt-get >/dev/null 2>&1 || fail "Debian ou Ubuntu avec apt-get est requis."
command -v systemctl >/dev/null 2>&1 || fail "Le système doit utiliser systemd."
[[ -f /etc/os-release ]] || fail "Distribution Linux non identifiée."
. /etc/os-release
case "$ID" in debian|ubuntu) ;; *) fail "Distribution non prise en charge : $ID." ;; esac
[[ ! -e /etc/apache2/sites-enabled/ticketflow.conf ]] || fail "Un site TicketFlow existe déjà."
for site in /etc/apache2/sites-enabled/*; do
  [[ -e "$site" ]] || continue
  case "$(basename "$site")" in
    000-default.conf) ;;
    *) fail "Site Apache détecté : $(basename "$site"). Installation arrêtée pour ne pas le modifier." ;;
  esac
done
ok "Machine compatible, aucun TicketFlow préexistant détecté."
if [[ -t 0 && -t 1 ]]; then
  printf "\n  L'assistant prépare automatiquement Apache, MariaDB et PHP.\n"
  read -r -p '  Démarrer l’installation ? [O/n] ' answer
  [[ "$answer" != 'n' && "$answer" != 'N' && "$answer" != 'non' ]] || { printf 'Installation annulée.\n'; exit 0; }
fi

say "Préparation des composants nécessaires"
run_quiet "Informations des paquets actualisées" apt-get update -qq
run_quiet "Composants système installés" apt-get install -y -qq \
  apache2 mariadb-server mariadb-client curl tar openssl ca-certificates \
  php php-cli libapache2-mod-php php-mysql php-mbstring php-xml php-zip php-curl
for cmd in php curl tar mysql openssl apache2ctl systemctl; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Composant manquant : $cmd."
done
if ! php -r 'if (PHP_VERSION_ID < 80400 || !extension_loaded("pdo_mysql") || !extension_loaded("mbstring") || !extension_loaded("sodium")) exit(1);' >>"$LOG_FILE" 2>&1; then
  fail "PHP 8.4+ indisponible sur ce système. Utilisez Debian 13 (Trixie) ou une distribution avec PHP 8.4 et les extensions pdo_mysql, mbstring et sodium."
fi
run_quiet "Serveur Apache démarré" systemctl enable --now apache2
run_quiet "Base MariaDB démarrée" systemctl enable --now mariadb
mysql --protocol=socket -uroot -N -B -e "SELECT 1" >>"$LOG_FILE" 2>&1 \
  || fail "Connexion administrative locale à MariaDB indisponible."
if [[ "$(mysql --protocol=socket -uroot -N -B -e "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='ticketflow'")" != "0" ]]; then
  fail "La base TicketFlow existe déjà ; aucune donnée existante ne sera remplacée."
fi
ok "Apache, MariaDB et PHP sont disponibles."

say "Téléchargement de TicketFlow"
# Téléchargement HTTPS d'une archive de branche (pas de client Git).
# Le nom de branche est explicite : un tag v1.4.0 peut aussi exister.
[[ ! -e "$APP_DIR" || -z "$(ls -A "$APP_DIR" 2>/dev/null || true)" ]] \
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
[[ "$(tr -d '[:space:]' < "$APP_DIR/VERSION")" == "1.4.0" ]] \
  || fail "La version téléchargée ne correspond pas à V1.4.0."
printf 'archive=github-codeload\nbranch=v1.4.0\n' > "$APP_DIR/.ticketflow-source"
chmod 600 "$APP_DIR/.ticketflow-source"
rm -rf -- "$TMP_DIR"
ok "TicketFlow v1.4.0 a été récupéré sans Git."

DB_PASSWORD="$(openssl rand -hex 24)"

SERVER_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
[[ -n "$SERVER_IP" ]] || SERVER_IP="127.0.0.1"
BASE_URL="http://$SERVER_IP"

say "Création de la base de données"
mysql --protocol=socket -uroot >>"$LOG_FILE" 2>&1 <<SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
ALTER USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASSWORD}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL

if ! mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='roles'" | grep -qx '1'; then
  mysql --protocol=socket -uroot "$DB_NAME" < "$APP_DIR/database/schema.sql" >>"$LOG_FILE" 2>&1
fi
# Le schéma initial ne contient pas encore la table de récupération ajoutée en v1.3.0
# La migration est idempotente (CREATE TABLE IF NOT EXISTS).
MIGRATION_FILE="$APP_DIR/database/migrations/v130_dev6_password_recovery.sql"
if [[ -s "$MIGRATION_FILE" ]]; then
  [[ -s "$MIGRATION_FILE" ]] || fail "Fichier de migration v1.3.1 absent ou vide : $MIGRATION_FILE"
  mysql --protocol=socket -uroot "$DB_NAME" < "$MIGRATION_FILE" >>"$LOG_FILE" 2>&1 \
    || fail "Impossible d'appliquer la migration v1.3.1."
  TABLE_PRESENT="$(mysql -N -B --protocol=socket -uroot -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='${DB_NAME}' AND table_name='password_recovery_requests'")"
  [[ "$TABLE_PRESENT" == "1" ]] || fail "Table password_recovery_requests absente après migration."
  ok "Migration de récupération appliquée."
fi
ok "Base de données initialisée."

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

say "Activation des fonctionnalités de sécurité"
php "$APP_DIR/scripts/mfa-migrate.php" >>"$LOG_FILE" 2>&1 || fail "Création des tables TOTP impossible."
PRESENCE_SQL="$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql"
[[ -s "$PRESENCE_SQL" ]] || fail "Migration de présence manquante."
mysql --protocol=socket -uroot "$DB_NAME" < "$PRESENCE_SQL" >>"$LOG_FILE" 2>&1 || fail "Migration Ticket Presence impossible."
ok "Migrations MFA et Ticket Presence appliquées."

say "Configuration du serveur web"
PHP_VERSION_SHORT="$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')"
PHP_TICKETFLOW_INI_CONTENT=$'upload_max_filesize = 10M\npost_max_size = 64M\nmax_file_uploads = 10\nmemory_limit = 256M\n'
for PHP_SAPI_DIR in apache2 cli; do
  PHP_CONF_DIR="/etc/php/${PHP_VERSION_SHORT}/${PHP_SAPI_DIR}/conf.d"
  if [[ -d "$PHP_CONF_DIR" ]]; then
    printf '%s' "$PHP_TICKETFLOW_INI_CONTENT" > "$PHP_CONF_DIR/99-ticketflow.ini"
  fi
done
ok "Limites PHP configurées pour TicketFlow."

printf "\n  Préparation d’Apache…\n"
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

a2enmod rewrite headers >>"$LOG_FILE" 2>&1
a2enconf ticketflow-servername >>"$LOG_FILE" 2>&1 || true
a2dissite 000-default >>"$LOG_FILE" 2>&1 || true
a2ensite "$APACHE_SITE" >>"$LOG_FILE" 2>&1
# Ne pas supprimer ni modifier /var/www/html ou les fichiers d'autres sites.
run_quiet "Configuration Apache vérifiée" apache2ctl configtest
run_quiet "Serveur web actualisé" systemctl restart apache2
ok "Apache pointe maintenant vers TicketFlow."

say "Activation des services automatiques"
cat > /etc/cron.d/ticketflow <<CRON
*/5 * * * * www-data /usr/bin/php ${APP_DIR}/scripts/cron/run.php >> ${APP_DIR}/storage/logs/cron.log 2>&1
CRON
chmod 644 /etc/cron.d/ticketflow
ok "Cron TicketFlow activé toutes les 5 minutes."

# Correction des droits créés lors de l'extraction de l'archive sous umask 077.
# Installation de la commande sudo tfmc. Ni la base ni les secrets ne sont remplacés.
run_quiet "Permissions web et console TFMC configurées" bash "$APP_DIR/scripts/repair-install.sh" --runtime-only

say "Contrôles de fonctionnement"
php "$APP_DIR/scripts/healthcheck.php" >>"$LOG_FILE" 2>&1 || fail "Healthcheck échoué : installation NON validée."
# Un HTTP 403 doit bloquer l'installation plutôt que passer inaperçu.
HTTP_STATUS="$(curl --silent --output /dev/null --max-time 10 --write-out '%{http_code}' "http://127.0.0.1/login.php" || true)"
case "$HTTP_STATUS" in
  200|302|303) ok "Page de connexion HTTP accessible." ;;
  *) fail "La page de connexion ne répond pas correctement (HTTP $HTTP_STATUS). Vérifiez la configuration Apache et les permissions dans le journal." ;;
esac


say "Création du compte Administrateur"
printf '  Définissez le premier compte de votre entreprise.\n'
if [[ -r /dev/tty ]]; then
  # Depuis curl | bash, stdin contient le script ; /dev/tty reste le clavier.
  php "$APP_DIR/scripts/setup-admin.php" < /dev/tty || fail "Compte Administrateur non créé. Reprenez avec : sudo php $APP_DIR/scripts/setup-admin.php"
  ok "Premier compte Administrateur créé."
  # Une fois tous les contrôles et la création du compte réussis,
  # supprimer uniquement les documents et sources SQL inutiles au runtime.
  run_quiet "Nettoyage des fichiers non nécessaires" bash "$APP_DIR/scripts/cleanup-install.sh"
else
  fail "Aucun terminal interactif disponible. Ouvrez la console de Debian et exécutez : sudo php $APP_DIR/scripts/setup-admin.php"
fi

printf '\n'
paint '1;32' '  ✓ INSTALLATION DE TICKETFLOW TERMINÉE'
printf '\n'
printf '  ─────────────────────────────────────────────────────────\n'
printf '  Version      : %s\n' "$(cat "$APP_DIR/VERSION")"
printf '  Application  : %s/login.php\n' "$BASE_URL"
printf '  Journal      : %s\n' "$LOG_FILE"
printf '  Commande TFMC : sudo tfmc\n'
printf '  Configurez HTTPS avant toute exposition sur Internet.\n'
printf '  ─────────────────────────────────────────────────────────\n\n'

# TFMC démarre dans la même console une fois le compte créé.
if [[ -r /dev/tty ]]; then
  printf '\nOuverture de TicketFlow Management Console...\n'
  /usr/local/bin/tfmc < /dev/tty || warn "TFMC ne s’est pas ouvert. Vous pouvez utiliser : sudo tfmc"
fi
