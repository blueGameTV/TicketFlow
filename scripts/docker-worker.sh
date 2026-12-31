#!/bin/bash
set -Eeuo pipefail
# One worker per Compose project; do not scale this service.
# Sleep before starting, then run background tasks without overlapping runs.
trap 'exit 0' TERM INT
while true; do
  sleep 60 & wait $!
  php scripts/cron/run.php || echo "[WARN] TicketFlow cron failed" >&2
done
