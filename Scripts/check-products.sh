#!/bin/bash
# Run on macOS with the same model, parser and backup types as the app.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cp HomePass/MatterCatalog.json "$out/"
MACOSX_DEPLOYMENT_TARGET=15.0 xcrun swiftc HomePass/Models/*.swift \
  HomePass/Services/{SetupCode,MatterCatalog,BackupService,ProtectedBackup}.swift Tests/main.swift -o "$out/check"
"$out/check"
