#!/bin/bash
set -Eeuo pipefail

SERVER_DIR="/home/eqemu/server"

cd "$SERVER_DIR"

echo "[INIT] Initializing EQEmu data..."
/usr/local/bin/initialize-data.sh

echo "[INIT] Generating EQEmu shared memory..."

if [[ ! -x "$SERVER_DIR/bin/shared_memory" ]]; then
    echo "[ERROR] shared_memory executable not found or not executable."
    exit 1
fi

"$SERVER_DIR/bin/shared_memory"

echo
echo "#############################################"
echo "# EQEmu Services"
echo "#############################################"

echo "[INIT] Shared memory generation completed."

exec "$@"
