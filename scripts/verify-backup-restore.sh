#!/usr/bin/env bash
set -euo pipefail

# REL-01: Automated PostgreSQL backup & restore verification drill
DUMP_FILE="${1:-$(ls -t ./backups/aman_senior_*.dump 2>/dev/null | head -n 1 || true)}"
if [[ -z "$DUMP_FILE" || ! -f "$DUMP_FILE" ]]; then
  echo "ERROR: No backup dump file found in ./backups/" >&2
  exit 1
fi

TEST_DB="aman_senior_restore_check_$$"
echo "[1/4] Creating isolated verification DB: $TEST_DB"
docker compose -f docker-compose.prod.yml exec -T postgres createdb -U "${POSTGRES_USER:-aman}" "$TEST_DB"
trap 'docker compose -f docker-compose.prod.yml exec -T postgres dropdb -U "${POSTGRES_USER:-aman}" --if-exists "$TEST_DB"' EXIT

echo "[2/4] Restoring $DUMP_FILE into $TEST_DB"
docker compose -f docker-compose.prod.yml exec -T postgres pg_restore -U "${POSTGRES_USER:-aman}" -d "$TEST_DB" --no-owner < "$DUMP_FILE"

echo "[3/4] Checking core tables & Flyway version"
docker compose -f docker-compose.prod.yml exec -T postgres psql -U "${POSTGRES_USER:-aman}" -d "$TEST_DB" \
  -c "SELECT COUNT(*) AS migrations FROM flyway_schema_history;" \
  -c "SELECT COUNT(*) AS users FROM users;"

echo "[4/4] Backup & restore verification PASSED!"
