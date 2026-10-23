# Release build (SEC-01, SEC §7): R8 + Dart obfuscation, symbols kept out of
# the APK/AAB so stack traces can still be decoded later with
# `flutter symbolize`. Keep build/symbols safe; never commit it.
#
#   powershell -File tools/build_release.ps1          # APK for sideloading
#   powershell -File tools/build_release.ps1 -Aab     # AAB for Play
param([switch]$Aab)

$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..\app')
try {
    $target = if ($Aab) { 'appbundle' } else { 'apk' }
    flutter build $target --release `
        --obfuscate --split-debug-info=build/symbols `
        --dart-define-from-file=env/dev.json
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally {
    Pop-Location
}
