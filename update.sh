#!/usr/bin/env bash
set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
BACKUP_ROOT="${TICKETFLOW_BACKUP_DIR:-/var/backups/ticketflow}"
umask 077
BRANCH="${TICKETFLOW_BRANCH:-v1.4.0}"
UPDATER_BUILD="1.4.0"

say() { printf '\n\033[1;34m[TicketFlow]\033[0m %s\n' "$*"; }
ok()  { printf '\033[1;32m[OK]\033[0m %s\n' "$*"; }
warn(){ printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
fail(){ printf '\033[1;31m[ERREUR]\033[0m %s\n' "$*" >&2; exit 1; }

[[ ${EUID:-$(id -u)} -eq 0 ]] || fail "La mise à jour doit être exécutée avec sudo/root."
[[ "$BRANCH" == "v1.4.0" ]] || fail "La mise à jour V1.4.0 cible uniquement v1.4.0."
# Les installations depuis une archive disposent de leur propre mise à jour,
# sans Git. Les installations historiques Git conservent leur procédure.
if [[ ! -d "$APP_DIR/.git" && -f "$APP_DIR/.ticketflow-source" ]]; then
  [[ -f "$APP_DIR/scripts/update-archive.sh" ]] || fail "Gestionnaire d’archives manquant."
  exec bash "$APP_DIR/scripts/update-archive.sh"
fi
[[ -d "$APP_DIR/.git" ]] || fail "$APP_DIR n'est pas une installation Git de TicketFlow."
[[ -f "$APP_DIR/config/config.php" ]] || fail "config/config.php est introuvable."
[[ -f "$APP_DIR/VERSION" ]] || fail "Le fichier VERSION est introuvable."
# This historical updater is MariaDB-only. Never pass a PostgreSQL configuration to mysql tools.
php -r '$c=require $argv[1]; $engine=$c["database"]["engine"] ?? "mariadb"; exit(is_string($engine) && in_array(strtolower(trim($engine)), ["mariadb", "mysql"], true) ? 0 : 1);' "$APP_DIR/config/config.php" || { printf '%s\n' 'Moteur non pris en charge par cet updater historique (DEV9 requis).' >&2; exit 1; }

for cmd in git php mysql mysqldump tar; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Commande requise absente : $cmd"
done

OLD_VERSION="$(tr -d '[:space:]' < "$APP_DIR/VERSION")"
OLD_COMMIT="$(git -C "$APP_DIR" rev-parse HEAD)"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$BACKUP_ROOT/$TIMESTAMP-v$OLD_VERSION"

say "Préparation de la mise à jour"
printf 'Updater            : %s\n' "$UPDATER_BUILD"
printf 'Version installée : %s\n' "$OLD_VERSION"
printf 'Branche cible      : %s\n' "$BRANCH"

# Les permissions runtime peuvent modifier le bit exécutable des placeholders.
git -C "$APP_DIR" config core.fileMode false

SAFE_RUNTIME_PLACEHOLDERS=(
  "storage/cache/.gitkeep"
  "storage/logs/.gitkeep"
  "storage/sessions/.gitkeep"
  "storage/uploads/.gitkeep"
  "storage/uploads/avatars/.gitkeep"
)
for placeholder in "${SAFE_RUNTIME_PLACEHOLDERS[@]}"; do
  if git -C "$APP_DIR" ls-files --error-unmatch "$placeholder" >/dev/null 2>&1; then
    if ! git -C "$APP_DIR" diff --quiet -- "$placeholder" || ! git -C "$APP_DIR" diff --cached --quiet -- "$placeholder"; then
      warn "Réparation automatique du placeholder runtime : $placeholder"
      git -C "$APP_DIR" checkout -- "$placeholder"
    fi
  fi
done

TRACKED_CHANGES="$(git -C "$APP_DIR" status --porcelain --untracked-files=no)"
if [[ -n "$TRACKED_CHANGES" ]]; then
  printf '%s\n' "$TRACKED_CHANGES"
  fail "Des fichiers applicatifs suivis ont été modifiés localement. La mise à jour est arrêtée pour éviter d'écraser vos personnalisations."
fi

mkdir -p "$BACKUP_DIR"

say "Sauvegarde avant mise à jour"
cp -a "$APP_DIR/config/config.php" "$BACKUP_DIR/config.php"
if [[ -s "$APP_DIR/config/mfa.key" ]]; then
  cp -a "$APP_DIR/config/mfa.key" "$BACKUP_DIR/mfa.key"
  chmod 600 "$BACKUP_DIR/mfa.key"
fi
if [[ -d "$APP_DIR/storage" ]]; then
  tar -C "$APP_DIR" -czf "$BACKUP_DIR/storage.tar.gz" storage
  chmod 600 "$BACKUP_DIR/storage.tar.gz"
fi
printf '%s\n' "$OLD_VERSION" > "$BACKUP_DIR/VERSION"
printf '%s\n' "$OLD_COMMIT" > "$BACKUP_DIR/git-commit.txt"

if [[ -d "$APP_DIR/storage/uploads" ]]; then
  tar -C "$APP_DIR/storage" -czf "$BACKUP_DIR/uploads.tar.gz" uploads
  chmod 600 "$BACKUP_DIR/uploads.tar.gz"
fi

mapfile -t DB_VALUES < <(php -r '
$c = require $argv[1];
$db = $c["database"] ?? [];
foreach (["host","port","name","user","password"] as $key) {
    echo (string)($db[$key] ?? "") . PHP_EOL;
}
' "$APP_DIR/config/config.php")

DB_HOST="${DB_VALUES[0]:-127.0.0.1}"
DB_PORT="${DB_VALUES[1]:-3306}"
DB_NAME="${DB_VALUES[2]:-ticketflow}"
DB_USER="${DB_VALUES[3]:-}"
DB_PASS="${DB_VALUES[4]:-}"
[[ -n "$DB_USER" && -n "$DB_NAME" ]] || fail "Configuration MariaDB incomplète."

MYSQL_PWD="$DB_PASS" mysqldump \
  --single-transaction \
  --routines \
  --triggers \
  --events \
  -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" \
  > "$BACKUP_DIR/database.sql"

chmod 600 "$BACKUP_DIR/config.php" "$BACKUP_DIR/database.sql"
ok "Sauvegarde créée : $BACKUP_DIR"

say "Récupération de la branche ($BRANCH)"
# Références explicites : il peut exister un tag v1.4.0 et une branche v1.4.0.
git -C "$APP_DIR" fetch origin "refs/heads/$BRANCH:refs/remotes/origin/$BRANCH"
CURRENT_BRANCH="$(git -C "$APP_DIR" symbolic-ref --quiet --short HEAD || true)"
if [[ "$CURRENT_BRANCH" != "$BRANCH" ]]; then
  if git -C "$APP_DIR" show-ref --verify --quiet "refs/heads/$BRANCH"; then
    git -C "$APP_DIR" switch "$BRANCH"
  else
    git -C "$APP_DIR" switch -c "$BRANCH" --track "origin/$BRANCH"
  fi
fi
git -C "$APP_DIR" merge --ff-only "refs/remotes/origin/$BRANCH"

NEW_VERSION="$(tr -d '[:space:]' < "$APP_DIR/VERSION")"
ok "Code mis à jour : v$OLD_VERSION → v$NEW_VERSION"

needs_migration() {
  local target="$1"
  php -r '
$old=$argv[1]; $new=$argv[2]; $target=$argv[3];
echo (version_compare($old,$target,"<") && version_compare($new,$target,">=")) ? "1" : "0";
' "$OLD_VERSION" "$NEW_VERSION" "$target"
}

if [[ "$(needs_migration '1.1.0')" == "1" ]]; then
  say "Migration base de données vers v1.1.0"
  php "$APP_DIR/scripts/upgrade_v110.php"
fi

if [[ "$(needs_migration '1.2.0')" == "1" ]]; then
  say "Migration base de données vers v1.2.0"
  php "$APP_DIR/scripts/upgrade_v120.php"
fi

# Migration v1.3.1 : demandes de récupération de mot de passe avec code Support IT.
# CREATE TABLE IF NOT EXISTS permet de relancer cette migration sans effacer les demandes.
if [[ "$(needs_migration '1.3.0')" == "1" ]]; then
  say "Migration base de données vers v1.3.1 (récupération de mot de passe)"
  MIGRATION_FILE="$APP_DIR/database/migrations/v130_dev6_password_recovery.sql"
  [[ -f "$MIGRATION_FILE" ]] || fail "Migration v1.3.1 introuvable : $MIGRATION_FILE"
  php -r '
$config = require $argv[1];
$db = $config["database"] ?? [];
require_once dirname($argv[1], 2)."/src/Database/Database.php";
$pdo = (new \App\Database\Database($db))->pdo();
$sql = file_get_contents($argv[2]);
if ($sql === false || trim($sql) === "") {
    throw new RuntimeException("Fichier de migration v1.3.1 vide ou illisible.");
}
$pdo->exec($sql);
' "$APP_DIR/config/config.php" "$MIGRATION_FILE" || fail "Échec migration SQL v1.3.1. Consultez la sauvegarde : $BACKUP_DIR"
  ok "Migration v1.3.1 appliquée."
fi

# Migrations additives V1.4.0. Les scripts ne réinitialisent aucun compte.
if [[ -f "$APP_DIR/scripts/mfa-migrate.php" ]]; then
  php "$APP_DIR/scripts/mfa-migrate.php" || fail "Migration MFA échouée. Sauvegarde : $BACKUP_DIR"
fi
PRESENCE_SQL="$APP_DIR/database/migrations/v140_dev11_ticket_presence.sql"
if [[ -s "$PRESENCE_SQL" ]]; then
  MYSQL_PWD="$DB_PASS" mysql -h "$DB_HOST" -P "$DB_PORT" -u "$DB_USER" "$DB_NAME" < "$PRESENCE_SQL" \
    || fail "Migration présence échouée. Sauvegarde : $BACKUP_DIR"
fi
if [[ ! -s "$APP_DIR/config/mfa.key" ]]; then
  # Nouvelle installation du MFA uniquement ; ne jamais remplacer une clé existante.
  umask 077
  php -r 'echo base64_encode(random_bytes(SODIUM_CRYPTO_SECRETBOX_KEYBYTES)), PHP_EOL;' > "$APP_DIR/config/mfa.key"
fi

say "Permissions"
mkdir -p "$APP_DIR/storage/logs" "$APP_DIR/storage/uploads" "$APP_DIR/storage/uploads/avatars" "$APP_DIR/storage/cache" "$APP_DIR/storage/sessions"
chown -R www-data:www-data "$APP_DIR/storage"
find "$APP_DIR/storage" -type d -exec chmod 770 {} +
find "$APP_DIR/storage" -type f -exec chmod 660 {} +
chown root:www-data "$APP_DIR/config/config.php"
chmod 640 "$APP_DIR/config/config.php"
if [[ -s "$APP_DIR/config/mfa.key" ]]; then
  chown root:www-data "$APP_DIR/config/mfa.key"
  chmod 640 "$APP_DIR/config/mfa.key"
fi
ok "Permissions vérifiées."

say "Contrôles après mise à jour"
php "$APP_DIR/scripts/healthcheck.php"
php "$APP_DIR/scripts/route_check.php"

if command -v apache2ctl >/dev/null 2>&1; then
  apache2ctl configtest
fi
if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet apache2; then
  systemctl reload apache2
fi

printf '\n\033[1;32m============================================================\033[0m\n'
printf '\033[1;32m TicketFlow a été mis à jour avec succès vers v%s.\033[0m\n' "$NEW_VERSION"
printf '\033[1;32m============================================================\033[0m\n'
printf 'Sauvegarde de sécurité : %s\n' "$BACKUP_DIR"
printf 'Configuration, comptes, tickets, base de données et pièces jointes ont été conservés.\n'
