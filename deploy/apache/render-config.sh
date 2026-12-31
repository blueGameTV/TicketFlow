#!/usr/bin/env bash
# Native setup and platform CI share the Apache configuration.
set -Eeuo pipefail
[[ $# == 2 ]] || { echo "Usage: $0 APP_DIR SERVER_NAME" >&2; exit 1; }
APP_DIR="$1"; SERVER_NAME="$2"
[[ "$APP_DIR" =~ ^/[a-zA-Z0-9_./-]+$ && "$APP_DIR" != *..* && "$APP_DIR" != / ]] || exit 1
[[ "$SERVER_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || exit 1
cat <<APACHE
<VirtualHost *:80>
    ServerName ${SERVER_NAME}
    DocumentRoot ${APP_DIR}/public
    RedirectMatch 302 ^/ticketflow/?$ /

    <Directory ${APP_DIR}/public>
        Options -Indexes +FollowSymLinks
        AllowOverride All
        Require all granted
        DirectoryIndex index.php
    </Directory>

    ErrorLog /var/log/apache2/ticketflow-error.log
    CustomLog /var/log/apache2/ticketflow-access.log combined
</VirtualHost>
APACHE
