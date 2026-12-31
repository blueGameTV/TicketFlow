#!/usr/bin/env bash
# TicketFlow v1.4.0 - repair runtime permissions, Apache and TFMC without reinstalling.
set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
WITH_ADMIN=true
[[ "${1:-}" == "--runtime-only" ]] && WITH_ADMIN=false

fail() { printf '\n[ERREUR] %s\n' "$*" >&2; exit 1; }
ok() { printf '  [OK] %s\n' "$*"; }

[[ "$(id -u)" -eq 0 ]] || fail "Exécutez cet outil avec sudo."
[[ -f "$APP_DIR/VERSION" && -f "$APP_DIR/public/index.php" && -f "$APP_DIR/scripts/tfmc.php" ]] \
  || fail "Installation TicketFlow introuvable dans $APP_DIR."

printf '\nTICKETFLOW %s - Configuration du serveur\n' "$(cat "$APP_DIR/VERSION")"
printf '%s\n' '----------------------------------------------'
# Archives extracted under umask 077 may create non-traversable directories (HTTP 403).
# Only application code is made web-server-readable. Secrets retain restricted permissions.
chmod 755 "$APP_DIR"
for part in public src templates lang scripts; do
  if [[ -d "$APP_DIR/$part" ]]; then
    find "$APP_DIR/$part" -type d -exec chmod 755 {} +
    find "$APP_DIR/$part" -type f -exec chmod 644 {} +
  fi
done
if [[ -d "$APP_DIR/config" ]]; then
  chown root:www-data "$APP_DIR/config"
  chmod 750 "$APP_DIR/config"
fi
for secret in "$APP_DIR/config/config.php" "$APP_DIR/config/mfa.key"; do
  if [[ -f "$secret" ]]; then
    chown root:www-data "$secret"
    chmod 640 "$secret"
  fi
done
for name in "VERSION" ".ticketflow-source"; do
  [[ ! -f "$APP_DIR/$name" ]] || chmod 644 "$APP_DIR/$name"
done
if [[ -d "$APP_DIR/storage" ]]; then
  chown -R www-data:www-data "$APP_DIR/storage"
  find "$APP_DIR/storage" -type d -exec chmod 770 {} +
  find "$APP_DIR/storage" -type f -exec chmod 660 {} +
fi
ok "Permissions du serveur web et PHP réparées, secrets protégés."

# Stable CLI entrypoint (instead of requiring a long PHP script path).
mkdir -p /usr/local/bin
cat > /usr/local/bin/tfmc <<'WRAPPER'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$(id -u)" -ne 0 ]]; then
  printf 'TFMC doit être lancé avec sudo/root.\n' >&2
  exit 1
fi
APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
exec /usr/bin/php "$APP_DIR/scripts/tfmc.php" "$@"
WRAPPER
chown root:root /usr/local/bin/tfmc
chmod 755 /usr/local/bin/tfmc
ok "Commande sudo tfmc installée."
# Bash root login shells use the session-aware function; no forced login shell change.
install -o root -g root -m 644 "$APP_DIR/scripts/tfmc-session.sh" /etc/profile.d/ticketflow-tfmc.sh

WEB_ENGINE="${TICKETFLOW_WEB_SERVER:-}"
if [[ -z "$WEB_ENGINE" && -f "$APP_DIR/.ticketflow-source" ]]; then
  WEB_ENGINE="$(sed -n 's/^web=//p' "$APP_DIR/.ticketflow-source" | head -n 1)"
fi
WEB_ENGINE="${WEB_ENGINE:-apache2}"
if [[ "$WEB_ENGINE" == nginx ]]; then
  nginx -t >/dev/null 2>&1 || fail "Configuration Nginx invalide."
  if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet nginx; then
    systemctl reload nginx || fail "Impossible de recharger Nginx."
  fi
  ok "Configuration Nginx vérifiée."
elif [[ "$WEB_ENGINE" == apache2 ]] && command -v apache2ctl >/dev/null 2>&1; then
  # The existing TicketFlow vhost is retained; no other sites are removed.
  apache2ctl configtest >/dev/null 2>&1 || fail "Configuration Apache invalide. Consultez apache2ctl configtest."
  if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet apache2; then
    systemctl reload apache2 || fail "Impossible de recharger Apache."
  fi
  ok "Configuration Apache vérifiée."
fi

if "$WITH_ADMIN"; then
  printf '\nInitialisation du premier Administrateur\n'
  if [[ -r /dev/tty ]]; then
    php "$APP_DIR/scripts/setup-status.php" || fail "Base de données non prête."
    # This script refuses to alter any account if at least one already exists.
    # Check status before invoking it to avoid presenting a false failure after setup.
    if php -r '
      $c=require $argv[1];
      $db=$c["database"];
      require_once dirname($argv[1], 2)."/src/Database/Database.php";
      $pdo=(new \App\Database\Database($db))->pdo();
      exit((int)$pdo->query("SELECT COUNT(*) FROM users")->fetchColumn()===0?0:10);
    ' "$APP_DIR/config/config.php"; then
      php "$APP_DIR/scripts/setup-admin.php" < /dev/tty || fail "Création Administrateur interrompue."
    else
      ok "Compte utilisateur existant : aucun nouveau compte créé."
    fi
    printf '\nOuverture de TicketFlow Management Console...\n'
    tfmc_rc=0
    /usr/local/bin/tfmc < /dev/tty || tfmc_rc=$?
    if [[ "$tfmc_rc" == 42 ]]; then
      printf "TFMC fermé. Pour une session root dédiée : exec /usr/local/bin/tfmc\n"
    elif [[ "$tfmc_rc" != 0 ]]; then
      fail "TFMC ne s’est pas ouvert."
    fi
  else
    printf 'Aucun terminal interactif disponible. Exécutez depuis la console : sudo php %s/scripts/setup-admin.php\n' "$APP_DIR"
    printf 'Puis lancez : sudo tfmc\n'
  fi
fi
