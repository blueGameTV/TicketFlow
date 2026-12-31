#!/usr/bin/env bash
# Compatibility entrypoint for archive installations.
set -Eeuo pipefail
exec bash "$(dirname "$0")/../update.sh" "$@"
