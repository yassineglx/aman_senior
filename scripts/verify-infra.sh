#!/usr/bin/env bash
set -euo pipefail
echo "Verifying Aman Senior local infrastructure..."
docker compose config >/dev/null
docker compose exec -T postgres pg_isready -U aman -d aman_senior
curl -fsS http://localhost:8025/api/v1/info >/dev/null
curl -fsS http://localhost:8081/actuator/health | grep -q '"UP"'
echo "PASS: PostgreSQL, Mailpit (:8025), and OpenAPI Mock (:8081) are healthy."
