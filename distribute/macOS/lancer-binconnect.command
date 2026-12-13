#!/bin/bash
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$SCRIPT_DIR/BinConnect.app"

if [ -d "$APP" ]; then
  open "$APP"
else
  echo "BinConnect.app n'est pas encore construit."
  echo "Sur macOS, executez : flutter build macos --release"
  exit 1
fi
