#!/usr/bin/env bash
# TicketFlow V1.4.0 — archive-based update (no Git required on target).
set -Eeuo pipefail
umask 077
APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
BACKUP_ROOT="${TICKETFLOW_BACKUP_DIR:-/var/backups/ticketflow}"
# Respecter la source d'installation : main en stable, v1.4.0 en recette.
SOURCE_BRANCH="$(sed -n 's/^branch=//p' "$APP_DIR/.ticketflow-source" 2>/dev/null | head -n 1)"
case "$SOURCE_BRANCH" in main|v1.4.0) ;; *) printf 'Source de mise à jour non reconnue.\n' >&2; exit 1 ;; esac
ARCHIVE_URL="https://codeload.github.com/blueGameTV/TicketFlow/tar.gz/refs/heads/$SOURCE_BRANCH"
[[ "$(id -u)" -eq 0 ]] || { printf 'Ouvrez une session administrateur du serveur pour mettre à jour TicketFlow.\n' >&2; exit 1; }
[[ -f "$APP_DIR/.ticketflow-source" && -f "$APP_DIR/config/config.php" ]] || { printf 'Installation par archive introuvable.\n' >&2; exit 1; }
# This historical updater is MariaDB-only. Never pass a PostgreSQL configuration to mysql tools.
php -r '$c=require $argv[1]; $engine=$c["database"]["engine"] ?? "mariadb"; exit(is_string($engine) && in_array(strtolower(trim($engine)), ["mariadb", "mysql"], true) ? 0 : 1);' "$APP_DIR/config/config.php" || { printf '%s\n' 'Moteur non pris en charge par cet updater historique (DEV9 requis).' >&2; exit 1; }
for cmd in php curl tar mysql mysqldump; do command -v "$cmd" >/dev/null || { printf 'Composant manquant : %s\n' "$cmd"; exit 1; }; done
say() { printf '\n[TicketFlow] %s\n' "$*"; }
die() { printf '\n[ERREUR] %s\n' "$*" >&2; exit 1; }
OLD_VERSION="$(tr -d '[:space:]' < "$APP_DIR/VERSION")"
BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-v$OLD_VERSION-archive"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
LOG="$BACKUP_DIR/update.log"
touch "$LOG"
chmod 600 "$LOG"
TMP_DIR="$(mktemp -d /tmp/ticketflow-update.XXXXXXXX)"
chmod 700 "$TMP_DIR"
trap 'rm -rf -- "$TMP_DIR"' EXIT

say "Vérification de la nouvelle version"
curl --proto '=https' --tlsv1.2 --fail --location --silent --show-error --retry 2 \
  --output "$TMP_DIR/source.tar.gz" "$ARCHIVE_URL" >>"$LOG" 2>&1 || die "Téléchargement impossible."
tar -tzf "$TMP_DIR/source.tar.gz" >>"$LOG" 2>&1 || die "Archive invalide."
mkdir -p "$TMP_DIR/new"
tar --no-same-owner --no-same-permissions -xzf "$TMP_DIR/source.tar.gz" \
    --strip-components=1 -C "$TMP_DIR/new" >>"$LOG" 2>&1 || die "Extraction impossible."
[[ -f "$TMP_DIR/new/VERSION" && -f "$TMP_DIR/new/scripts/mfa-migrate.php" \
   && -f "$TMP_DIR/new/database/migrations/v140_dev11_ticket_presence.sql" ]] || die "Archive incomplète."
NEW_VERSION="$(tr -d '[:space:]' < "$TMP_DIR/new/VERSION")"
[[ "$NEW_VERSION" == "1.4.0" ]] || die "Version inattendue dans l'archive."

mapfile -t DB_VALUES < <(php -r '
$c=require $argv[1]; $db=$c["database"]??[];
foreach (["host","port","name","user","password"] as $k) echo (string)($db[$k]??"").PHP_EOL;
' "$APP_DIR/config/config.php")
DB_HOST="${DB_VALUES[0]:-127.0.0.1}"
DB_PORT="${DB_VALUES[1]:-3306}"
DB_NAME="${DB_VALUES[2]:-ticketflow}"
DB_USER="${DB_VALUES[3]:-}"
DB_PASS="${DB_VALUES[4]:-}"
[[ -n "$DB_USER" && -n "$DB_NAME" ]] || die "Configuration SQL incomplète."

say "Sauvegarde des données et de l'application"
cp -a "$APP_DIR/config/config.php" "$BACKUP_DIR/config.php"
[[ ! -f "$APP_DIR/config/mfa.key" ]] || cp -a "$APP_DIR/config/mfa.key" "$BACKUP_DIR/mfa.key"
[[ ! -d "$APP_DIR/storage" ]] || tar -C "$APP_DIR" -czf "$BACKUP_DIR/storage.tar.gz" storage >>"$LOG" 2>&1
tar -C "$APP_DIR" --exclude='./config/config.php' --exclude='./config/mfa.key' \
  --exclude='./storage' --exclude='./.git' -czf "$BACKUP_DIR/application.tar.gz" . >>"$LOG" 2>&1 || die "Sauvegarde des fichiers impossible."
MYSQL_PWD="$DB_PASS" mysqldump --single-transaction --routines --triggers --events \
  -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" > "$BACKUP_DIR/database.sql" 2>>"$LOG" \
  || die "Sauvegarde SQL impossible."
chmod 600 "$BACKUP_DIR"/*.sql "$BACKUP_DIR"/*.gz "$BACKUP_DIR/config.php"
printf '%s\n' "$OLD_VERSION" > "$BACKUP_DIR/VERSION"

say "Installation des nouveaux fichiers"
# Never copy local configuration, MFA secret or runtime storage.
# Retain a complete copy of prior application code to allow manual rollback.
for dir in public src templates lang scripts database docs deploy; do
  if [[ -d "$TMP_DIR/new/$dir" ]]; then
    mkdir -p "$APP_DIR/$dir"
    cp -a "$TMP_DIR/new/$dir/." "$APP_DIR/$dir/" >>"$LOG" 2>&1 || die "Copie impossible : $dir."
  fi
done
if [[ -f "$TMP_DIR/new/config/config.example.php" ]]; then
  cp -a "$TMP_DIR/new/config/config.example.php" "$APP_DIR/config/config.example.php"
fi
for file in VERSION README.md SECURITY.md CHANGELOG.md CONTRIBUTING.md install.sh update.sh .gitignore; do
  [[ ! -f "$TMP_DIR/new/$file" ]] || cp -a "$TMP_DIR/new/$file" "$APP_DIR/$file" >>"$LOG" 2>&1 \
    || die "Copie impossible : $file."
done
# Les anciens CSS ont été fusionnés dans app.css en V1.4.0 FIX9.
# L'updater utilise cp -a : nettoyer les fichiers obsolètes qu'il ne supprime pas.
if [[ -s "$APP_DIR/public/assets/css/app.css" ]]; then
  for obsolete in enterprise-refresh.css fix8.css mfa-wave-fix5.css security-refresh.css ticket-presence.css; do
    rm -f -- "$APP_DIR/public/assets/css/$obsolete"
  done
fi
printf 'archive=github-codeload\nbranch=%s\n' "$SOURCE_BRANCH" > "$APP_DIR/.ticketflow-source"

# Restore web-readable source directories and TFMC command after replacing files.
[[ ! -f "$APP_DIR/scripts/repair-install.sh" ]] || bash "$APP_DIR/scripts/repair-install.sh" --runtime-only

say "Migrations et contrôles"
php "$APP_DIR/scripts/mfa-migrate.php" >>"$LOG" 2>&1 || die "Migration MFA en échec. Sauvegarde : $BACKUP_DIR"
MYSQL_PWD="$DB_PASS" mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" \
  < "$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql" >>"$LOG" 2>&1 \
  || die "Migration de présence en échec. Sauvegarde : $BACKUP_DIR"
[[ -s "$APP_DIR/config/mfa.key" ]] || die "Clé MFA manquante. Sauvegarde : $BACKUP_DIR"
chown -R www-data:www-data "$APP_DIR/storage"
chown root:www-data "$APP_DIR/config/config.php" "$APP_DIR/config/mfa.key"
chmod 640 "$APP_DIR/config/config.php" "$APP_DIR/config/mfa.key"
php "$APP_DIR/scripts/healthcheck.php" >>"$LOG" 2>&1 || die "Diagnostic en échec. Sauvegarde : $BACKUP_DIR"
php "$APP_DIR/scripts/route_check.php" >>"$LOG" 2>&1 || die "Routes invalides. Sauvegarde : $BACKUP_DIR"
if command -v apache2ctl >/dev/null; then apache2ctl configtest >>"$LOG" 2>&1 || die "Apache invalide."; fi
if command -v systemctl >/dev/null && systemctl is-active --quiet apache2; then
  systemctl reload apache2 >>"$LOG" 2>&1 || die "Recharge Apache impossible."
fi
# Nettoyage après sauvegarde, migrations et vérification de l'application.
# Les futures mises à jour redéploient les scripts SQL depuis leur archive.
if [[ -f "$APP_DIR/scripts/cleanup-install.sh" ]]; then
  bash "$APP_DIR/scripts/cleanup-install.sh" >>"$LOG" 2>&1 || die "Nettoyage non terminé : voir $LOG"
fi
printf '\n[OK] TicketFlow est à jour : %s\nSauvegarde : %s\nJournal : %s\n' "$NEW_VERSION" "$BACKUP_DIR" "$LOG"
