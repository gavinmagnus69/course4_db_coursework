#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="$SCRIPT_DIR/compose.yml"
SQL_FILE="$SCRIPT_DIR/../sql/raw.sql"

if [ ! -f "$SQL_FILE" ]; then
  echo "Schema file not found at $SQL_FILE" >&2
  exit 1
fi

echo "Starting postgres and pgadmin containers..."
docker compose -f "$COMPOSE_FILE" up -d postgres pgadmin

echo "Waiting for postgres to accept connections..."
until docker compose -f "$COMPOSE_FILE" exec -T postgres pg_isready -U admin -d mydatabase >/dev/null 2>&1; do
  sleep 1
done

echo "Applying schema from $SQL_FILE..."
docker compose -f "$COMPOSE_FILE" exec -T postgres psql -U admin -d mydatabase < "$SQL_FILE"

echo "Database is ready. pgAdmin available on port 5050."
