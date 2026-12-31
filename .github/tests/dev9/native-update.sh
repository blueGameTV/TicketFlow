#!/usr/bin/env bash
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "$(id -u)" == 0 ]] || exit 1
root="$PWD"; tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# Qualify real selected distro packages, web/SQL services and seeded application.
bash .github/tests/dev5/native-stack.sh
source_app=/var/www/ticketflow
php "$root/.github/tests/dev9/seed.php" "$source_app"
legacy="$tmp/legacy"
mkdir "$legacy"
chmod 755 "$tmp" "$legacy"
# Main's published V1.4.0 is Debian/Apache/MariaDB. The other cases use the final development code.
case "$TICKETFLOW_WEB_SERVER/$TICKETFLOW_DB_ENGINE" in
 apache2/mariadb) oldref=fa3a9a628a58ce844f199d0eba82e14005683dce;;
 nginx/mariadb) oldref=e1c490f5cb51fab49790e22b911775c87fcd6fbb;;
 *) oldref=8f110d809b5536d56cd0628159865501e6c6166a;;
esac
git -c safe.directory="$root" archive "$oldref" | tar -xf - -C "$legacy"
cp -a "$source_app/config/config.php" "$source_app/config/mfa.key" "$legacy/config/"
rm -rf "$legacy/storage"
cp -a "$source_app/storage" "$legacy/storage"
printf 'branch=v1.4.1\nweb=%s\n' "$TICKETFLOW_WEB_SERVER" > "$legacy/.ticketflow-source"
echo 'persistent attachment fixture' > "$legacy/storage/uploads/dev9-fixture"
old_version="$(cat "$legacy/VERSION")"
refresh=()
if [[ "$old_version" == "$(cat "$root/VERSION")" ]]; then refresh=(--refresh); fi
# CI data hashes through the current compatible Database class, not the old PHP driver.
before="$(php "$root/.github/tests/dev9/snapshot.php" "$source_app")"
config_sha="$(sha256sum "$legacy/config/config.php" | cut -d' ' -f1)"
key_sha="$(sha256sum "$legacy/config/mfa.key" | cut -d' ' -f1)"
git -c safe.directory="$root" archive --prefix=ticketflow/ HEAD | gzip > "$tmp/update.tar.gz"
export TICKETFLOW_DIR="$legacy" TICKETFLOW_BACKUP_DIR="$tmp/backups"
# Simulate failure AFTER replacement, require automated rollback.
if TF_CI_FAIL_AFTER_SWITCH=1 bash "$root/update.sh" --ci-offline --yes "${refresh[@]}" --archive "$tmp/update.tar.gz"; then exit 1; fi
[[ "$(cat "$legacy/VERSION")" == "$old_version" ]]
[[ "$(php "$root/.github/tests/dev9/snapshot.php" "$source_app")" == "$before" ]]
grep -Fx 'persistent attachment fixture' "$legacy/storage/uploads/dev9-fixture"
bash "$root/update.sh" --ci-offline --yes "${refresh[@]}" --archive "$tmp/update.tar.gz"
[[ "$(cat "$legacy/VERSION")" == "$(cat "$root/VERSION")" ]]
[[ ! -e "$legacy/.github" && ! -e "$legacy/tests" ]]
[[ "$(php "$root/.github/tests/dev9/snapshot.php" "$legacy")" == "$before" ]]
[[ "$(sha256sum "$legacy/config/config.php" | cut -d' ' -f1)" == "$config_sha" ]]
[[ "$(sha256sum "$legacy/config/mfa.key" | cut -d' ' -f1)" == "$key_sha" ]]
grep -Fx 'persistent attachment fixture' "$legacy/storage/uploads/dev9-fixture"
find "$legacy/storage/uploads/tickets" -name dev9-fixture.txt -exec grep -Fx "DEV9 CI attachment" {} +
for dir in "$tmp/backups/"*; do (cd "$dir"; sha256sum -c SHA256SUMS); done
php "$legacy/scripts/tfmc.php" status | tee "$tmp/status"
grep -F 'Déploiement : Natif' "$tmp/status"
if [[ "$TICKETFLOW_DB_ENGINE" == postgresql ]]; then grep -F 'Moteur SQL : PostgreSQL' "$tmp/status"; else grep -F 'Moteur SQL : MariaDB' "$tmp/status"; fi
if [[ "$TICKETFLOW_WEB_SERVER" == nginx ]]; then grep -F 'Serveur web : Nginx / PHP-FPM' "$tmp/status"; else grep -F 'Serveur web : Apache2' "$tmp/status"; fi
# A real pseudo-terminal exercises option 0 and the root Bash session function.
printf '#!/bin/sh\nexec php "%s/scripts/tfmc.php" "$@"\n' "$legacy" > /usr/local/bin/tfmc
chmod 755 /usr/local/bin/tfmc
printf '0\n' | NO_COLOR=1 TERM=dumb timeout 30 script -qec "bash --noprofile --norc -ic 'source \"$legacy/scripts/tfmc-session.sh\"; tfmc; echo SHELL_STILL_OPEN'" /dev/null > "$tmp/menu"
db_label=MariaDB; [[ "$TICKETFLOW_DB_ENGINE" != postgresql ]] || db_label=PostgreSQL
web_label=Apache2; [[ "$TICKETFLOW_WEB_SERVER" != nginx ]] || web_label='Nginx / PHP-FPM'
bash "$root/.github/tests/dev9/tfmc-menu.sh" "$tmp/menu" "$db_label" "$web_label"
php "$legacy/scripts/tfmc.php" doctor
php "$legacy/scripts/tfmc.php" users list | grep -q ciadmin
php "$legacy/scripts/tfmc.php" config show
php "$legacy/scripts/tfmc.php" logs
php "$legacy/scripts/tfmc.php" update status
(cd "$legacy"; GITHUB_ACTIONS=true bash "$root/.github/tests/dev3/dashboard-http.sh")
echo "[OK] Native upgrade $old_version, verified backup, rollback, preserved data, TFMC and authenticated dashboards."
