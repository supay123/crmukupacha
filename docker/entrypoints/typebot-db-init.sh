#!/bin/sh
# Creates the Typebot role and database inside the shared Postgres server.
# Idempotent: Postgres only runs /docker-entrypoint-initdb.d scripts on an empty
# data directory, so an existing Chatwoot volume needs this one-shot service instead.
set -eu

psql_admin() {
  psql -h postgres -U postgres -v ON_ERROR_STOP=1 "$@"
}

role_exists=$(psql_admin -tAc "SELECT 1 FROM pg_roles WHERE rolname = 'typebot'")
if [ "$role_exists" != "1" ]; then
  psql_admin -c "CREATE ROLE typebot LOGIN"
fi
psql_admin -c "ALTER ROLE typebot PASSWORD '${TYPEBOT_DB_PASSWORD}'"

database_exists=$(psql_admin -tAc "SELECT 1 FROM pg_database WHERE datname = 'typebot'")
if [ "$database_exists" != "1" ]; then
  psql_admin -c "CREATE DATABASE typebot OWNER typebot"
fi
