#!/usr/bin/env bash
# Real Nginx -> PHP-FPM smoke tests, in disposable CI only.
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
app="$(pwd)"
tmp="$(mktemp -d)"
chmod 755 "$tmp"
fpm_pid=""; nginx_pid=""
cleanup() {
  [[ -z "$nginx_pid" ]] || kill "$nginx_pid" 2>/dev/null || true
  [[ -z "$fpm_pid" ]] || kill "$fpm_pid" 2>/dev/null || true
  for log in "$tmp/fpm.log" "$tmp/nginx.log" /var/log/nginx/ticketflow-error.log; do
    [[ ! -f "$log" ]] || tail -n 40 "$log"
  done
  rm -rf "$tmp"
}
trap cleanup EXIT
chgrp www-data config config/config.php
chmod 750 config
chmod 640 config/config.php
chown -R www-data:www-data storage
chmod 755 "$app"
cat > "$tmp/fpm.conf" <<FPM
[global]
error_log = $tmp/fpm.log
daemonize = no
[www]
user = www-data
group = www-data
listen = $tmp/php.sock
listen.owner = www-data
listen.group = www-data
listen.mode = 0660
pm = static
pm.max_children = 2
php_admin_value[cgi.fix_pathinfo] = 0
php_admin_value[upload_max_filesize] = 10M
php_admin_value[post_max_size] = 64M
FPM
php-fpm -t -y "$tmp/fpm.conf"
php-fpm -F -y "$tmp/fpm.conf" &
fpm_pid=$!
for i in {1..50}; do [[ ! -S "$tmp/php.sock" ]] || break; sleep 0.1; done
[[ -S "$tmp/php.sock" ]]
bash deploy/nginx/render-config.sh "$app" localhost "$tmp/php.sock" 8082 > "$tmp/site.conf"
cat > "$tmp/nginx.conf" <<NGINX
user www-data;
pid $tmp/nginx.pid;
error_log $tmp/nginx.log;
events { worker_connections 128; }
http {
    include /etc/nginx/mime.types;
    include $tmp/site.conf;
}
NGINX
nginx -t -c "$tmp/nginx.conf"
nginx -c "$tmp/nginx.conf" -g 'daemon off;' &
nginx_pid=$!
base=http://127.0.0.1:8082
curl --retry 5 --retry-connrefused --retry-delay 1 -fsS "$base/login.php" -o "$tmp/login.html"
grep -q 'tf-login17-page' "$tmp/login.html"
curl -fsS "$base/assets/css/app.css" -o "$tmp/css"
[[ -s "$tmp/css" ]]
status() { curl --path-as-is -sS -o /dev/null -w '%{http_code}' "$base$1"; }
[[ "$(status /ticketflow)" == 302 ]]
[[ "$(status /dashboard.php)" == 302 ]]
[[ "$(status /mfa-settings.php)" == 302 ]]
[[ "$(status /attachment-download.php)" == 302 ]]
[[ "$(status /)" == 302 || "$(status /)" == 200 ]]
for route in /config/config.php /storage/uploads/secret /database/postgresql/schema.sql /src/bootstrap.php /.git/config /scripts/setup-admin.php /does-not-exist.php /login.php/extra /assets/does-not-exist.js; do
  [[ "$(status "$route")" == 404 ]] || { echo "Unexpected access: $route"; exit 1; }
done
# Upload limit is enforced before sending to PHP.
[[ "$(curl -sS -o /dev/null -w '%{http_code}' -X POST -H 'Content-Length: 68157440' -H 'Expect: 100-continue' --max-time 5 "$base/login.php")" == 413 ]]
TF_DASHBOARD_BASE_URL="$base" bash .github/tests/dev3/dashboard-http.sh
echo "[OK] Nginx/PHP-FPM routes, static assets, private paths, upload limit and Dashboard"
