FROM php:8.3-apache

ENV APACHE_DOCUMENT_ROOT=/var/www/html/src/backend/public

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        libpq-dev \
        libcurl4-openssl-dev \
        unzip \
        git \
        curl \
    && docker-php-ext-install -j"$(nproc)" pdo pdo_pgsql pgsql curl \
    && a2enmod rewrite headers \
    && sed -ri -e 's!/var/www/html!/var/www/html/src/backend/public!g' /etc/apache2/sites-available/*.conf \
    && sed -ri -e 's!/var/www/html!/var/www/html/src/backend/public!g' /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf \
    && sed -i 's/AllowOverride None/AllowOverride All/g' /etc/apache2/apache2.conf \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /var/www/html

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer
COPY . /var/www/html/

RUN if [ -f src/backend/composer.json ]; then \
        cd src/backend && composer install --no-dev --no-interaction --prefer-dist --optimize-autoloader; \
    fi \
    && chown -R www-data:www-data /var/www/html

EXPOSE 80