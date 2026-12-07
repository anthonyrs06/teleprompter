#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="${ROOT_DIR}/build/Teleprompt.app"

"${ROOT_DIR}/scripts/build-app.sh"

# Stop any previously running Teleprompt instance before relaunching
pkill -x "Teleprompt" >/dev/null 2>&1 || true
sleep 0.2

open -a "${APP_BUNDLE}"
echo "Launched ${APP_BUNDLE}"
