#!/usr/bin/env bash
# Assert the interactive dashboard sections and logout menu, with NO_COLOR=1.
set -euo pipefail
file="$1"; db="$2"; web="$3"
clean="$(mktemp)"
trap 'rm -f "$clean"' EXIT
tr -d '\r' < "$file" > "$clean"
labels="$(awk '/^SYSTÈME$/{s=1; next} /^APPLICATION$/{s=0} s && /^  [^ ]/{sub(/^  /,""); sub(/  +.*/,""); print}' "$clean")"
[[ "$labels" == $'Hôte\nSystème\nVersion\nDéploiement\nMémoire RAM\nStockage\nIPv4' ]]
apps="$(awk '/^APPLICATION$/{s=1; next} /^ADMINISTRATION$/{s=0} s && /^  [^ ]/{print}' "$clean")"
grep -Eq "^  Serveur web +$web" <<< "$apps"
grep -Eq '^  PHP +[0-9]' <<< "$apps"
grep -Eq "^  $db +Connectée" <<< "$apps"
if [[ "$db" == MariaDB ]]; then ! grep -q PostgreSQL <<< "$apps"; else ! grep -q MariaDB <<< "$apps"; fi
grep -F '0) Déconnexion' "$clean"
grep -F 'Déconnexion de TFMC.' "$clean"
! grep -F 'Terminal root' "$clean"
! grep -F 'SHELL_STILL_OPEN' "$clean"
