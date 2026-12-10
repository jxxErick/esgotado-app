#!/bin/bash
# One database and one user per service (docs/02-design.md §3), plus Keycloak's.
# Postgres runs this once, when the data volume is still empty.

create_database() {
  local database=$1 owner=$2 password=$3
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres \
    -v database="$database" -v owner="$owner" -v password="$password" <<'SQL'
CREATE USER :"owner" WITH PASSWORD :'password';
CREATE DATABASE :"database" OWNER :"owner";
REVOKE ALL ON DATABASE :"database" FROM PUBLIC;
SQL
}

create_database catalog_db catalog "$CATALOG_DB_PASSWORD"
create_database booking_db booking "$BOOKING_DB_PASSWORD"
create_database payment_db payment "$PAYMENT_DB_PASSWORD"
create_database keycloak_db keycloak "$KEYCLOAK_DB_PASSWORD"
