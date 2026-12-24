#!/usr/bin/env bash
# TicketFlow V1.4.0 — retirer les sources et documents inutiles au runtime.
# Usage après installation ou mise à jour par archive, jamais avant migrations.
set -Eeuo pipefail

APP_DIR="${TICKETFLOW_DIR:-/var/www/ticketflow}"
[[ "$(id -u)" -eq 0 ]] || { printf 'Exécution root requise.\n' >&2; exit 1; }
[[ -d "$APP_DIR" ]] || { printf 'Répertoire TicketFlow absent.\n' >&2; exit 1; }
APP_DIR="$(realpath -e -- "$APP_DIR")"
[[ "$APP_DIR" == "/var/www/ticketflow" || "$APP_DIR" == /opt/ticketflow ]] || {
    printf 'Emplacement non reconnu, nettoyage annulé : %s\n' "$APP_DIR" >&2
    exit 1
}
[[ -f "$APP_DIR/VERSION" && -f "$APP_DIR/public/login.php" &&
   -f "$APP_DIR/config/config.php" && -f "$APP_DIR/scripts/mfa-migrate.php" ]] || {
    printf 'Installation incomplète : nettoyage annulé.\n' >&2
    exit 1
}
# Une installation source Git reste volontairement intacte.
if [[ -d "$APP_DIR/.git" ]]; then
    printf 'Installation Git : nettoyage des fichiers suivis ignoré.\n'
    exit 0
fi
# Les migrations et sauvegardes doivent être réalisées avant d'appeler ce script.
# Ne pas suivre les liens symboliques : supprimer uniquement les entrées prévues.
for filename in README.md CONTRIBUTING.md CHANGELOG.md SECURITY.md; do
    target="$APP_DIR/$filename"
    [[ ! -L "$target" ]] || { printf 'Lien symbolique inattendu : %s\n' "$target" >&2; exit 1; }
    [[ ! -f "$target" ]] || rm -f -- "$target"
done
for filename in config.example.php; do
    target="$APP_DIR/config/$filename"
    [[ ! -L "$target" ]] || { printf 'Lien symbolique inattendu : %s\n' "$target" >&2; exit 1; }
    [[ ! -f "$target" ]] || rm -f -- "$target"
done
for directory in docs database; do
    target="$APP_DIR/$directory"
    [[ ! -L "$target" ]] || { printf 'Lien symbolique inattendu : %s\n' "$target" >&2; exit 1; }
    [[ ! -d "$target" ]] || rm -rf -- "$target"
done
printf '[OK] Fichiers documentaires et sources SQL retirés de l’installation.\n'
