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

initialize_eqemu() {
    for DIR in logs maps quests shared assets mods import export; do
        mkdir -p "$SERVER_DIR/$DIR"
    done

    for DIR in assets mods; do
        SOURCE="/opt/eqemu/defaults/$DIR"
        TARGET="$SERVER_DIR/$DIR"

        if [[ ! -d "$SOURCE" ]]; then
            echo "[ERROR] Packaged defaults directory is missing: $SOURCE"
            exit 1
        fi

        echo "[INIT] Seeding missing defaults into $TARGET..."
        cp -Rn "$SOURCE/." "$TARGET/"
    done

    if [[ ! -f "$SERVER_DIR/login.json" ]]; then
        if [[ ! -f /opt/eqemu/defaults/login.json ]]; then
            echo "[ERROR] Packaged Login Server default is missing."
            exit 1
        fi

        echo "[INIT] Seeding default Login Server configuration..."
        cp -n /opt/eqemu/defaults/login.json "$SERVER_DIR/login.json"
    fi

    if [[ -x "/usr/local/bin/initialize-data.sh" ]]; then
        echo "[INIT] Initializing EQEmu data..."
        /usr/local/bin/initialize-data.sh
    fi

    if [[ -x "$SERVER_DIR/bin/shared_memory" ]]; then
        echo "[INIT] Initializing EQEmu shared memory..."
        cd "$SERVER_DIR"
        "$SERVER_DIR/bin/shared_memory"
    else
        echo "[WARNING] shared_memory executable not found."
    fi
}

start_container_command() {
    echo "[INIT] Starting container command..."
    cd "$SERVER_DIR"

    if [[ "$#" -eq 0 ]]; then
        echo "[ERROR] No CMD was provided to the entrypoint."
        exit 1
    fi

    exec "$@"
}

# ============================================================
# Validate runtime settings
# ============================================================

if ! [[ "$PUID" =~ ^[0-9]+$ ]]; then
    echo "[ERROR] PUID must be numeric: $PUID"
    exit 1
fi

if [[ "$PUID" -eq 0 ]]; then
    echo "[ERROR] PUID must be non-zero so EQEmu services do not run as root."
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
    if [[ -f "$SERVER_DIR/login.json" ]]; then
        chown "$PUID:$PGID" "$SERVER_DIR/login.json"
    fi

    # --------------------------------------------------------
    # Ensure data directories exist and have correct ownership
    # --------------------------------------------------------

    for DIR in logs maps quests shared assets mods import export; do

        TARGET="$SERVER_DIR/$DIR"

        if [[ -d "$TARGET" ]]; then
            # Existing bind mounts need ownership adjusted before EQEmu starts.
            chown "$PUID:$PGID" "$TARGET"

            if [[ "$FIX_PERMISSIONS" == "true" ]]; then
                echo "[INIT] Recursively fixing permissions: $TARGET"
                chown -R "$PUID:$PGID" "$TARGET"
            fi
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

    for DIR in logs maps quests shared assets mods import export; do
        if [[ -d "$SERVER_DIR/$DIR" ]]; then
            stat -c '%n %u:%g %a' "$SERVER_DIR/$DIR"
        fi
    done

    # Initialize application data as EQEmu, then leave Supervisor
    # running as root so it can open Docker log streams and drop
    # each managed program to the configured EQEmu account.
    umask "$UMASK"
    echo "[INIT] Initializing data as $EQEMU_USER ($PUID:$PGID)..."
    gosu "$EQEMU_USER" "$0" --initialize-only
    start_container_command "$@"

fi

# ============================================================
# Non-root initialization
# ============================================================

umask "$UMASK"

echo "[INIT] Running as:"
id

if [[ "$(id -u)" != "$PUID" || "$(id -g)" != "$PGID" ]]; then
    echo "[ERROR] Entrypoint is not running with the requested PUID/PGID ($PUID:$PGID)."
    exit 1
fi

echo "[INIT] Effective umask: $(umask)"

if [[ "${1:-}" == "--initialize-only" ]]; then
    initialize_eqemu
    exit 0
fi

initialize_eqemu
start_container_command "$@"