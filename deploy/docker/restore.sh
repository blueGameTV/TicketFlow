#!/bin/bash
# Restore only to a newly prepared, EMPTY Compose project; never overwrite a live instance.
set -Eeuo pipefail
cd "$(dirname "$0")/../.."
[[ $# == 2 && "$2" == --confirm-empty ]] || { echo "Usage: bash deploy/docker/restore.sh SAUVEGARDE --confirm-empty" >&2; exit 1; }
[[ -f .env && -d .ticketflow-secrets ]] || { echo "Configuration Compose absente." >&2; exit 1; }
src="$(cd "$1" && pwd)"
# Only trusted local backups produced by backup.sh, with the same version/engine.
(cd "$src" && sha256sum -c SHA256SUMS)
[[ "$(cat "$src/version")" == "$(cat VERSION)" ]] || { echo "Versions différentes : migration non prise en charge." >&2; exit 1; }
expected="$(sed -n 's/^TF_DB_ENGINE=//p' .env)"
[[ "$expected" == "$(cat "$src/engine")" ]] || { echo "Moteur SQL différent : restauration refusée." >&2; exit 1; }
case "$expected" in mariadb|postgresql) ;; *) exit 1;; esac
trap 'echo "[ERREUR] Restauration interrompue ; ne pas relancer une instance partiellement restaurée." >&2' ERR
# Verify emptiness before stopping an existing application.
docker compose up -d --wait db
engine="$(docker compose exec -T db sh -c 'if command -v mariadb-dump >/dev/null; then echo mariadb; elif command -v pg_dump >/dev/null; then echo postgresql; else exit 1; fi')"
[[ "$engine" == "$expected" ]]
count_users() {
if [[ "$engine" == mariadb ]]; then
  count="$(docker compose exec -T db sh -c 'MYSQL_PWD="$(cat /run/secrets/ticketflow_db_admin)" exec mariadb -uroot -N -B ticketflow -e "SELECT COUNT(*) FROM users"')"
else
  count="$(docker compose exec -T db sh -c 'PGPASSWORD="$(cat /run/secrets/ticketflow_db_password)" exec psql -h 127.0.0.1 -U ticketflow_user -d ticketflow -At -c "SELECT COUNT(*) FROM users"')"
fi
printf '%s\n' "$count"
}
[[ "$(count_users)" == 0 ]] || { echo "Refus : des utilisateurs existent déjà. Aucun écrasement effectué." >&2; exit 1; }
docker compose stop
docker compose up -d --wait db
[[ "$(count_users)" == 0 ]] || { echo "Refus : la base n’est plus vide." >&2; exit 1; }
docker compose build app
docker compose run --rm --no-deps -T app sh -c 'test ! -e storage/installed.lock && test -z "$(find storage/uploads -type f -print -quit)"'
# Validate the MFA key before any write.
[[ "$(base64 -d < "$src/mfa.key" | wc -c)" -eq 32 ]]
if [[ "$engine" == mariadb ]]; then
  docker compose exec -T db sh -c 'MYSQL_PWD="$(cat /run/secrets/ticketflow_db_admin)" exec mariadb -uroot ticketflow' < "$src/database.sql"
else
  docker compose exec -T db sh -c 'PGPASSWORD="$(cat /run/secrets/ticketflow_db_password)" exec psql -h 127.0.0.1 -U ticketflow_user -d ticketflow -v ON_ERROR_STOP=1 --single-transaction' < "$src/database.sql"
fi
docker compose run --rm --no-deps -T app tar --no-same-owner -xzf - < "$src/storage.tar.gz"
# Change only the MFA key, not the new database credentials; keep the same inode.
chmod 600 .ticketflow-secrets/ticketflow_mfa_key
cat "$src/mfa.key" > .ticketflow-secrets/ticketflow_mfa_key
chmod 444 .ticketflow-secrets/ticketflow_mfa_key
docker compose up -d --build --force-recreate --wait
echo "[OK] Restauration terminée."
