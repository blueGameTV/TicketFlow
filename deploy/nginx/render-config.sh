#!/usr/bin/env bash
# Render the same configuration for native installs and the disposable CI server.
set -Eeuo pipefail
[[ $# == 4 ]] || { echo "Usage: $0 APP_DIR SERVER_NAME FPM_SOCKET PORT" >&2; exit 1; }
app="$1"; server="$2"; socket="$3"; port="$4"
[[ "$app" =~ ^/[a-zA-Z0-9_./-]+$ && "$app" != *..* && "$app" != / ]] || exit 1
[[ "$server" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || exit 1
[[ "$socket" =~ ^/[a-zA-Z0-9_./-]+\.sock$ && "$socket" != *..* ]] || exit 1
[[ "$port" =~ ^[0-9]{1,5}$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 )) || exit 1
dir="$(cd "$(dirname "$0")" && pwd)"
sed -e "s|__APP_DIR__|$app|g" -e "s|__SERVER_NAME__|$server|g" -e "s|__FPM_SOCKET__|$socket|g" -e "s|__PORT__|$port|g" "$dir/ticketflow.conf.template"
