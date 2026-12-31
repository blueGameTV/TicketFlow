#!/usr/bin/env bash
# Execute from the existing Compose clone, on the host. No Docker socket in app/TFMC.
set -Eeuo pipefail
umask 077
die(){ echo "[ERREUR] $*" >&2; exit 1; }
target_version=1.4.1
yes=false; local_ref=""
while (($#)); do
 case "$1" in
  --yes) yes=true;;
  --ci-ref) shift; [[ "${GITHUB_ACTIONS:-}" == true && $# -gt 0 ]] || die "CI uniquement."; local_ref="$1";;
  --help) echo "Dans le clone TicketFlow Docker : bash update.sh [--yes]"; exit 0;;
  *) die "Argument inconnu.";;
 esac
 shift
done
cd "$(git rev-parse --show-toplevel)" || die "Clone Git TicketFlow requis."
[[ -f .env && -d .ticketflow-secrets && -f VERSION ]] || die "Instance Compose existante requise."
[[ -z "$(git status --porcelain --untracked-files=normal)" ]] || die "Modifications locales : aucune modification effectuée."
old="$(cat VERSION)"; old_commit="$(git rev-parse HEAD)"
[[ "$old" =~ ^1\.4\.1(-dev\.[0-9]+)?$ ]] || die "Version Docker source non prise en charge."
if [[ -n "$local_ref" ]]; then
 target="$(git rev-parse "$local_ref^{commit}")"
else
 git fetch https://github.com/blueGameTV/TicketFlow.git refs/heads/v1.4.1
 target="$(git rev-parse FETCH_HEAD)"
fi
[[ "$(git show "$target:VERSION")" == "$target_version" ]] || die "Version cible inattendue."
git merge-base --is-ancestor "$old_commit" "$target" || die "Historique divergent."
[[ "$old_commit" != "$target" ]] || die "Déjà à jour."
# Verify expected live configuration; do not allow environment overrides changing the chosen stack.
docker compose config -q
engine="$(sed -n 's/^TF_DB_ENGINE=//p' .env)"
case "$engine" in mariadb|postgresql) ;; *) die "Moteur non reconnu.";; esac
[[ -z "${TF_DB_ENGINE:-}" || "$TF_DB_ENGINE" == "$engine" ]] || die "Variable SQL en conflit avec .env."
[[ -z "${COMPOSE_FILE:-}" && -z "${COMPOSE_PROJECT_NAME:-}" && -z "${TF_APP_TARGET:-}" && -z "${COMPOSE_PATH_SEPARATOR:-}" ]] || die "Retirer les surcharges Compose avant la mise à jour."
[[ ! -L .env ]] || die "Configuration .env symbolique non prise en charge."
case "$(sed -n 's/^TF_APP_TARGET=//p' .env)" in apache) web=apache2;; fpm) web=nginx;; *) die "Serveur web non reconnu.";; esac
legacy_compose="compose.yaml:compose.$web.yaml:compose.$engine.yaml"
new_compose="deploy/docker/compose.yaml:deploy/docker/compose.$web.yaml:deploy/docker/compose.$engine.yaml"
compose_files="$(sed -n 's/^COMPOSE_FILE=//p' .env)"
case "$compose_files" in "$legacy_compose"|"$new_compose") ;; *) die "Configuration Compose personnalisée : migration manuelle requise."; esac
# Capture running image IDs before a rebuild (same-version refresh can overwrite tags).
declare -a old_ids=() old_tags=()
for service in app $([[ "$web" == nginx ]] && echo nginx || true); do
  container="$(docker compose ps -q "$service")"
  [[ -n "$container" ]] || die "Service $service non démarré."
  old_ids+=("$(docker inspect --format '{{.Image}}' "$container")")
  old_tags+=("$(docker inspect --format '{{.Config.Image}}' "$container")")
done
[[ -z "$(docker compose ps -q app)" ]] && die "Démarrer l’instance avant la mise à jour."
[[ "$(docker compose exec -T app printenv TF_DB_ENGINE)" == "$engine" ]] || die "Moteur actif différent de .env."
[[ "$(docker compose exec -T app cat VERSION)" == "$old" ]] || die "Version active et clone différents."
echo "TicketFlow Docker $old → $target_version | $engine"
if ! "$yes"; then
 [[ -t 0 ]] || die "Confirmation interactive requise (ou --yes)."
 read -rp "Sauvegarder et interrompre temporairement le site ? Taper OUI : " reply
 [[ "$reply" == OUI ]] || die "Annulé."
fi
mkdir -p .ticketflow-backups
exec 9>.ticketflow-backups/.update.lock
flock -n 9 || die "Opération déjà en cours."
backup="$(mktemp -d "$PWD/.ticketflow-backups/$(date +%Y%m%d-%H%M%S)-v$old.XXXXXX")"
stopped=false; switched=false; success=false
rollback_tags=()
finish(){
 rc=$?
 trap - EXIT INT TERM
 if ! "$success" && "$stopped"; then
  echo "[WARN] Retour à la version précédente."
  docker compose stop || true
  if "$switched"; then
   (umask 022; git reset --hard "$old_commit") || { echo "Reprise manuelle requise."; exit 1; }
   cp -p "$backup/compose.env" .env || { echo "Restauration manuelle de .env requise."; exit 1; }
   for i in "${!rollback_tags[@]}"; do docker image tag "${rollback_tags[$i]}" "${old_tags[$i]}" || { echo "Restauration manuelle des images requise : ${rollback_tags[$i]}"; exit 1; }; done
  fi
  docker compose up -d --wait || { echo "Redémarrage manuel requis."; exit 1; }
 fi
 for pin in "${rollback_tags[@]}"; do docker image rm "$pin" >/dev/null 2>&1 || true; done
 if ((rc)); then echo "[ERREUR] Sauvegarde : $backup" >&2; fi
 exit "$rc"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# Pin old images under extra local tags before a same-version rebuild can replace them.
for i in "${!old_tags[@]}"; do
  pin="ticketflow-rollback:$(basename "$backup")-$i"
  [[ "$(docker image inspect --format '{{.Id}}' "${old_tags[$i]}")" == "${old_ids[$i]}" ]] || die "Image active différente du tag local : ${old_tags[$i]}"
  docker image tag "${old_tags[$i]}" "$pin"
  rollback_tags+=("$pin")
done
# Freeze application writes and make a logical backup using the CURRENT running image/configuration.
stopped=true
docker compose stop
docker compose up -d --wait db
actual="$(docker compose exec -T db sh -c 'if command -v mariadb-dump >/dev/null; then echo mariadb; elif command -v pg_dump >/dev/null; then echo postgresql; else exit 1; fi')"
[[ "$actual" == "$engine" ]] || die "Moteur SQL effectif différent."
if [[ "$engine" == mariadb ]]; then
 docker compose exec -T db sh -c 'MYSQL_PWD="$(cat /run/secrets/ticketflow_db_admin)" exec mariadb-dump -uroot --single-transaction --add-drop-table --triggers ticketflow' > "$backup/database.sql"
else
 docker compose exec -T db sh -c 'PGPASSWORD="$(cat /run/secrets/ticketflow_db_password)" exec pg_dump -h 127.0.0.1 -U ticketflow_user -d ticketflow --clean --if-exists --no-owner --no-acl' > "$backup/database.sql"
fi
docker compose run --rm --no-deps -T app tar --exclude='storage/sessions/*' --exclude='storage/cache/*' -czf - storage > "$backup/storage.tar.gz"
cp .ticketflow-secrets/ticketflow_mfa_key "$backup/mfa.key"; chmod 600 "$backup/mfa.key"
printf '%s\n' "$old" > "$backup/version"; printf '%s\n' "$engine" > "$backup/engine"
[[ -s "$backup/database.sql" ]]; tar -tzf "$backup/storage.tar.gz" >/dev/null
(cd "$backup"; sha256sum database.sql storage.tar.gz mfa.key engine version > SHA256SUMS; sha256sum -c SHA256SUMS)
cp -p .env "$backup/compose.env"
sha256sum .env .ticketflow-secrets/* > "$backup/config-checksums"
sha256sum .ticketflow-secrets/* > "$backup/secrets-checksums"
# Only the Compose file selector is permitted to change; preserve all other bytes.
if [[ "$compose_files" == "$legacy_compose" ]]; then
  sed "s|^COMPOSE_FILE=.*$|COMPOSE_FILE=$new_compose|" "$backup/compose.env" > "$backup/compose.env.expected"
else
  cp -p "$backup/compose.env" "$backup/compose.env.expected"
fi
# No schema writes. Build candidate, qualify it against the retained database/volume, then start.
switched=true
(umask 022; git merge --ff-only "$target")
sha256sum -c "$backup/config-checksums"
if [[ "$compose_files" == "$legacy_compose" ]]; then
  sed -i "s|^COMPOSE_FILE=.*$|COMPOSE_FILE=$new_compose|" .env
fi
cmp "$backup/compose.env.expected" .env
sha256sum -c "$backup/secrets-checksums"
docker compose config -q
docker compose build app
if [[ "${GITHUB_ACTIONS:-}" == true && "${TF_CI_FAIL_AFTER_COMPOSE_MOVE:-}" == 1 ]]; then die "Échec simulé CI après changement de configuration Compose."; fi
docker compose run --rm --no-deps -T app php scripts/healthcheck.php
docker compose run --rm --no-deps -T app php scripts/route_check.php
docker compose up -d --build --wait --wait-timeout 240
[[ "$(docker compose exec -T app cat VERSION)" == "$target_version" ]]
cmp "$backup/compose.env.expected" .env
sha256sum -c "$backup/secrets-checksums"
success=true
echo "[OK] Docker mis à jour : $target_version ; sauvegarde : $backup"
