#!/bin/sh
set -eu

# PostgreSQL chạy file này khi khởi tạo volume mới.
psql --no-psqlrc --set=ON_ERROR_STOP=1 --username "$POSTGRES_USER" \
  --dbname postgres --set=app_user="$DB_USERNAME" --set=app_password="$DB_PASSWORD" \
  --set=main_db="$POSTGRES_DB" --set=saga_db="$SAGA_DB_NAME" \
  --set=consumer_db="$CONSUMER_DB_NAME" <<'SQL'
CREATE ROLE :"app_user" LOGIN PASSWORD :'app_password';
ALTER DATABASE :"main_db" OWNER TO :"app_user";
CREATE DATABASE :"saga_db" OWNER :"app_user";
CREATE DATABASE :"consumer_db" OWNER :"app_user";
SQL
