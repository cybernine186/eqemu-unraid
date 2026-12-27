
#!/bin/bash
set -Eeuo pipefail

SERVER_DIR="/home/eqemu/server"

# ============================================================
# Runtime user configuration
# ============================================================

PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
UMASK="${UMASK:-022}"

# Validate numeric values
if [[ ! "$PUID" =~ ^[0-9]+$ ]] || \
   [[ ! "$PGID" =~ ^[0-9]+$ ]]; then
    echo "[ERROR] PUID and PGID must be numeric."
    exit 1
fi

if [[ ! "$UMASK" =~ ^[0-7]{3,4}$ ]]; then
    echo "[ERROR] UMASK must be an octal value."
    exit 1
fi

# ============================================================
# Configure user when starting as root
# ============================================================

if [[ "$(id -u)" -eq 0 ]]; then

    if [[ "$PUID" -eq 0 ]]; then
        echo "[ERROR] PUID cannot be 0."
        exit 1
    fi

    echo "[INIT] Configuring EQEmu user..."
    echo "[INIT] PUID=${PUID} PGID=${PGID}"

    groupmod --non-unique --gid "$PGID" eqemu

    usermod \
        --non-unique \
        --uid "$PUID" \
        --gid "$PGID" \
        eqemu

    # Ensure runtime directories exist
    for DIR in logs maps quests assets mods import export; do
        mkdir -p "$SERVER_DIR/$DIR"
    done

    # Optional one-time ownership repair.
    if [[ "${FIX_PERMISSIONS:-false}" == "true" ]]; then
        echo "[INIT] Repairing mounted directory ownership..."

        for DIR in logs maps quests assets mods import export; do
            chown -R "$PUID:$PGID" "$SERVER_DIR/$DIR"
        done
    fi

    # Apply umask and drop privileges.
    umask "$UMASK"

    echo "[INIT] Dropping privileges to ${PUID}:${PGID}"

    exec gosu "$PUID:$PGID" "$0" "$@"
fi

# ============================================================
# Application initialization - runs as eqemu
# ============================================================

cd "$SERVER_DIR"

echo "[INIT] Running as:"
id

echo "[INIT] Initializing EQEmu data..."
/usr/local/bin/initialize-data.sh

echo "[INIT] Generating EQEmu shared memory..."

if [[ ! -x "$SERVER_DIR/bin/shared_memory" ]]; then
    echo "[ERROR] shared_memory executable not found."
    exit 1
fi

"$SERVER_DIR/bin/shared_memory"

echo "[INIT] Shared memory generation completed."

echo "#############################################"
echo "# EQEmu Services"
echo "#############################################"

exec "$@"
