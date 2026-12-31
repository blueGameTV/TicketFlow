#!/bin/bash
# Called only by the upstream database entrypoint on an empty data volume.
(
  set -Eeuo pipefail
  password="$(cat /run/secrets/ticketflow_db_password)"
  [[ "$password" =~ ^[0-9a-f]{48}$ ]] || { echo "Invalid generated DB secret" >&2; exit 1; }
  psql -v ON_ERROR_STOP=1 --username postgres --dbname ticketflow -v app_password="$password" <<'SQL'
CREATE ROLE ticketflow_user LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE PASSWORD :'app_password';
ALTER DATABASE ticketflow OWNER TO ticketflow_user;
REVOKE ALL ON DATABASE ticketflow FROM PUBLIC;
SET ROLE ticketflow_user;
\i /opt/ticketflow-schema.sql
SQL
)
