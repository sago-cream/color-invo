#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
input="${1:-build/store-captures}"
swift scripts/ios-compose-app-store-screenshots.swift "$input" assets/screenshots
if [[ -d "$input/en-US" ]]; then
    swift scripts/ios-compose-app-store-screenshots.swift "$input/en-US" assets/screenshots/en-US en-US
fi
