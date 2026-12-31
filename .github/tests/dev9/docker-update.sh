#!/usr/bin/env bash
set -Eeuo pipefail
[[ "${GITHUB_ACTIONS:-}" == true ]] || exit 1
web="$1"; db="$2"; root="$PWD"; target="$(git rev-parse HEAD)"
tmp="$(mktemp -d)"
cleanup(){
 rc=$?
 if [[ -d "$tmp/old" ]]; then
  (cd "$tmp/old"; if [[ -f .env ]]; then
    if ((rc)); then docker compose ps -a || true; docker compose logs --tail 60 || true; fi
    docker compose down -v --remove-orphans || true
  fi)
  git worktree remove --force "$tmp/old" || true
 fi
 rm -rf "$tmp"
}
trap cleanup EXIT
git worktree add --detach "$tmp/old" e1c490f5cb51fab49790e22b911775c87fcd6fbb
cd "$tmp/old"
TF_HTTP_BIND=127.0.0.1 bash deploy/docker/setup.sh "$web" "$db" http://127.0.0.1:8080
docker compose up -d --build --wait --wait-timeout 240
docker compose exec -T -e GITHUB_ACTIONS=true app php < "$root/.github/tests/dev6/fixtures.php"
docker compose exec -T -e GITHUB_ACTIONS=true app php < "$root/.github/tests/dev9/seed.php"
docker compose exec -T app sh -c 'echo persistent > storage/uploads/dev9-fixture'
cp -p .env "$tmp/env-before"
sha256sum .ticketflow-secrets/* > "$tmp/secret-check"
old_commit="$(git rev-parse HEAD)"
old_image="$(docker inspect --format '{{.Image}}' "$(docker compose ps -q app)")"
docker compose exec -T app php < "$root/.github/tests/dev9/snapshot.php" > "$tmp/before"
if [[ "$web" == apache2 && "$db" == mariadb ]]; then
  if TF_CI_FAIL_AFTER_COMPOSE_MOVE=1 bash "$root/deploy/docker/update.sh" --yes --ci-ref "$target"; then exit 1; fi
  [[ "$(git rev-parse HEAD)" == "$old_commit" ]]
  cmp "$tmp/env-before" .env
  [[ "$(docker inspect --format '{{.Image}}' "$(docker compose ps -q app)")" == "$old_image" ]]
fi
bash "$root/deploy/docker/update.sh" --yes --ci-ref "$target"
sed "s|^COMPOSE_FILE=.*$|COMPOSE_FILE=deploy/docker/compose.yaml:deploy/docker/compose.$web.yaml:deploy/docker/compose.$db.yaml|" "$tmp/env-before" > "$tmp/env-expected"
cmp "$tmp/env-expected" .env
sha256sum -c "$tmp/secret-check"
docker compose exec -T app php < "$root/.github/tests/dev9/snapshot.php" > "$tmp/after"
cmp "$tmp/before" "$tmp/after"
docker compose exec -T app grep -Fx persistent storage/uploads/dev9-fixture
docker compose exec -T app sh -c 'find storage/uploads/tickets -name dev9-fixture.txt -exec grep -Fx "DEV9 CI attachment" {} +'
docker compose exec -T -u 0:33 app tfmc status | tee "$tmp/status"
grep -F 'Déploiement : Docker Compose' "$tmp/status"
if [[ "$db" == postgresql ]]; then grep -F 'Moteur SQL : PostgreSQL' "$tmp/status"; else grep -F 'Moteur SQL : MariaDB' "$tmp/status"; fi
if [[ "$web" == nginx ]]; then grep -F 'Serveur web : Nginx / PHP-FPM' "$tmp/status"; else grep -F 'Serveur web : Apache2' "$tmp/status"; fi
printf '0\n' | NO_COLOR=1 TERM=dumb timeout 30 script -qec 'docker compose exec -e NO_COLOR=1 -e TERM=dumb -u 0:33 app tfmc' /dev/null > "$tmp/menu"
db_label=MariaDB; [[ "$db" != postgresql ]] || db_label=PostgreSQL
web_label=Apache2; [[ "$web" != nginx ]] || web_label='Nginx / PHP-FPM'
bash "$root/.github/tests/dev9/tfmc-menu.sh" "$tmp/menu" "$db_label" "$web_label"
docker compose exec -T -u 0:33 app tfmc doctor
docker compose exec -T -u 0:33 app tfmc users list | grep -q ciadmin
docker compose exec -T -u 0:33 app tfmc update status
docker compose exec -T -u 0:33 app tfmc logs
TF_DASHBOARD_BASE_URL=http://127.0.0.1:8080 bash "$root/.github/tests/dev3/dashboard-http.sh"
echo "[OK] Docker upgrade from prior stable layout, persistent state and TFMC."
