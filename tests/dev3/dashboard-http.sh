#!/usr/bin/env bash
# Real login and Dashboard rendering, with each role and populated data.
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || { echo "CI only"; exit 1; }
tmp="$(mktemp -d)"
base="${TF_DASHBOARD_BASE_URL:-http://127.0.0.1:8081}"
pid=""
if [[ -z "${TF_DASHBOARD_BASE_URL:-}" ]]; then
  php -S 127.0.0.1:8081 -t public > "$tmp/server.log" 2>&1 &
  pid=$!
fi
cleanup() {
  if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; fi
  if [[ -f "$tmp/server.log" ]]; then cat "$tmp/server.log"; fi
  if [[ -f storage/logs/php-error.log ]]; then tail -n 40 storage/logs/php-error.log; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
for role in ciadmin ciit cimanager ciemployee; do
  cookie="$tmp/$role.cookie"
  curl --retry 5 --retry-connrefused --retry-delay 1 -fsS -c "$cookie" "$base/login.php" -o "$tmp/login.html"
  csrf="$(sed -n 's/.*name="csrf_token" value="\([^"]*\)".*/\1/p' "$tmp/login.html" | head -n 1)"
  [[ -n "$csrf" ]]
  code="$(curl -sS -b "$cookie" -c "$cookie" -D "$tmp/headers" -o "$tmp/post.html" -w '%{http_code}' --data-urlencode "csrf_token=$csrf" --data-urlencode "identifier=$role" --data-urlencode 'password=CI-test-Password!42' "$base/login.php")"
  [[ "$code" == 302 || "$code" == 303 ]] || { echo "Login failed for $role: HTTP $code"; exit 1; }
  grep -qi '^Location: dashboard.php' "$tmp/headers"
  code="$(curl -sS -b "$cookie" -o "$tmp/dashboard.html" -w '%{http_code}' "$base/dashboard.php")"
  [[ "$code" == 200 ]] || { echo "Dashboard failed for $role: HTTP $code"; exit 1; }
  grep -q 'tf-dash-summary' "$tmp/dashboard.html"
  grep -q 'tf-dash-worklists' "$tmp/dashboard.html"
  case "$role" in
    ciadmin|ciit)
      grep -q 'CI Employee Dashboard Ticket' "$tmp/dashboard.html"
      grep -q 'CI Manager Dashboard Ticket' "$tmp/dashboard.html"
      ;;
    cimanager)
      grep -q 'CI Manager Dashboard Ticket' "$tmp/dashboard.html"
      if grep -q 'CI Employee Dashboard Ticket' "$tmp/dashboard.html"; then exit 1; fi
      ;;
    ciemployee)
      grep -q 'CI Employee Dashboard Ticket' "$tmp/dashboard.html"
      if grep -q 'CI Manager Dashboard Ticket' "$tmp/dashboard.html"; then exit 1; fi
      ;;
  esac
  echo "[OK] Authenticated Dashboard: $role"
done
