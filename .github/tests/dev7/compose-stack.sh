#!/bin/bash
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || { echo "CI only"; exit 1; }
web="${1:?}"; db="${2:?}"
root="$PWD"
tmp="$(mktemp -d)"
cleanup() {
  result=$?
  for repo in "$root" "$tmp/restore"; do
    if [[ -f "$repo/.env" ]]; then
      (cd "$repo"
        if ((result)); then docker compose ps -a || true; docker compose logs --tail 60 || true; fi
        docker compose down -v --remove-orphans || true
      )
    fi
  done
  rm -rf "$tmp" "$root/.env" "$root/.ticketflow-secrets"
}
trap cleanup EXIT
export TF_HTTP_BIND=127.0.0.1
docker compose version
bash deploy/docker/setup.sh "$web" "$db" http://127.0.0.1:8080
if bash deploy/docker/setup.sh "$web" "$db" http://127.0.0.1:8080; then echo "Must refuse overwriting secrets"; exit 1; fi
docker compose config -q
# Compose files are nested, but build context and secrets must point to the original repository.
docker compose config --format json | python3 -c 'import json,os,sys; c=json.load(sys.stdin); root=os.getcwd(); assert c["services"]["app"]["build"]["context"]==root; assert c["secrets"]["ticketflow_mfa_key"]["file"]==root+"/.ticketflow-secrets/ticketflow_mfa_key"'
docker compose up -d --build --wait --wait-timeout 240
docker compose exec -T app php scripts/healthcheck.php
docker compose exec -T app sh -c 'test ! -e /var/www/ticketflow/tests && test ! -e /var/www/ticketflow/.github'
docker compose exec -T -e GITHUB_ACTIONS=true app php < .github/tests/dev6/fixtures.php
TF_DASHBOARD_BASE_URL=http://127.0.0.1:8080 bash .github/tests/dev3/dashboard-http.sh
[[ "$(docker compose exec -T app id -u)" == 33 ]]
[[ -z "$(docker inspect -f '{{range $p, $b := .NetworkSettings.Ports}}{{if $b}}{{$p}}{{end}}{{end}}' "$(docker compose ps -q db)")" ]]
if [[ "$web" == nginx ]]; then
  [[ -z "$(docker inspect -f '{{range $p, $b := .NetworkSettings.Ports}}{{if $b}}{{$p}}{{end}}{{end}}' "$(docker compose ps -q app)")" ]]
fi
if [[ "$db" == postgresql ]]; then
  [[ "$(docker compose exec -T db psql -U postgres -d ticketflow -At -c "SELECT rolsuper FROM pg_roles WHERE rolname='ticketflow_user'")" == f ]]
fi
docker compose exec -T app sh -c 'echo persistent > storage/uploads/dev7-test; sha256sum config/mfa.key'
key_sha="$(docker compose exec -T app sha256sum config/mfa.key | cut -d' ' -f1)"
docker compose stop
docker compose up -d --wait --force-recreate --wait-timeout 240
docker compose exec -T app grep -Fx persistent storage/uploads/dev7-test
TF_DASHBOARD_BASE_URL=http://127.0.0.1:8080 bash .github/tests/dev3/dashboard-http.sh
docker compose exec -T app php scripts/cron/run.php
bash deploy/docker/backup.sh "$tmp/backup"
# Fresh project, independent volumes and NEW DB secrets.
docker compose down
mkdir "$tmp/restore"
git archive HEAD | tar -xf - -C "$tmp/restore"
cd "$tmp/restore"
COMPOSE_PROJECT_NAME=ticketflow-restore TF_HTTP_PORT=8081 bash deploy/docker/setup.sh "$web" "$db" http://127.0.0.1:8081
bash deploy/docker/restore.sh "$tmp/backup" --confirm-empty
docker compose exec -T app php scripts/healthcheck.php
docker compose exec -T app grep -Fx persistent storage/uploads/dev7-test
[[ "$(docker compose exec -T app sha256sum config/mfa.key | cut -d' ' -f1)" == "$key_sha" ]]
TF_DASHBOARD_BASE_URL=http://127.0.0.1:8081 bash .github/tests/dev3/dashboard-http.sh
if bash deploy/docker/restore.sh "$tmp/backup" --confirm-empty; then echo "Must refuse restore over nonempty database"; exit 1; fi
echo "[OK] $web/$db: Compose, real dashboards, persistent volumes, backup and fresh restore."
