#!/usr/bin/env bash
set -euo pipefail
FLUTTER_BIN="${FLUTTER_ROOT:+$FLUTTER_ROOT/bin/}flutter"
DART_BIN="${FLUTTER_ROOT:+$FLUTTER_ROOT/bin/}dart"
"$FLUTTER_BIN" clean
"$FLUTTER_BIN" pub get
"$FLUTTER_BIN" gen-l10n
"$DART_BIN" format --output=none --set-exit-if-changed lib test
"$FLUTTER_BIN" analyze
"$FLUTTER_BIN" test
