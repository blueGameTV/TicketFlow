#!/bin/bash
set -Eeuo pipefail
cd "$(dirname "$0")/../.."
fail() { echo "[ERREUR] $*" >&2; exit 1; }
command -v openssl >/dev/null || fail "OpenSSL requis."
docker compose version >/dev/null 2>&1 || fail "Docker Compose v2 requis (docker compose version)."
docker info >/dev/null 2>&1 || fail "Démon Docker inaccessible : aucun secret ni configuration ne sera créé."
if [[ $# == 0 ]]; then
  read -rp 'Serveur web (apache2/nginx) : ' web
  read -rp 'Base de données (mariadb/postgresql) : ' db
  read -rp 'URL de TicketFlow [http://localhost:8080] : ' url
  url="${url:-http://localhost:8080}"
elif [[ $# == 3 ]]; then
  web="$1"; db="$2"; url="$3"
else
  fail "Usage : bash deploy/docker/setup.sh apache2|nginx mariadb|postgresql http://adresse:8080"
fi
case "$web" in apache2) target=apache;; nginx) target=fpm;; *) fail "Serveur inconnu.";; esac
case "$db" in mariadb|postgresql) ;; *) fail "Moteur SQL inconnu.";; esac
[[ "$url" =~ ^https?://([a-zA-Z0-9.-]+|\[[0-9a-fA-F:]+\])(:[0-9]{1,5})?/?$ ]] || fail "URL HTTP(S) absolue à la racine requise."
port="${TF_HTTP_PORT:-8080}"
[[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && ((port <= 65535)) || fail "Port HTTP invalide."
bind="${TF_HTTP_BIND:-0.0.0.0}"
[[ "$bind" == 0.0.0.0 || "$bind" == 127.0.0.1 ]] || fail "TF_HTTP_BIND doit être 0.0.0.0 ou 127.0.0.1."
project="${COMPOSE_PROJECT_NAME:-ticketflow}"
[[ "$project" =~ ^[a-z0-9][a-z0-9_-]*$ ]] || fail "Nom de projet Compose invalide."
[[ ! -e .env && ! -L .env && ! -e .ticketflow-secrets && ! -L .ticketflow-secrets ]] || fail "Configuration existante : aucun fichier ni secret ne sera remplacé."
# Never initialize secrets against an existing volume belonging to this project.
for volume in "${project}_app_data" "${project}_db_data"; do
  if docker volume inspect "$volume" >/dev/null 2>&1; then fail "Volume existant ($volume) : réutilisez sa configuration et ses secrets."; fi
done
umask 077
mkdir -m 700 .ticketflow-secrets
openssl rand -hex 24 > .ticketflow-secrets/ticketflow_db_password
openssl rand -hex 24 > .ticketflow-secrets/ticketflow_db_admin
openssl rand -base64 32 > .ticketflow-secrets/ticketflow_mfa_key
# File secrets are bind-mounted by Compose; the private host directory is 0700,
# individual files are readable by the different unprivileged container UIDs.
chmod 444 .ticketflow-secrets/*
( set -o noclobber; cat > .env <<EOF
COMPOSE_PROJECT_NAME=$project
COMPOSE_FILE=deploy/docker/compose.yaml:deploy/docker/compose.$web.yaml:deploy/docker/compose.$db.yaml
TF_APP_TARGET=$target
TF_DB_ENGINE=$db
TF_BASE_URL=${url%/}
TF_HTTP_BIND=$bind
TF_HTTP_PORT=$port
TF_TIMEZONE=Europe/Paris
TF_MAIL_TRANSPORT=log
EOF
)
docker compose config -q
echo "[OK] Configuration créée : $web / $db"
echo "Démarrer : docker compose up -d --build --wait"
echo "Premier administrateur : docker compose exec -u 0:33 app php scripts/setup-admin.php"
echo "Adresse : ${url%/}"
