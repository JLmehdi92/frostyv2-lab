#!/bin/bash
set -euo pipefail
umask 077

body="$(printf '%s' "$ASC_KEY_P8" | sed -e 's/-----[A-Z ]*-----//g' | tr -d '[:space:]')"
{
  echo '-----BEGIN PRIVATE KEY-----'
  printf '%s\n' "$body" | fold -w 64
  echo '-----END PRIVATE KEY-----'
} > "$1"

if ! openssl pkey -in "$1" -noout 2>/dev/null; then
  rm -f "$1"
  echo '::error::ASC_KEY_P8 is not the text of the .p8 file, see docs/TESTFLIGHT.md'
  exit 1
fi
