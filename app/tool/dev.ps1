# Dev tasks for Windows. Usage: ./tool/dev.ps1 <gen|test|analyze|format|check|goldens>
# `goldens` regenerates golden images after an intended visual change.
param([Parameter(Mandatory)][ValidateSet('gen', 'test', 'analyze', 'format', 'check', 'goldens')][string]$Task)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

function Invoke-Step([string]$Exe, [string[]]$ArgList) {
  & $Exe @ArgList
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

switch ($Task) {
  'gen' {
    Invoke-Step flutter @('gen-l10n')
    Invoke-Step dart @('run', 'build_runner', 'build', '--delete-conflicting-outputs')
  }
  'test' { Invoke-Step flutter @('test') }
  'goldens' { Invoke-Step flutter @('test', '--tags', 'golden', '--update-goldens') }
  'analyze' { Invoke-Step flutter @('analyze') }
  'format' { Invoke-Step dart @('format', 'lib', 'test', 'tool', 'integration_test') }
  'check' {
    Invoke-Step dart @('format', '--output=none', '--set-exit-if-changed', 'lib', 'test', 'tool', 'integration_test')
    Invoke-Step flutter @('analyze')
    Invoke-Step flutter @('test', '--timeout', '60s')
  }
}
