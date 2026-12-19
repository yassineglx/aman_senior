$ErrorActionPreference = "Stop"
Write-Host "Verifying Aman Senior local infrastructure..."
docker compose config | Out-Null
$pg = docker compose exec -T postgres pg_isready -U aman -d aman_senior
if ($LASTEXITCODE -ne 0) { throw "PostgreSQL is not ready: $pg" }
$mp = Invoke-RestMethod -Uri "http://localhost:8025/api/v1/info" -TimeoutSec 5
if (-not $mp.Version) { throw "Mailpit API did not return version info" }
$mock = Invoke-RestMethod -Uri "http://localhost:8081/actuator/health" -TimeoutSec 5
if ($mock.status -ne "UP") { throw "Mock API (:8081) is not UP" }
Write-Host "PASS: PostgreSQL, Mailpit (:8025), and OpenAPI Mock (:8081) are healthy."
