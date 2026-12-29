#!/bin/bash
# Offline logical backup: application/worker stopped, database remains available.
set -Eeuo pipefail
cd "$(dirname "$0")/../.."
[[ $# == 1 ]] || { echo "Usage: bash deploy/docker/backup.sh CHEMIN_NOUVEAU" >&2; exit 1; }
[[ -f .env && -d .ticketflow-secrets ]] || { echo "Configuration Compose absente." >&2; exit 1; }
dest="$1"
umask 077
mkdir -p "$(dirname "$dest")"
mkdir -m 700 "$dest" || { echo "La destination ne doit pas déjà exister." >&2; exit 1; }
dest="$(cd "$dest" && pwd)"
trap 'echo "[ERREUR] Sauvegarde incomplète. Les services peuvent être arrêtés; inspectez avant de relancer." >&2' ERR
docker compose stop
docker compose up -d --wait db
engine="$(docker compose exec -T db sh -c 'if command -v mariadb-dump >/dev/null; then echo mariadb; elif command -v pg_dump >/dev/null; then echo postgresql; else exit 1; fi')"
case "$engine" in
  mariadb)
    docker compose exec -T db sh -c 'MYSQL_PWD="$(cat /run/secrets/ticketflow_db_admin)" exec mariadb-dump -uroot --single-transaction --add-drop-table --triggers ticketflow' > "$dest/database.sql"
    ;;
  postgresql)
    docker compose exec -T db sh -c 'PGPASSWORD="$(cat /run/secrets/ticketflow_db_password)" exec pg_dump -h 127.0.0.1 -U ticketflow_user -d ticketflow --clean --if-exists --no-owner --no-acl' > "$dest/database.sql"
    ;;
  *) exit 1;;
esac
docker compose run --rm --no-deps -T app tar --exclude='storage/sessions/*' --exclude='storage/cache/*' -czf - storage > "$dest/storage.tar.gz"
cp .ticketflow-secrets/ticketflow_mfa_key "$dest/mfa.key"
chmod 600 "$dest/mfa.key"
printf '%s\n' "$engine" > "$dest/engine"
cat VERSION > "$dest/version"
(cd "$dest" && sha256sum database.sql storage.tar.gz mfa.key engine version > SHA256SUMS)
docker compose up -d --wait
echo "[OK] Sauvegarde complète : $dest (données confidentielles, à conserver en lieu sûr)."
