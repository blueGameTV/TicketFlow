#!/usr/bin/env bash
# Disposable GitHub Actions runner only. Never run on an existing installation.
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || { echo "CI only"; exit 1; }
web="${1:?apache or nginx}"
db="${2:?mariadb or postgresql}"
[[ "$web" == apache || "$web" == nginx ]]
[[ "$db" == mariadb || "$db" == postgresql ]]
tmp="$(mktemp -d)"
cleanup() {
  result=$?
  if ((result)); then
    for name in tf-app tf-nginx tf-db; do docker logs --tail 60 "$name" 2>&1 || true; docker inspect -f '{{json .State.Health}}' "$name" 2>/dev/null || true; done
    docker exec tf-app tail -n 40 storage/logs/php-error.log 2>/dev/null || true
    docker exec tf-app tail -n 40 /var/log/apache2/ticketflow-error.log 2>/dev/null || true
  fi
  docker rm -f tf-nginx tf-app tf-db >/dev/null 2>&1 || true
  docker network rm tf-dev6 >/dev/null 2>&1 || true
  docker volume rm tf-dev6-storage >/dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT
mkdir "$tmp/secrets"
chmod 755 "$tmp/secrets"
pw="$(openssl rand -hex 24)"
rootpw="$(openssl rand -hex 24)"
printf '%s\n' "$pw" > "$tmp/secrets/ticketflow_db_password"
openssl rand -base64 32 > "$tmp/secrets/ticketflow_mfa_key"
chmod 444 "$tmp/secrets/"*
docker network create tf-dev6
docker volume create tf-dev6-storage
if [[ "$web" == apache ]]; then
  docker build --target apache -t ticketflow:test-apache .
else
  docker build --target fpm -t ticketflow:test-fpm .
  docker build --target nginx -t ticketflow:test-nginx .
fi
wait_for() {
  for i in {1..60}; do if "$@"; then return 0; fi; sleep 2; done
  echo "Timed out: $1"; return 1
}
if [[ "$db" == mariadb ]]; then
  docker run -d --name tf-db --network tf-dev6 --network-alias db -e MARIADB_DATABASE=ticketflow -e MARIADB_USER=ticketflow_user -e MARIADB_PASSWORD="$pw" -e MARIADB_ROOT_PASSWORD="$rootpw" mariadb:11.4
  wait_for docker exec tf-db healthcheck.sh --connect --innodb_initialized
  docker exec -e MYSQL_PWD="$rootpw" -i tf-db mariadb -uroot < database/schema.sql
  for migration in v130_dev6_password_recovery v140_dev11_ticket_presence; do
    docker exec -e MYSQL_PWD="$rootpw" -i tf-db mariadb -uroot ticketflow < "database/migrations/$migration.sql"
  done
else
  docker run -d --name tf-db --network tf-dev6 --network-alias db -e POSTGRES_PASSWORD="$rootpw" postgres:16
  wait_for docker exec tf-db pg_isready -h 127.0.0.1 -U postgres
  docker exec -i tf-db psql -U postgres -d postgres -v ON_ERROR_STOP=1 <<SQL
CREATE ROLE ticketflow_user LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD '$pw';
CREATE DATABASE ticketflow OWNER ticketflow_user;
REVOKE ALL ON DATABASE ticketflow FROM PUBLIC;
SQL
  docker exec -e PGPASSWORD="$pw" -i tf-db psql -h 127.0.0.1 -U ticketflow_user -d ticketflow -v ON_ERROR_STOP=1 < database/postgresql/schema.sql
fi
secure=(--cap-drop ALL --security-opt no-new-privileges --health-interval 2s --health-start-period 0s --health-retries 15)
common=(--network tf-dev6 --network-alias app --name tf-app "${secure[@]}" --mount type=volume,source=tf-dev6-storage,target=/var/www/ticketflow/storage --mount "type=bind,source=$tmp/secrets,target=/run/secrets,readonly" -e TF_DB_ENGINE="$db" -e TF_BASE_URL=http://127.0.0.1:8080)
if [[ "$web" == apache ]]; then
  docker run -d "${common[@]}" -p 127.0.0.1:8080:8080 ticketflow:test-apache
else
  docker run -d "${common[@]}" ticketflow:test-fpm
  docker run -d --name tf-nginx --network tf-dev6 "${secure[@]}" -p 127.0.0.1:8080:8080 ticketflow:test-nginx
fi
if [[ "$db" == mariadb ]]; then
  wait_for docker exec tf-app php scripts/mfa-migrate.php
fi
docker exec -e GITHUB_ACTIONS=true -i tf-app php < .github/tests/dev6/fixtures.php
docker exec tf-app php scripts/healthcheck.php
healthy() { [[ "$(docker inspect -f '{{.State.Health.Status}}' "$1")" == healthy ]]; }
wait_for healthy tf-app
if [[ "$web" == nginx ]]; then wait_for healthy tf-nginx; [[ "$(docker exec tf-nginx id -u)" == 33 ]]; fi
[[ "$(docker exec tf-app id -u)" == 33 ]]
docker exec tf-app sh -c 'test ! -w public/login.php && test ! -w config/config.php && test -w storage/uploads && test -r config/mfa.key'
TF_DASHBOARD_BASE_URL=http://127.0.0.1:8080 bash .github/tests/dev3/dashboard-http.sh
curl -fsS http://127.0.0.1:8080/assets/css/app.css -o /dev/null
for path in config/config.php config/mfa.key database/schema.sql storage/logs/php-error.log scripts/setup-admin.php .env; do
  code="$(curl -sS -o /dev/null -w '%{http_code}' "http://127.0.0.1:8080/$path")"
  [[ "$code" == 403 || "$code" == 404 ]]
done
docker exec tf-app sh -c 'echo persistent > storage/uploads/dev6-ci-test'
docker restart tf-app
wait_for healthy tf-app
docker exec tf-app grep -Fx persistent storage/uploads/dev6-ci-test
if [[ "$web" == nginx ]]; then wait_for healthy tf-nginx; fi
echo "[OK] Docker $web / $db — health, dashboards, permissions, persistence."
