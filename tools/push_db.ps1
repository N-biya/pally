# Applies new database migrations to the hosted Supabase project.
# Reads SUPABASE_DB_PASSWORD from supabase/.env.local (gitignored).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$envFile = Join-Path $root 'supabase\.env.local'
if (-not (Test-Path $envFile)) { throw "Missing $envFile" }
foreach ($line in Get-Content $envFile) {
  if ($line -match '^\s*SUPABASE_DB_PASSWORD\s*=\s*(.+?)\s*$') {
    $env:SUPABASE_DB_PASSWORD = $Matches[1].Trim('"').Trim("'")
  }
}
if (-not $env:SUPABASE_DB_PASSWORD) { throw 'SUPABASE_DB_PASSWORD not found in supabase\.env.local' }

& 'E:\tools\supabase-cli\node_modules\.bin\supabase.cmd' db push --linked --yes
if ($LASTEXITCODE -ne 0) { throw "supabase db push failed (exit $LASTEXITCODE)" }
Write-Host ''
Write-Host 'Done: database is up to date.' -ForegroundColor Green
