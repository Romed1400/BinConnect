#!/bin/bash
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
EXECUTABLE="$SCRIPT_DIR/binconnect"

if [ -x "$EXECUTABLE" ]; then
  exec "$EXECUTABLE"
else
  echo "BinConnect n'est pas encore construit pour Linux."
  echo "Executez depuis le projet : flutter build linux --release"
  exit 1
fi
