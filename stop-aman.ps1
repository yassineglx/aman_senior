$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
& node scripts/stop-aman.mjs @args
exit $LASTEXITCODE
