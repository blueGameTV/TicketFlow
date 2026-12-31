#!/usr/bin/env bash
# Read-only package planning and actual early installer refusal checks.
# Run only in disposable CI containers as root.
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "$(id -u)" == 0 ]] || exit 1
version="$(cat VERSION)"
plan="$(bash install.sh --platform-info)"
echo "$plan"
grep -Fx "php=$TF_EXPECTED_PHP" <<< "$plan"
grep -Fx "web=$TICKETFLOW_WEB_SERVER" <<< "$plan"
grep -Fx "engine=$TICKETFLOW_DB_ENGINE" <<< "$plan"
packages="$(sed -n 's/^packages=//p' <<< "$plan")"
has() { [[ " $packages " == *" $1 "* ]]; }
if [[ "$TICKETFLOW_WEB_SERVER" == apache2 ]]; then
  has apache2; has "libapache2-mod-php$TF_EXPECTED_PHP"
  if has nginx || has "php$TF_EXPECTED_PHP-fpm"; then exit 1; fi
else
  has nginx; has "php$TF_EXPECTED_PHP-fpm"
  if has apache2 || has "libapache2-mod-php$TF_EXPECTED_PHP"; then exit 1; fi
fi
if [[ "$TICKETFLOW_DB_ENGINE" == mariadb ]]; then
  has mariadb-server; has "php$TF_EXPECTED_PHP-mysql"
  if has postgresql || has "php$TF_EXPECTED_PHP-pgsql"; then exit 1; fi
else
  has postgresql; has "php$TF_EXPECTED_PHP-pgsql"
  if has mariadb-server || has "php$TF_EXPECTED_PHP-mysql"; then exit 1; fi
fi
bash install.sh --source-info | grep -Fx "version=$version"
for bad in '--source-info extra' '--platform-info extra' '--bad-option'; do
  # The arguments are fixed test literals, not user input.
  read -r -a args <<< "$bad"
  if bash install.sh "${args[@]}"; then exit 1; fi
done
if TICKETFLOW_WEB_SERVER=docker bash install.sh --source-info; then exit 1; fi
if TICKETFLOW_DB_ENGINE=invalid bash install.sh --source-info; then exit 1; fi
if TICKETFLOW_BRANCH=main bash install.sh --source-info; then exit 1; fi
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/instance" "$tmp/target"
echo preserve > "$tmp/instance/marker"
ln -s "$tmp/target" "$tmp/link"
if TICKETFLOW_DIR="$tmp/instance" bash install.sh >"$tmp/refused" 2>&1; then exit 1; fi
grep -F 'Une installation existe déjà' "$tmp/refused"
grep -Fx preserve "$tmp/instance/marker"
if TICKETFLOW_DIR="$tmp/link" bash install.sh >"$tmp/refused" 2>&1; then exit 1; fi
grep -F 'lien symbolique' "$tmp/refused"
[[ -L "$tmp/link" && -z "$(ls -A "$tmp/target")" ]]
echo "[OK] Native independent package plan and installer preflight guards."
