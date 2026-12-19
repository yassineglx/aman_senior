$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Error "Node.js (>= 18) is required to run Aman Senior launcher. Install from https://nodejs.org"
    exit 1
}
& node scripts/start-aman.mjs @args
exit $LASTEXITCODE
