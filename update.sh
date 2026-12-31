#!/usr/bin/env bash
# TicketFlow V1.4.1 stable - native upgrade; download this script from v1.4.1.
# Only complete, supported 1.4.0/1.4.1 installations. No cross-engine or destructive schema migration.
set -Eeuo pipefail
umask 077
APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
BACKUP_ROOT="${TICKETFLOW_BACKUP_DIR:-/var/backups/ticketflow}"
BRANCH=v1.4.1
TARGET=1.4.1
archive=""; yes=false; offline=false; backup_only=false; status=false; refresh=false
die(){ printf '[ERREUR] %s\n' "$*" >&2; exit 1; }
say(){ printf '[TicketFlow] %s\n' "$*"; }
while (($#)); do
  case "$1" in
    --status) status=true;;
    --backup-only) backup_only=true;;
    --refresh) refresh=true;;
    --yes) yes=true;;
    --archive) shift; [[ $# -gt 0 ]] || die "Archive manquante."; archive="$1";;
    --ci-offline) [[ "${GITHUB_ACTIONS:-}" == true ]] || die "CI uniquement."; offline=true;;
    --help) echo "Usage: bash update.sh [--status | --backup-only | --refresh] [--yes] [--archive ARCHIVE_DE_CONFIANCE]"; exit 0;;
    *) die "Argument inconnu.";;
  esac
  shift
done
[[ "$(id -u)" == 0 ]] || die "Session root requise."
[[ "$APP_DIR" =~ ^/[a-zA-Z0-9_./-]+$ && "$APP_DIR" != / && "$APP_DIR" != *..* && -d "$APP_DIR" && ! -L "$APP_DIR" ]] || die "Dossier applicatif invalide."
APP_DIR="$(realpath "$APP_DIR")"
[[ -f "$APP_DIR/VERSION" && -f "$APP_DIR/config/config.php" && ! -L "$APP_DIR/config/config.php" && -d "$APP_DIR/storage" && ! -L "$APP_DIR/storage" ]] || die "Installation native complète introuvable."
[[ ! -e /.dockerenv || "$offline" == true || "$status" == true ]] || die "Docker : utiliser deploy/docker/update.sh sur l’hôte."
old="$(tr -d '[:space:]' < "$APP_DIR/VERSION")"
[[ "$old" =~ ^1\.4\.0$|^1\.4\.1-dev\.[0-9]+$|^1\.4\.1$ ]] || die "Version source non prise en charge : $old."
. /etc/os-release
case "${ID:-}:${VERSION_ID:-}" in debian:13|ubuntu:24.04|ubuntu:26.04) ;; *) die "Système non pris en charge.";; esac
# Read local credentials without serializing them to logs or command-line arguments.
mapfile -d '' -t db < <(php -d display_errors=0 -r '
$c=require $argv[1];$d=$c["database"]??[];
$e=strtolower((string)($d["engine"]??"mariadb"));$e=match($e){"mysql","mariadb"=>"mariadb","pgsql","postgresql"=>"postgresql",default=>throw new RuntimeException("engine")};
foreach([$e,$d["host"]??"127.0.0.1",$d["port"]??($e==="mariadb"?3306:5432),$d["name"]??"",$d["user"]??"",$d["password"]??""] as $v) { if(!is_scalar($v)||str_contains((string)$v,"\0"))exit(1); echo $v,"\0"; }
' "$APP_DIR/config/config.php" 2>/dev/null)
[[ "${#db[@]}" == 6 ]] || die "Configuration SQL illisible."
engine="${db[0]}"; host="${db[1]}"; port="${db[2]}"; name="${db[3]}"; user="${db[4]}"; pass="${db[5]}"; unset db
[[ "$host" =~ ^[a-zA-Z0-9_.:-]+$ && "$port" =~ ^[0-9]+$ && "$name" =~ ^[a-zA-Z0-9_]+$ && "$user" =~ ^[a-zA-Z0-9_.-]+$ ]] || die "Paramètres SQL non pris en charge."
web="$(sed -n 's/^web=//p' "$APP_DIR/.ticketflow-source" 2>/dev/null | head -n1 || true)"
if [[ -z "$web" ]]; then
  if [[ -e /etc/nginx/sites-enabled/ticketflow.conf && -e /etc/apache2/sites-enabled/ticketflow.conf ]]; then die "Serveur web ambigu."; fi
  if [[ -e /etc/nginx/sites-enabled/ticketflow.conf ]]; then web=nginx; else web=apache2; fi
fi
[[ "$web" == apache2 || "$web" == nginx ]] || die "Serveur web inconnu."
printf 'Version : %s | Cible : %s | OS : %s %s | Web : %s | SQL : %s\n' "$old" "$TARGET" "$ID" "$VERSION_ID" "$web" "$engine"
"$status" && exit 0
if ! "$backup_only"; then
  if [[ "$old" == "$TARGET" ]]; then
    "$refresh" || die "Version identique : utilisez --refresh pour réappliquer explicitement cette version."
  else
    php -r 'exit(version_compare($argv[1],$argv[2],"<")?0:1);' "$old" "$TARGET" || die "Version supérieure : aucune rétrogradation."
  fi
fi
[[ -s "$APP_DIR/config/mfa.key" && ! -L "$APP_DIR/config/mfa.key" ]] || die "Clé MFA manquante ou symbolique : aucune mise à jour."
for cmd in php tar sha256sum flock curl pgrep; do command -v "$cmd" >/dev/null || die "Commande manquante : $cmd"; done
if [[ "$engine" == mariadb ]]; then
  dump="$(command -v mariadb-dump || command -v mysqldump)" || die "Client de sauvegarde MariaDB absent."
else
  dump="$(command -v pg_dump)" || die "Client de sauvegarde PostgreSQL absent."
fi
if ! "$offline"; then
  [[ -d /run/systemd/system ]] || die "systemd requis."
  systemctl is-active --quiet "$web" || die "Le serveur web doit être actif avant la mise à jour."
  if [[ "$web" == nginx ]]; then nginx -t >/dev/null 2>&1 || die "Nginx invalide."; else apache2ctl configtest >/dev/null 2>&1 || die "Apache invalide."; fi
fi
if ! "$yes"; then
  [[ -t 0 ]] || die "Confirmation interactive requise (ou --yes)."
  read -rp "Interruption temporaire du site, sauvegarde et contrôle. Taper OUI : " answer
  [[ "$answer" == OUI ]] || die "Annulé."
fi
mkdir -p "$BACKUP_ROOT"
BACKUP_ROOT="$(realpath "$BACKUP_ROOT")"
[[ "$BACKUP_ROOT" != "$APP_DIR" && "$BACKUP_ROOT" != "$APP_DIR/"* ]] || die "Sauvegarde à placer hors du dossier applicatif."
exec 9>/run/lock/ticketflow-native-update.lock
flock -n 9 || die "Une opération de maintenance est en cours."
backup="$(mktemp -d "$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-v$old.XXXXXX")"
work="$(mktemp -d "$(dirname "$APP_DIR")/.ticketflow-update.XXXXXX")"
stage="$work/new"; previous="$work/previous"
mkdir "$stage"
stopped=false; fpm_stopped=false; switched=false; cron_moved=false; success=false
fpm="php$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')-fpm"
cron=/etc/cron.d/ticketflow
finish(){
  rc=$?
  trap - EXIT INT TERM
  if ! "$success" && "$switched"; then
    say "Retour arrière : restauration du code et des fichiers originaux."
    if ! "$offline"; then systemctl stop "$web" || true; if "$fpm_stopped"; then systemctl stop "$fpm" || true; fi; fi
    if [[ -d "$previous" ]]; then
      if [[ -d "$APP_DIR" ]]; then mv "$APP_DIR" "$work/failed" || { echo "Retour arrière manuel : $previous" >&2; exit 1; }; fi
      mv "$previous" "$APP_DIR" || { echo "Retour arrière manuel : $previous" >&2; exit 1; }
    fi
  fi
  if "$cron_moved"; then mv "$work/cron" "$cron" || rc=1; fi
  if "$stopped" && ! "$offline"; then if "$fpm_stopped"; then systemctl start "$fpm" || rc=1; fi; systemctl start "$web" || rc=1; fi
  if [[ -d "$APP_DIR" && ! -d "$previous" ]] || "$success"; then rm -rf -- "$work"; fi
  if ((rc)); then echo "[ERREUR] Opération non terminée. Sauvegarde : $backup" >&2; fi
  exit "$rc"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
git_install=false
if ! "$backup_only"; then
  if [[ -d "$APP_DIR/.git" ]]; then
    git_install=true
    command -v git >/dev/null || die "Git requis."
    [[ -z "$(git -C "$APP_DIR" status --porcelain --untracked-files=normal)" ]] || die "Modifications Git locales : aucune modification effectuée."
    [[ -z "$archive" ]] || die "Pour Git, utiliser la branche distante officielle, pas --archive."
    git -C "$APP_DIR" fetch https://github.com/blueGameTV/TicketFlow.git "refs/heads/$BRANCH"
    target_commit="$(git -C "$APP_DIR" rev-parse FETCH_HEAD)"
    git -C "$APP_DIR" merge-base --is-ancestor HEAD "$target_commit" || die "Historique Git divergent."
    git -C "$APP_DIR" archive --prefix=ticketflow/ "$target_commit" > "$work/source.tar.gz"
  elif [[ -n "$archive" ]]; then
    cp -- "$archive" "$work/source.tar.gz"
  else
    curl --proto '=https' --tlsv1.2 -fsSL --retry 2 -o "$work/source.tar.gz" "https://codeload.github.com/blueGameTV/TicketFlow/tar.gz/refs/heads/$BRANCH"
  fi
  tar -tzf "$work/source.tar.gz" >/dev/null
  # Preserve tracked CI files for Git installations; omit them from production archives.
  exclude_ci=()
  if ! "$git_install"; then exclude_ci=(--exclude='*/.github' --exclude='*/tests'); fi
  tar --no-same-owner --no-same-permissions "${exclude_ci[@]}" -xzf "$work/source.tar.gz" --strip-components=1 -C "$stage"
  [[ "$(cat "$stage/VERSION")" == "$TARGET" && -f "$stage/scripts/healthcheck.php" && -f "$stage/scripts/route_check.php" && -f "$stage/scripts/tfmc.php" ]] || die "Archive/version cible inattendue."
  [[ ! -e "$stage/config/config.php" && ! -e "$stage/config/mfa.key" ]] || die "Archive contient des secrets."
  if "$git_install"; then
    cp -a "$APP_DIR/.git" "$stage/.git"
    git -C "$stage" update-ref "refs/heads/$BRANCH" "$target_commit"
    git -C "$stage" symbolic-ref HEAD "refs/heads/$BRANCH"
    git -C "$stage" reset --mixed "$target_commit" >/dev/null
  fi
fi
say "Arrêt temporaire des écritures TicketFlow."
if ! "$offline"; then
  stopped=true
  systemctl stop "$web"
  if [[ "$web" == nginx ]] && systemctl is-active --quiet "$fpm"; then fpm_stopped=true; systemctl stop "$fpm"; fi
  if [[ -f "$cron" ]]; then mv "$cron" "$work/cron"; cron_moved=true; fi
  for i in {1..60}; do
    if ! pgrep -f "^/usr/bin/php $APP_DIR/scripts/cron/run.php" >/dev/null; then break; fi
    sleep 1
  done
  if pgrep -f "^/usr/bin/php $APP_DIR/scripts/cron/run.php" >/dev/null; then die "Tâche TicketFlow encore active."; fi
fi
say "Sauvegarde privée SQL et fichiers."
tar -C "$APP_DIR" -czf "$backup/application.tar.gz" .
if [[ "$engine" == mariadb ]]; then
  MYSQL_PWD="$pass" "$dump" --single-transaction --add-drop-table --triggers -h "$host" -P "$port" -u "$user" "$name" > "$backup/database.sql" 2>"$backup/dump.log"
else
  PGPASSWORD="$pass" "$dump" --clean --if-exists --no-owner --no-acl -h "$host" -p "$port" -U "$user" "$name" > "$backup/database.sql" 2>"$backup/dump.log"
fi
unset pass
[[ -s "$backup/database.sql" ]]
tar -tzf "$backup/application.tar.gz" >/dev/null
printf '%s\n' "$old" > "$backup/version"
printf '%s\n' "$engine" > "$backup/engine"
(cd "$backup"; sha256sum application.tar.gz database.sql version engine > SHA256SUMS; sha256sum -c SHA256SUMS)
if "$backup_only"; then success=true; say "Sauvegarde : $backup"; exit 0; fi
# Candidate receives the existing config and all runtime state, never fresh credentials.
cp -a "$APP_DIR/config/config.php" "$APP_DIR/config/mfa.key" "$stage/config/"
rm -rf -- "$stage/storage"
cp -a "$APP_DIR/storage" "$stage/storage"
for part in public src templates lang scripts; do
  find "$stage/$part" -type d -exec chmod 755 {} +
  find "$stage/$part" -type f -exec chmod 644 {} +
done
chmod 755 "$stage"; chmod 755 "$stage/database" "$stage/docs" "$stage/deploy"
chmod 644 "$stage/VERSION" "$stage/CHANGELOG.md"
chown root:www-data "$stage/config" "$stage/config/config.php" "$stage/config/mfa.key"
chmod 750 "$stage/config"; chmod 640 "$stage/config/config.php" "$stage/config/mfa.key"
printf 'archive=github-codeload\nbranch=%s\nweb=%s\nos=%s\nos_version=%s\nphp=%s\n' "$BRANCH" "$web" "$ID" "$VERSION_ID" "$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')" > "$stage/.ticketflow-source"
# Versioned schema qualification: no DB changes are required for an already complete V1.4.0/1.4.1 schema.
php "$stage/scripts/healthcheck.php" > "$backup/preflight.log"
php "$stage/scripts/route_check.php" >> "$backup/preflight.log"
say "Basculement du code (base SQL inchangée)."
mv "$APP_DIR" "$previous"; switched=true
mv "$stage" "$APP_DIR"
if "$offline" && [[ "${TF_CI_FAIL_AFTER_SWITCH:-}" == 1 ]]; then die "Échec simulé CI après basculement."; fi
php "$APP_DIR/scripts/healthcheck.php" > "$backup/health.log"
php "$APP_DIR/scripts/route_check.php" >> "$backup/health.log"
if ! "$offline"; then
  if "$fpm_stopped"; then systemctl start "$fpm"; fi
  systemctl start "$web"
  # Probe the configured site over local HTTP, without printing its configuration/credentials.
  server="$(php -r '$c=require $argv[1];echo parse_url($c["app"]["base_url"]??"",PHP_URL_HOST)??"localhost";' "$APP_DIR/config/config.php")"
  [[ "$server" =~ ^[a-zA-Z0-9.-]+$ ]] || die "Nom de serveur invalide."
  curl -fsS --max-time 10 -H "Host: $server" http://127.0.0.1/login.php -o "$work/login.html"
  grep -q 'tf-login17-page' "$work/login.html"
fi
if ! "$offline"; then
  install -o root -g root -m 644 "$APP_DIR/scripts/tfmc-session.sh" /etc/profile.d/ticketflow-tfmc.sh
fi
success=true
say "TicketFlow $old → $TARGET ; sauvegarde : $backup"
