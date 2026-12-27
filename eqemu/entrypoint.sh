#!/bin/bash
set -Eeuo pipefail

# ============================================================
# EQEmu Entrypoint
# ============================================================

SERVER_DIR="/home/eqemu/server"
EQEMU_USER="eqemu"
EQEMU_GROUP="eqemu"

# Runtime identity
PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
UMASK="${UMASK:-022}"

# Recursively repair existing files when explicitly enabled.
FIX_PERMISSIONS="${FIX_PERMISSIONS:-false}"

# ============================================================
# Validate runtime settings
# ============================================================

if ! [[ "$PUID" =~ ^[0-9]+$ ]]; then
    echo "[ERROR] PUID must be numeric: $PUID"
    exit 1
fi

if ! [[ "$PGID" =~ ^[0-9]+$ ]]; then
    echo "[ERROR] PGID must be numeric: $PGID"
    exit 1
fi

if ! [[ "$UMASK" =~ ^[0-7]{3,4}$ ]]; then
    echo "[ERROR] UMASK must be an octal value: $UMASK"
    exit 1
fi

# ============================================================
# Root initialization
# ============================================================

if [[ "$(id -u)" -eq 0 ]]; then

    echo "[INIT] Configuring EQEmu runtime identity..."
    echo "[INIT] PUID=$PUID PGID=$PGID UMASK=$UMASK"

    # --------------------------------------------------------
    # Update the EQEmu group
    # --------------------------------------------------------

    if ! getent group "$EQEMU_GROUP" >/dev/null 2>&1; then
        groupadd --gid "$PGID" "$EQEMU_GROUP"
    else
        CURRENT_GID="$(getent group "$EQEMU_GROUP" | cut -d: -f3)"

        if [[ "$CURRENT_GID" != "$PGID" ]]; then
            groupmod --non-unique --gid "$PGID" "$EQEMU_GROUP"
        fi
    fi

    # --------------------------------------------------------
    # Update the EQEmu user
    # --------------------------------------------------------

    if ! id "$EQEMU_USER" >/dev/null 2>&1; then
        useradd \
            --uid "$PUID" \
            --gid "$PGID" \
            --home-dir /home/eqemu \
            --no-create-home \
            --shell /bin/bash \
            "$EQEMU_USER"
    else
        CURRENT_UID="$(id -u "$EQEMU_USER")"
        CURRENT_GID="$(id -g "$EQEMU_USER")"

        if [[ "$CURRENT_UID" != "$PUID" ]]; then
            usermod --non-unique --uid "$PUID" "$EQEMU_USER"
        fi

        if [[ "$CURRENT_GID" != "$PGID" ]]; then
            usermod --gid "$PGID" "$EQEMU_USER"
        fi
    fi

    # --------------------------------------------------------
    # Ensure the server directory exists and is owned by EQEmu
    # --------------------------------------------------------

    mkdir -p "$SERVER_DIR"
    chown "$PUID:$PGID" "$SERVER_DIR"

    # --------------------------------------------------------
    # Ensure data directories exist and have correct ownership
    # --------------------------------------------------------

    for DIR in logs maps quests assets mods import export; do

        TARGET="$SERVER_DIR/$DIR"

        mkdir -p "$TARGET"

        # Correct the directory itself on every startup.
        chown "$PUID:$PGID" "$TARGET"

        # Optionally correct all existing files and subdirectories.
        if [[ "$FIX_PERMISSIONS" == "true" ]]; then
            echo "[INIT] Recursively fixing permissions: $TARGET"
            chown -R "$PUID:$PGID" "$TARGET"
        fi

    done

    # --------------------------------------------------------
    # Set ownership of additional runtime directories
    # --------------------------------------------------------

    for DIR in plugins lua_modules; do

        TARGET="$SERVER_DIR/$DIR"

        if [[ -d "$TARGET" ]]; then
            chown "$PUID:$PGID" "$TARGET"

            if [[ "$FIX_PERMISSIONS" == "true" ]]; then
                chown -R "$PUID:$PGID" "$TARGET"
            fi
        fi

    done

    # --------------------------------------------------------
    # Display resulting configuration
    # --------------------------------------------------------

    echo "[INIT] Runtime identity configured:"
    id "$EQEMU_USER"

    echo "[INIT] Directory ownership:"
    stat -c '%n %u:%g %a' "$SERVER_DIR"

    for DIR in logs maps quests assets mods import export; do
        stat -c '%n %u:%g %a' "$SERVER_DIR/$DIR"
    done

    # --------------------------------------------------------
    # Drop privileges and re-execute this entrypoint
    # --------------------------------------------------------

    echo "[INIT] Dropping privileges to $PUID:$PGID..."

    exec gosu "$PUID:$PGID" "$0" "$@"

fi

# ============================================================
# Non-root initialization
# ============================================================

umask "$UMASK"

echo "[INIT] Running as:"
id

echo "[INIT] Effective umask: $(umask)"

# ============================================================
# Initialize EQEmu data
# ============================================================

if [[ -x "/usr/local/bin/initialize-data.sh" ]]; then
    echo "[INIT] Initializing EQEmu data..."
    /usr/local/bin/initialize-data.sh
fi

# ============================================================
# Initialize shared memory
# ============================================================

if [[ -x "$SERVER_DIR/bin/shared_memory" ]]; then
    echo "[INIT] Initializing EQEmu shared memory..."
    cd "$SERVER_DIR"
    "$SERVER_DIR/bin/shared_memory"
else
    echo "[WARNING] shared_memory executable not found."
fi

# ============================================================
# Start container command (Docker CMD)
# ============================================================

echo "[INIT] Starting container command..."

cd "$SERVER_DIR"

if [[ "$#" -eq 0 ]]; then
    echo "[ERROR] No CMD was provided to the entrypoint."
    exit 1
fi

exec "$@"