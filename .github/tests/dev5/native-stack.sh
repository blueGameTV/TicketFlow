#!/usr/bin/env bash
# Qualification using the real distribution packages, not upstream PHP images.
# This deliberately runs inside a disposable CI container; no systemd host is claimed.
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "$(id -u)" == 0 ]] || exit 1
[[ "${TICKETFLOW_WEB_SERVER:-}" == apache2 || "${TICKETFLOW_WEB_SERVER:-}" == nginx ]] || exit 1
[[ "${TICKETFLOW_DB_ENGINE:-}" == mariadb || "${TICKETFLOW_DB_ENGINE:-}" == postgresql ]] || exit 1
export DEBIAN_FRONTEND=noninteractive
plan="$(bash install.sh --platform-info)"
printf '%s\n' "$plan"
series="$(sed -n 's/^php=//p' <<< "$plan")"
read -r -a packages <<< "$(sed -n 's/^packages=//p' <<< "$plan")"
[[ "$series" == "$TF_EXPECTED_PHP" ]]
apt-get update -qq
apt-get -s install "${packages[@]}" >/dev/null
apt-get install -y -qq "${packages[@]}"
php -v
[[ "$(php -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')" == "$series" ]]
dpkg-query -W "${packages[@]}"
find public src scripts templates config .github/tests/dev2 .github/tests/dev3 -name '*.php' ! -path '*/config/config.php' -print0 | xargs -0 -r -n1 php -l > /tmp/ticketflow-lint.log
php .github/tests/dev2/database-compatibility.php
root="$PWD"
app=/var/www/ticketflow
mkdir -p "$app"
# Qualify the application without copying the CI suite into the deployed directory.
tar --exclude='./.github' --exclude='./.git' --exclude='./tests' -cf - . | tar -xf - -C "$app"
[[ ! -e "$app/.github" && ! -e "$app/tests" ]]
cd "$app"
chmod 755 "$app"
mkdir -p storage/logs storage/uploads storage/cache storage/sessions
if [[ "$TICKETFLOW_DB_ENGINE" == postgresql ]]; then
  service postgresql start
  runuser -u postgres -- psql -X -d postgres -v ON_ERROR_STOP=1 <<'SQL'
CREATE ROLE ticketflow_dev3 LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD 'dev3-test-only';
CREATE DATABASE ticketflow_dev3 OWNER ticketflow_dev3;
REVOKE ALL ON DATABASE ticketflow_dev3 FROM PUBLIC;
SQL
  PGPASSWORD=dev3-test-only psql -X -h 127.0.0.1 -U ticketflow_dev3 -d ticketflow_dev3 -v ON_ERROR_STOP=1 -f database/postgresql/schema.sql
else
  service mariadb start
  mariadb --protocol=socket -uroot < database/schema.sql
  mariadb --protocol=socket -uroot <<'SQL'
CREATE USER 'ticketflow_test'@'localhost' IDENTIFIED BY 'dev2-test-only';
GRANT ALL PRIVILEGES ON ticketflow.* TO 'ticketflow_test'@'localhost';
SQL
  mariadb --protocol=socket -uroot ticketflow < database/migrations/v130_dev6_password_recovery.sql
  mariadb --protocol=socket -uroot ticketflow < database/migrations/v140_dev11_ticket_presence.sql
fi
TF_DEV5_LOCAL_DB=1 TF_TEST_APP_DIR="$app" php "$root/.github/tests/dev3/dashboard-fixtures.php" "$TICKETFLOW_DB_ENGINE"
if [[ "$TICKETFLOW_DB_ENGINE" == mariadb ]]; then php scripts/mfa-migrate.php; fi
php -r 'echo base64_encode(random_bytes(SODIUM_CRYPTO_SECRETBOX_KEYBYTES)), PHP_EOL;' > config/mfa.key
chgrp www-data config config/config.php config/mfa.key
chmod 750 config
chmod 640 config/config.php config/mfa.key
chown -R www-data:www-data storage
chmod 770 storage storage/logs storage/uploads storage/cache storage/sessions
printf 'upload_max_filesize = 10M\npost_max_size = 64M\n' > "/etc/php/$series/cli/conf.d/99-ticketflow.ini"
php scripts/healthcheck.php
web_pid=""; fpm_pid=""
stop_web() {
  if [[ -n "$web_pid" ]]; then kill -TERM "$web_pid" 2>/dev/null || true; wait "$web_pid" || true; web_pid=""; fi
  if [[ -n "$fpm_pid" ]]; then kill -TERM "$fpm_pid" 2>/dev/null || true; wait "$fpm_pid" || true; fpm_pid=""; fi
}
start_web() {
  if [[ "$TICKETFLOW_WEB_SERVER" == nginx ]]; then
    mkdir -p /run/php
    "php-fpm$series" -F -y "/etc/php/$series/fpm/php-fpm.conf" &
    fpm_pid=$!
    for i in {1..100}; do [[ ! -S "$socket" ]] || break; sleep 0.1; done
    [[ -S "$socket" ]] && kill -0 "$fpm_pid"
    nginx -g 'daemon off;' &
    web_pid=$!
  else
    # Source the distro variables and exec the server in the foreground so the
    # CI test shell owns/reaps its PID (containers have no systemd).
    ( set +u; export APACHE_CONFDIR=/etc/apache2; . /etc/apache2/envvars; set -u; mkdir -p "$APACHE_RUN_DIR" "$APACHE_LOCK_DIR" "$APACHE_LOG_DIR"; exec setsid apache2 -DFOREGROUND ) &
    web_pid=$!
  fi
}
if [[ "$TICKETFLOW_WEB_SERVER" == nginx ]]; then
  printf 'cgi.fix_pathinfo = 0\nupload_max_filesize = 10M\npost_max_size = 64M\n' > "/etc/php/$series/fpm/conf.d/99-ticketflow.ini"
  socket="/run/php/php$series-fpm.sock"
  bash deploy/nginx/render-config.sh "$app" localhost "$socket" 80 > /etc/nginx/sites-available/ticketflow.conf
  rm -f /etc/nginx/sites-enabled/default
  ln -s /etc/nginx/sites-available/ticketflow.conf /etc/nginx/sites-enabled/ticketflow.conf
  nginx -t
else
  printf 'upload_max_filesize = 10M\npost_max_size = 64M\n' > "/etc/php/$series/apache2/conf.d/99-ticketflow.ini"
  bash deploy/apache/render-config.sh "$app" localhost > /etc/apache2/sites-available/ticketflow.conf
  printf 'ServerName localhost\n' > /etc/apache2/conf-available/ticketflow-servername.conf
  a2enmod rewrite headers
  a2enconf ticketflow-servername
  a2dissite 000-default
  a2ensite ticketflow
  apache2ctl configtest
fi
base=http://127.0.0.1
cleanup() {
  stop_web
  for log in /var/log/nginx/ticketflow-error.log /var/log/apache2/ticketflow-error.log storage/logs/php-error.log; do
    [[ ! -f "$log" ]] || tail -n 40 "$log"
  done
}
trap cleanup EXIT
start_web
curl --retry 5 --retry-connrefused --retry-delay 1 -fsS "$base/login.php" -o /tmp/ticketflow-login.html
grep -q 'tf-login17-page' /tmp/ticketflow-login.html
curl -fsS "$base/assets/css/app.css" -o /tmp/ticketflow-css
[[ -s /tmp/ticketflow-css ]]
for route in /config/config.php /storage/uploads/secret /database/postgresql/schema.sql /src/bootstrap.php; do
  code="$(curl -sS -o /dev/null -w '%{http_code}' "$base$route")"
  [[ "$code" == 403 || "$code" == 404 ]] || { echo "Unexpected access $route: $code"; exit 1; }
done
TF_DASHBOARD_BASE_URL="$base" bash "$root/.github/tests/dev3/dashboard-http.sh"
# Stop and restart the actual distro web/FPM binaries, with child PIDs reaped.
stop_web
start_web
curl --retry 5 --retry-connrefused --retry-delay 1 -fsS "$base/login.php" -o /tmp/ticketflow-restart.html
grep -q 'tf-login17-page' /tmp/ticketflow-restart.html
echo "[OK] Native package stack and restart: $TICKETFLOW_WEB_SERVER / $TICKETFLOW_DB_ENGINE / PHP $series"
