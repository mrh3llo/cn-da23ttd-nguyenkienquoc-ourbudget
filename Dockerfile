# 1. Chọn môi trường nền tảng gồm PHP 8.3 và máy chủ web Apache
FROM php:8.3-apache

# 2. Cài đặt thư viện hệ thống và extension kết nối PostgreSQL (Supabase)
RUN apt-get update && apt-get install -y libpq-dev unzip git \
    && docker-php-ext-install pdo pdo_pgsql pgsql \
    && rm -rf /var/lib/apt/lists/*

# 3. Bật rewrite URL và cho phép dùng file .htaccess để định tuyến API
RUN a2enmod rewrite \
    && sed -i 's/AllowOverride None/AllowOverride All/g' /etc/apache2/apache2.conf

# 4. Thiết lập thư mục làm việc và sao chép toàn bộ mã nguồn vào container
WORKDIR /var/www/html
COPY . /var/www/html/

# 5. Cấp quyền đọc/ghi cho tài khoản vận hành của Apache
RUN chown -R www-data:www-data /var/www/html

# 6. Mở cổng 80 để Render nhận request từ ứng dụng di động
EXPOSE 80