#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift scripts/ios-compose-app-store-screenshots.swift "${1:-build/store-captures}" assets/screenshots
