# syntax=docker/dockerfile:1
FROM composer:2 AS vendor
WORKDIR /app
RUN --mount=type=secret,id=ca,required=false \
    if [ -f /run/secrets/ca ]; then cat /run/secrets/ca >> /etc/ssl/certs/ca-certificates.crt; fi
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-interaction --no-scripts --no-autoloader --prefer-dist
COPY . .
RUN composer dump-autoload --no-dev --optimize --classmap-authoritative --no-scripts

FROM serversideup/php:8.5-frankenphp
ENV APP_ENV=production APP_DEBUG=false \
    PHP_OPCACHE_ENABLE=1 \
    OCTANE_SERVER=frankenphp OCTANE_WORKERS=auto
WORKDIR /var/www/html
COPY --chown=www-data:www-data --from=vendor /app /var/www/html
EXPOSE 8000
# Config and routes are cached at start so they pick up the container's environment.
ENTRYPOINT ["sh", "-c", "php artisan config:cache -q && php artisan route:cache -q && exec php artisan octane:frankenphp --host=0.0.0.0 --port=8000 --workers=${OCTANE_WORKERS} --max-requests=10000"]
