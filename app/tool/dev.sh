#!/usr/bin/env sh
# Dev tasks for Linux/macOS/CI. Usage: ./tool/dev.sh <gen|test|analyze|format|check>
set -eu
cd "$(dirname "$0")/.."

case "${1:-}" in
  gen)
    flutter gen-l10n
    dart run build_runner build --delete-conflicting-outputs
    ;;
  test) flutter test ;;
  analyze) flutter analyze ;;
  format) dart format lib test tool integration_test ;;
  check)
    dart format --output=none --set-exit-if-changed lib test tool integration_test
    flutter analyze
    flutter test --exclude-tags golden --timeout 60s
    ;;
  *) echo "usage: $0 <gen|test|analyze|format|check>" >&2; exit 64 ;;
esac
