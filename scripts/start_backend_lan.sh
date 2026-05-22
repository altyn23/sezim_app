#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="${ROOT_DIR}/backend"
PORT="${PORT:-5050}"
MONGO_URI="${MONGODB_URI:-mongodb://127.0.0.1:27017/sezim}"

echo "Starting backend with:"
echo "  MONGODB_URI=${MONGO_URI}"
echo "  PORT=${PORT}"

cd "${BACKEND_DIR}"
MONGODB_URI="${MONGO_URI}" PORT="${PORT}" npm start
