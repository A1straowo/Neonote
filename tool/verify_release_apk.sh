#!/usr/bin/env bash
set -euo pipefail

APK="${1:?usage: tool/verify_release_apk.sh path/to/app.apk [abi]}"
ABI="${2:-arm64-v8a}"
MIN_VERSION_CODE="${MIN_VERSION_CODE:-4007}"
EXPECTED_DART="${EXPECTED_DART:-3.13.4}"

if [[ ! -f "$APK" ]]; then
  echo "APK not found: $APK" >&2
  exit 1
fi

echo "== package =="
aapt dump badging "$APK" | head -n 1

VERSION_CODE="$(aapt dump badging "$APK" | sed -nE "s/.*versionCode='([0-9]+)'.*/\\1/p" | head -n 1)"
if [[ -z "$VERSION_CODE" || "$VERSION_CODE" -lt "$MIN_VERSION_CODE" ]]; then
  echo "versionCode $VERSION_CODE is lower than required $MIN_VERSION_CODE" >&2
  exit 1
fi

echo "== signing =="
apksigner verify --print-certs "$APK" | grep -E 'Signer #1 certificate (DN|SHA-256)' | head -n 2 || true

echo "== native engine =="
DART_VERSION="$(unzip -p "$APK" "lib/$ABI/libflutter.so" | strings | grep -E '^[0-9]+\.[0-9]+\.[0-9]+ \(stable\)' | head -n 1)"
echo "libflutter Dart: ${DART_VERSION:-unknown}"
if [[ "$DART_VERSION" != "$EXPECTED_DART (stable)"* ]]; then
  echo "Expected Dart $EXPECTED_DART bundled by Flutter 3.47.5; mixed/stale Flutter artifacts can hang at launch." >&2
  exit 1
fi

echo "APK verification passed."
