#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${PORT:-5050}"
IP="$(ifconfig en0 | awk '/inet / {print $2; exit}')"

if [[ -z "${IP}" ]]; then
  echo "Could not detect en0 IPv4 address."
  exit 1
fi

cd "${ROOT_DIR}"

DEVICE_ID="${1:-}"
if [[ -z "${DEVICE_ID}" ]]; then
  echo "No device id provided. Trying first iPhone from flutter devices..."
  DEVICE_ID="$(flutter devices | awk -F '•' '/iphone|iPhone/ && $0 !~ /simulator|wireless/ {gsub(/^[ \t]+|[ \t]+$/, "", $2); print $2; exit}')"
fi

if [[ -z "${DEVICE_ID}" ]]; then
  echo "No iPhone device id found."
  echo "Run: flutter devices"
  echo "Then: ./scripts/run_iphone_lan.sh <device_id>"
  exit 1
fi

echo "Using device: ${DEVICE_ID}"
echo "Using API_BASE_URL: http://${IP}:${PORT}"

flutter run --release -d "${DEVICE_ID}" --dart-define="API_BASE_URL=http://${IP}:${PORT}"
