#!/bin/bash
set -Eeuo pipefail
umask 007
cd /var/www/ticketflow
php /usr/local/lib/ticketflow-check-config.php >&2
case "${1:-}" in
  apache)
    export APACHE_CONFDIR=/etc/apache2
    set +u
    . /etc/apache2/envvars
    set -u
    exec apache2 -DFOREGROUND
    ;;
  fpm) exec php-fpm8.4 -F ;;
  *) exec "$@" ;;
esac
