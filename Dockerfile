# TicketFlow native Docker images. Override the base with an approved digest for locked rebuilds.
ARG DEBIAN_IMAGE=debian:13-slim
FROM ${DEBIAN_IMAGE} AS php-base
ARG DEBIAN_FRONTEND=noninteractive
ARG TICKETFLOW_VERSION=1.4.1-dev.10
LABEL org.opencontainers.image.title="TicketFlow" org.opencontainers.image.version="${TICKETFLOW_VERSION}" org.opencontainers.image.source="https://github.com/blueGameTV/TicketFlow"
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl php8.4-cli php8.4-mysql php8.4-pgsql php8.4-mbstring php8.4-xml php8.4-zip php8.4-curl \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /var/www/ticketflow
COPY --chmod=644 VERSION CHANGELOG.md ./
COPY public/ public/
COPY src/ src/
COPY templates/ templates/
COPY lang/ lang/
COPY scripts/ scripts/
COPY database/ database/
COPY --chmod=644 deploy/docker/config.php config/config.php
COPY --chmod=644 deploy/docker/php.ini /etc/php/8.4/cli/conf.d/99-ticketflow.ini
COPY deploy/docker/entrypoint.sh /usr/local/bin/ticketflow-entrypoint
COPY deploy/docker/tfmc /usr/local/bin/tfmc
COPY --chmod=644 deploy/docker/check-config.php /usr/local/lib/ticketflow-check-config.php
RUN test "$(cat VERSION)" = "$TICKETFLOW_VERSION" \
    && find public src templates lang scripts database -type d -exec chmod 755 {} + \
    && find public src templates lang scripts database -type f -exec chmod 644 {} + \
    && mkdir -p storage/uploads/avatars storage/logs storage/cache storage/sessions \
    && chown -R www-data:www-data storage \
    && chmod 770 storage storage/uploads storage/uploads/avatars storage/logs storage/cache storage/sessions \
    && chown root:www-data config config/config.php \
    && chmod 750 config && chmod 640 config/config.php \
    && ln -s /run/secrets/ticketflow_mfa_key config/mfa.key \
    && chmod 755 /usr/local/bin/ticketflow-entrypoint /usr/local/bin/tfmc \
    && php -r 'foreach (["pdo_mysql","pdo_pgsql","sodium","mbstring","xml","zip","curl","posix","fileinfo"] as $e) if (!extension_loaded($e)) exit(1);'
VOLUME ["/var/www/ticketflow/storage"]
ENTRYPOINT ["/usr/local/bin/ticketflow-entrypoint"]

FROM php-base AS apache
ENV TF_DEPLOYMENT=docker TF_WEB_SERVER=apache2
RUN apt-get update && apt-get install -y --no-install-recommends apache2 libapache2-mod-php8.4 \
    && rm -rf /var/lib/apt/lists/* \
    && a2dissite 000-default && a2enmod rewrite headers \
    && printf 'Listen 8080\n' > /etc/apache2/ports.conf \
    && mkdir -p /run/apache2 /var/lock/apache2 /var/log/apache2 \
    && chown -R www-data:www-data /run/apache2 /var/lock/apache2 /var/log/apache2
COPY --chmod=644 deploy/docker/apache.conf /etc/apache2/sites-available/ticketflow.conf
COPY --chmod=644 deploy/docker/php.ini /etc/php/8.4/apache2/conf.d/99-ticketflow.ini
RUN a2ensite ticketflow && apache2ctl configtest && chown -R www-data:www-data /var/log/apache2
USER www-data
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 CMD curl -fsS http://127.0.0.1:8080/login.php | grep -q 'tf-login17-page' || exit 1
CMD ["apache"]

FROM php-base AS fpm
ENV TF_DEPLOYMENT=docker TF_WEB_SERVER=nginx
RUN apt-get update && apt-get install -y --no-install-recommends php8.4-fpm libfcgi-bin \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /run/php && chown www-data:www-data /run/php \
    && touch /var/log/php8.4-fpm.log && chown www-data:www-data /var/log/php8.4-fpm.log
COPY --chmod=644 deploy/docker/php.ini /etc/php/8.4/fpm/conf.d/99-ticketflow.ini
COPY --chmod=644 deploy/docker/fpm.conf /etc/php/8.4/fpm/pool.d/zz-ticketflow.conf
USER www-data
EXPOSE 9000
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 CMD SCRIPT_NAME=/fpm-ping SCRIPT_FILENAME=/fpm-ping REQUEST_METHOD=GET cgi-fcgi -bind -connect 127.0.0.1:9000 | grep -q pong && php scripts/healthcheck.php >/dev/null || exit 1
CMD ["fpm"]

FROM ${DEBIAN_IMAGE} AS nginx
ARG DEBIAN_FRONTEND=noninteractive
ARG TICKETFLOW_VERSION=1.4.1-dev.10
LABEL org.opencontainers.image.title="TicketFlow Nginx" org.opencontainers.image.version="${TICKETFLOW_VERSION}" org.opencontainers.image.source="https://github.com/blueGameTV/TicketFlow"
RUN apt-get update && apt-get install -y --no-install-recommends nginx curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /var/www/ticketflow
COPY --chmod=644 VERSION ./
COPY public/ public/
COPY --chmod=644 deploy/docker/nginx.conf /etc/nginx/nginx.conf
RUN test "$(cat VERSION)" = "$TICKETFLOW_VERSION" \
    && find public -type d -exec chmod 755 {} + \
    && find public -type f -exec chmod 644 {} + \
    && mkdir -p /tmp/nginx-client /tmp/nginx-fastcgi /tmp/nginx-proxy /tmp/nginx-uwsgi /tmp/nginx-scgi \
    && chown -R www-data:www-data /tmp/nginx-client /tmp/nginx-fastcgi /tmp/nginx-proxy /tmp/nginx-uwsgi /tmp/nginx-scgi
USER www-data
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=10s --start-period=30s --retries=3 CMD curl -fsS http://127.0.0.1:8080/login.php | grep -q 'tf-login17-page' || exit 1
STOPSIGNAL SIGQUIT
CMD ["nginx","-g","daemon off;"]
