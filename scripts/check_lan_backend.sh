#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PORT="${PORT:-5050}"

IP="$(ifconfig en0 | awk '/inet / {print $2; exit}')"
if [[ -z "${IP}" ]]; then
  echo "Could not detect en0 IPv4 address."
  exit 1
fi

echo "Mac LAN IP: ${IP}"
echo "Checking backend on localhost and LAN..."

curl -sS -m 3 "http://127.0.0.1:${PORT}/api/health/ping"
echo
curl -sS -m 3 "http://${IP}:${PORT}/api/health/ping"
echo

echo "Backend is reachable from Mac:"
echo "  http://127.0.0.1:${PORT}/api/health/ping"
echo "  http://${IP}:${PORT}/api/health/ping"
echo
echo "Open this in iPhone Safari:"
echo "  http://${IP}:${PORT}/api/health/ping"
