#!/bin/bash
set -Eeuo pipefail

#############################################
# EQEmu Entrypoint
#############################################

SERVER_DIR="/home/eqemu/server"
EQEMU_USER="eqemu"
EQEMU_GROUP="eqemu"

# Runtime identity
PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
UMASK="${UMASK:-022}"

# Recursively repair existing ownership when enabled.
FIX_PERMISSIONS="${FIX_PERMISSIONS:-false}"


#############################################
# Seed Missing Configuration Files
#############################################
seed_file() {
    local SOURCE="$1"
    local TARGET="$2"

    if [[ -f "$TARGET" ]]; then
        echo "[INIT] Configuration already exists: $(basename "$TARGET")"
        return 0
    fi

    if [[ ! -s "$SOURCE" ]]; then
        echo "[ERROR] Default configuration missing or empty: $SOURCE"
        return 1
    fi

    echo "[INIT] Seeding configuration: $(basename "$TARGET")"

    cp "$SOURCE" "$TARGET"

    echo "[INIT] Created: $TARGET"
}


#############################################
# Prepare Server Directory Ownership
#############################################
prepare_directory_ownership() {

    echo "[INIT] Preparing server directory ownership..."

    # These are the directories that may be individual
    # Unraid bind mounts or writable server directories.
    local DIRECTORIES=(
        "$SERVER_DIR"
        "$SERVER_DIR/assets"
        "$SERVER_DIR/assets/patches"
        "$SERVER_DIR/assets/opcodes"
        "$SERVER_DIR/mods"
        "$SERVER_DIR/maps"
        "$SERVER_DIR/quests"
        "$SERVER_DIR/quests/plugins"
        "$SERVER_DIR/quests/lua_modules"
        "$SERVER_DIR/logs"
        "$SERVER_DIR/shared"
        "$SERVER_DIR/import"
        "$SERVER_DIR/export"
        "/opt/eqemu/defaults"
        "/opt/eqemu/defaults/assets/opcodes"
        "/opt/eqemu/defaults/assets/patches"
        "/opt/eqemu/defaults/mods"
        "/opt/eqemu/defaults/database"
    )

    for DIR in "${DIRECTORIES[@]}"; do

        if [[ -d "$DIR" ]]; then

            echo "[INIT] Setting directory ownership: $DIR"

            # Change only the directory itself.
            # Existing contents are not recursively changed.
            chown "$PUID:$PGID" "$DIR"

        fi

    done

    echo "[INIT] Directory ownership preparation completed."
}


#############################################
# Initialize EQEmu
#############################################
initialize_eqemu() {

    # Seed Default Directories
    for DIR in assets mods; do
        SOURCE="/opt/eqemu/defaults/$DIR"
        TARGET="$SERVER_DIR/$DIR"

        if [[ ! -d "$SOURCE" ]]; then
            echo "[ERROR] Packaged defaults directory missing: $SOURCE"
            return 1
        fi

        echo "[INIT] Seeding missing defaults: $DIR"

        cp -Rn "$SOURCE/." "$TARGET/"
    done

    # Seed Configuration Files
    seed_file \
        "/opt/eqemu/defaults/login.json" \
        "$SERVER_DIR/login.json"

    seed_file \
        "/opt/eqemu/defaults/eqemu_config.json" \
        "$SERVER_DIR/eqemu_config.json"

    # Initialize Server Data
    if [[ -x "/usr/local/bin/initialize-data.sh" ]]; then
        echo "[INIT] Initializing EQEmu data..."
        /usr/local/bin/initialize-data.sh
    else
        echo "[WARNING] initialize-data.sh not found or not executable."
    fi

    # Initialize Shared Memory
    if [[ -x "$SERVER_DIR/bin/shared_memory" ]]; then
        echo "[INIT] Initializing EQEmu shared memory..."

        cd "$SERVER_DIR"
        "$SERVER_DIR/bin/shared_memory"
    else
        echo "[WARNING] shared_memory executable not found."
    fi

    echo "[INIT] EQEmu initialization completed."
}


#############################################
# Start Container Command
#############################################
start_container_command() {
    echo "[INIT] Starting container command..."

    cd "$SERVER_DIR"

    if [[ "$#" -eq 0 ]]; then
        echo "[ERROR] No CMD was provided to the entrypoint."
        exit 1
    fi

    # Supervisor starts as root.
    # Individual EQEmu services drop privileges through
    # their respective user=eqemu Supervisor settings.
    exec "$@"
}


#############################################
# Validate Runtime Settings
#############################################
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


#############################################
# Non-Root Initialization Mode
#############################################
# This mode is called by the root entrypoint
# through gosu to initialize files as eqemu.
#############################################
if [[ "$(id -u)" -ne 0 ]]; then

    if [[ "${1:-}" != "--initialize-only" ]]; then
        echo "[ERROR] Entrypoint must start as root."
        echo "[ERROR] Non-root execution is only supported for initialization."
        exit 1
    fi

    if [[ "$(id -u)" != "$PUID" || "$(id -g)" != "$PGID" ]]; then
        echo "[ERROR] Initialization is not running with requested PUID/PGID ($PUID:$PGID)."
        exit 1
    fi

    echo "[INIT] Running initialization as:"
    id

    umask "$UMASK"
    echo "[INIT] Effective umask: $(umask)"

    initialize_eqemu

    echo "[INIT] Initialization-only mode completed."
    exit 0
fi


#############################################
# Root Initialization
#############################################
echo "[INIT] Configuring EQEmu runtime identity..."
echo "[INIT] PUID=$PUID PGID=$PGID UMASK=$UMASK"


#############################################
# Configure EQEmu Group
#############################################
if ! getent group "$EQEMU_GROUP" >/dev/null 2>&1; then

    # Avoid creating a duplicate GID if another group
    # already owns the requested numeric GID.
    EXISTING_GROUP="$(getent group "$PGID" || true)"

    if [[ -n "$EXISTING_GROUP" ]]; then
        EXISTING_GROUP_NAME="${EXISTING_GROUP%%:*}"
        echo "[INIT] GID $PGID already belongs to group $EXISTING_GROUP_NAME."
        echo "[INIT] Using existing group for EQEmu."

        EQEMU_GROUP="$EXISTING_GROUP_NAME"
    else
        groupadd --gid "$PGID" "$EQEMU_GROUP"
    fi

else

    CURRENT_GID="$(getent group "$EQEMU_GROUP" | cut -d: -f3)"

    if [[ "$CURRENT_GID" != "$PGID" ]]; then

        EXISTING_GROUP="$(getent group "$PGID" || true)"

        if [[ -n "$EXISTING_GROUP" ]]; then
            EXISTING_GROUP_NAME="${EXISTING_GROUP%%:*}"
            echo "[INIT] GID $PGID already belongs to $EXISTING_GROUP_NAME."

            EQEMU_GROUP="$EXISTING_GROUP_NAME"
        else
            groupmod --gid "$PGID" "$EQEMU_GROUP"
        fi
    fi
fi


#############################################
# Configure EQEmu User
#############################################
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


#############################################
# Optional Permission Repair
#############################################

if [[ "$FIX_PERMISSIONS" == "true" ]]; then

    echo "[INIT] FIX_PERMISSIONS enabled."
    echo "[INIT] Recursively fixing server ownership..."

    chown -R "$PUID:$PGID" "$SERVER_DIR"

    echo "[INIT] Server ownership repair completed."

else

    echo "[INIT] FIX_PERMISSIONS disabled."
    echo "[INIT] Preparing directory ownership without recursive changes."

    prepare_directory_ownership

fi


#############################################
# Display Runtime Identity
#############################################
echo "[INIT] Runtime identity configured:"
id "$EQEMU_USER"


#############################################
# Initialize Application as EQEmu
#############################################
umask "$UMASK"

echo "[INIT] Initializing data as $EQEMU_USER ($PUID:$PGID)..."

gosu "$EQEMU_USER" "$0" --initialize-only


#############################################
# Start Container Command as Root
#############################################
echo "[INIT] Initialization finished."
echo "[INIT] Supervisor will run as root."
echo "[INIT] EQEmu services will run as $EQEMU_USER."

start_container_command "$@"