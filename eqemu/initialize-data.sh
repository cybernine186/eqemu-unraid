#!/bin/bash
set -euo pipefail

SERVER_DIR="/home/eqemu/server"


# Execute a MariaDB command
#
# Arguments:
#   1. Host
#   2. Port
#   3. Username
#   4. Password
#   5. Database
#   6+. MariaDB command arguments
#
mariadb_exec() {
    local DB_HOST="$1"
    local DB_PORT="$2"
    local DB_USER="$3"
    local DB_PASSWORD="$4"
    local DB_NAME="$5"

    shift 5

    MYSQL_PWD="$DB_PASSWORD" mariadb \
        --protocol=TCP \
        -h "$DB_HOST" \
        -P "$DB_PORT" \
        -u "$DB_USER" \
        "$DB_NAME" \
        "$@"
}


#############################################
# Initialize Git Repo
#############################################
initialize_repo() {
    local NAME="$1"
    local REPO="$2"
    local DESTINATION="$3"
    local CURRENT_REPO=""

    echo
    echo "#############################################"
    echo "# Initialize Repo: $NAME"
    echo "#############################################"

    echo ""
    echo "[INIT] Checking $NAME..."
    echo "[INIT] Repo: $REPO"

    # Repository already exists
    if git -C "$DESTINATION" rev-parse --is-inside-work-tree >/dev/null 2>&1; then

        CURRENT_REPO=$(git -C "$DESTINATION" remote get-url origin) || {
            echo "[ERROR] Unable to determine existing $NAME repository URL."
            return 1
        }

        # Repository URL has changed
        if [[ "$CURRENT_REPO" != "$REPO" ]]; then

            echo "[WARNING] The $NAME repository URL has changed."
            echo "[WARNING] Existing repository: $CURRENT_REPO"
            echo "[WARNING] New repository:      $REPO"
            echo "[WARNING] Removing existing repository and downloading the new one..."

            if ! find "$DESTINATION" -mindepth 1 -exec rm -rf -- {} +; then
                echo "[ERROR] Failed to remove existing $NAME repository."
                return 1
            fi

            mkdir -p "$(dirname "$DESTINATION")"

            if ! git clone "$REPO" "$DESTINATION"; then
                echo "[ERROR] Failed to clone new $NAME repository."
                return 1
            fi

            echo "[INIT] Successfully initialized $NAME from the new repository."

        else

            echo "[INIT] Existing repository found: $NAME"
            echo "[INIT] Checking GitHub for updates..."

            git -C "$DESTINATION" fetch --prune origin

            # Update only when a fast-forward is possible
            git -C "$DESTINATION" merge --ff-only '@{u}'

            echo "[INIT] $NAME is up to date."

        fi

    # Directory does not exist or is empty
    elif [[ ! -d "$DESTINATION" ]] || \
         [[ -z "$(find "$DESTINATION" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then

        echo "[INIT] Downloading $NAME..."

        mkdir -p "$(dirname "$DESTINATION")"

        if ! git clone "$REPO" "$DESTINATION"; then
            echo "[ERROR] Failed to clone $NAME repository."
            return 1
        fi

        echo "[INIT] Successfully initialized $NAME."

    else
        echo "[ERROR] $NAME directory exists but is not a Git repository."
        echo "[ERROR] Refusing to overwrite existing data: $DESTINATION"
        return 1
    fi
}

#############################################
# Generic JSON Configuration
#############################################
configure_json() {

    local CONFIG="$1"
    local PREFIX="$2"
    local LABEL="$3"
    local TEMP_FILE

    echo
    echo "#############################################"
    echo "# ${LABEL} Configuration"
    echo "#############################################"

    if [[ -z "$CONFIG" || -z "$PREFIX" || -z "$LABEL" ]]; then
        echo "[ERROR] configure_json requires: file, prefix, and label."
        return 1
    fi

    if [[ ! -f "$CONFIG" ]]; then
        echo "[ERROR] Configuration file not found: $CONFIG"
        return 1
    fi

    echo "[INIT] Applying environment configuration..."
    echo "[INIT] Environment prefix: ${PREFIX}"

    TEMP_FILE=$(mktemp "${CONFIG}.XXXXXX") || {
        echo "[ERROR] Could not create temporary configuration file."
        return 1
    }

    if ! jq \
        --arg prefix "$PREFIX" \
        '
        reduce (
            env
            | to_entries[]
            | select(
                (.key | startswith($prefix))
                and (.key | length > ($prefix | length))
            )
        ) as $entry
        (
            .;

            (
                $entry.key[($prefix | length):]
                | split("__")
                | map(ascii_downcase)
            ) as $path

            | setpath($path; $entry.value)
        )
        ' "$CONFIG" > "$TEMP_FILE"; then

        echo "[ERROR] Failed to generate ${LABEL} configuration."
        rm -f "$TEMP_FILE"
        return 1
    fi

    # Validate generated JSON.
    if ! jq empty "$TEMP_FILE"; then
        echo "[ERROR] Generated ${LABEL} configuration is invalid."
        rm -f "$TEMP_FILE"
        return 1
    fi

    # Replace original configuration.
    if ! mv "$TEMP_FILE" "$CONFIG"; then
        echo "[ERROR] Failed to replace ${LABEL} configuration."
        rm -f "$TEMP_FILE"
        return 1
    fi

    echo "[INIT] ${LABEL} configuration updated successfully."
    echo "[INIT] Configuration: ${CONFIG}"

    return 0
}


#############################################
# Initialize Database From Schema
#############################################
initialize_database() {

    if [[ "$#" -lt 9 ]]; then
        echo "[ERROR] initialize_database requires at least 9 arguments."
        echo "[ERROR] Usage: initialize_database <name> <enabled> <schema> <host> <port> <user> <password> <database> <table1> [table2...]"
        return 1
    fi

    local DB_LABEL="$1"
    local SERVICE_ENABLED="$2"
    local SCHEMA_FILE="$3"
    local DB_HOST="$4"
    local DB_PORT="$5"
    local DB_USER="$6"
    local DB_PASSWORD="$7"
    local DB_NAME="$8"

    shift 8

    local REQUIRED_TABLES=("$@")
    local REQUIRED_COUNT="${#REQUIRED_TABLES[@]}"
    local TABLE_COUNT
    local TABLE_LIST=""
    local TABLE
    local EXISTS

    echo
    echo "#############################################"
    echo "# Initialize ${DB_LABEL} Database"
    echo "#############################################"

    # Check whether the associated service is enabled.
    if [[ "$SERVICE_ENABLED" != "true" ]]; then
        echo "[INIT] ${DB_LABEL} database initialization skipped."
        echo "[INIT] ${DB_LABEL} service is disabled."
        return 0
    fi

    # Validate database host.
    if [[ -z "$DB_HOST" ]]; then
        echo "[INIT] ${DB_LABEL} database initialization skipped."
        echo "[INIT] ${DB_LABEL} database host is not configured."
        return 0
    fi

    # Validate and build SQL table list.
    for TABLE in "${REQUIRED_TABLES[@]}"; do

        if [[ ! "$TABLE" =~ ^[a-zA-Z0-9_]+$ ]]; then
            echo "[ERROR] Invalid table name: $TABLE"
            return 1
        fi

        if [[ -n "$TABLE_LIST" ]]; then
            TABLE_LIST+=", "
        fi

        TABLE_LIST+="'${TABLE}'"

    done

    # Check existing database schema.
    echo "[INIT] Checking ${DB_LABEL} database schema..."

    TABLE_COUNT=$(mariadb_exec \
        "$DB_HOST" \
        "$DB_PORT" \
        "$DB_USER" \
        "$DB_PASSWORD" \
        "$DB_NAME" \
        -Nse "SELECT COUNT(*)
              FROM information_schema.tables
              WHERE table_schema = DATABASE()
              AND table_name IN (${TABLE_LIST})") || {
        echo "[ERROR] Unable to check ${DB_LABEL} database tables."
        return 1
    }

    if [[ ! "$TABLE_COUNT" =~ ^[0-9]+$ ]]; then
        echo "[ERROR] Invalid table count returned for ${DB_LABEL}: $TABLE_COUNT"
        return 1
    fi

    # Skip import when all required tables exist.
    if [[ "$TABLE_COUNT" -eq "$REQUIRED_COUNT" ]]; then
        echo "[INIT] ${DB_LABEL} schema already exists (${TABLE_COUNT}/${REQUIRED_COUNT} tables). Skipping."
        return 0
    fi

    echo "[INIT] ${DB_LABEL} schema is incomplete (${TABLE_COUNT}/${REQUIRED_COUNT} tables)."

    # Acquire SQL file only when an import is necessary.
    if [[ ! -s "$SCHEMA_FILE" ]]; then
        echo "[INIT] Required SQL file is missing: $SCHEMA_FILE"
        echo "[INIT] Acquiring database SQL files because an import is required..."

        if ! acquire_database "$SCHEMA_FILE"; then
            echo "[ERROR] Unable to acquire SQL schema for ${DB_LABEL}."
            return 1
        fi
    fi

    if [[ ! -s "$SCHEMA_FILE" ]]; then
        echo "[ERROR] SQL file is missing or empty after acquisition: $SCHEMA_FILE"
        return 1
    fi

    # Import schema.
    echo "[DATABASE] Importing: $(basename "$SCHEMA_FILE")"

    if ! mariadb_exec \
        "$DB_HOST" \
        "$DB_PORT" \
        "$DB_USER" \
        "$DB_PASSWORD" \
        "$DB_NAME" < "$SCHEMA_FILE"; then

        echo "[ERROR] SQL import failed: $SCHEMA_FILE"
        return 1
    fi

    echo "[DATABASE] Successfully imported: $(basename "$SCHEMA_FILE")"

    # Verify required tables after import.
    echo "[INIT] Verifying ${DB_LABEL} database schema..."

    TABLE_COUNT=$(mariadb_exec \
        "$DB_HOST" \
        "$DB_PORT" \
        "$DB_USER" \
        "$DB_PASSWORD" \
        "$DB_NAME" \
        -Nse "SELECT COUNT(*)
              FROM information_schema.tables
              WHERE table_schema = DATABASE()
              AND table_name IN (${TABLE_LIST})") || {
        echo "[ERROR] Unable to verify ${DB_LABEL} database tables."
        return 1
    }

    if [[ ! "$TABLE_COUNT" =~ ^[0-9]+$ ]] || [[ "$TABLE_COUNT" -ne "$REQUIRED_COUNT" ]]; then

        echo "[ERROR] ${DB_LABEL} schema verification failed."
        echo "[ERROR] Expected ${REQUIRED_COUNT} tables, found ${TABLE_COUNT:-unknown}."

        for TABLE in "${REQUIRED_TABLES[@]}"; do

            EXISTS=$(mariadb_exec \
                "$DB_HOST" \
                "$DB_PORT" \
                "$DB_USER" \
                "$DB_PASSWORD" \
                "$DB_NAME" \
                -Nse "SELECT COUNT(*)
                      FROM information_schema.tables
                      WHERE table_schema = DATABASE()
                      AND table_name = '${TABLE}'") || return 1

            if [[ "$EXISTS" -eq 0 ]]; then
                echo "[ERROR] Missing table: ${TABLE}"
            fi

        done

        return 1
    fi

    echo "[INIT] ${DB_LABEL} database initialization completed successfully."
    echo "[INIT] Verified ${TABLE_COUNT}/${REQUIRED_COUNT} required tables."

    return 0
}


#############################################
# Acquire Database SQL Files
#############################################
acquire_database() (

    local REQUESTED_SCHEMA="${1##*/}"

    echo
    echo "#############################################"
    echo "# Acquire Database SQL Files"
    echo "#############################################"

    local URL=${EQEMU_DATABASE_URL:-https://db.eqemu.dev/latest}
    local DEFAULTS_DIR="/opt/eqemu/defaults/database"

    local SQL_FILES=(
        "create_tables_content.sql"
        "create_tables_login.sql"
        "create_tables_player.sql"
        "create_tables_state.sql"
        "create_tables_system.sql"
    )

    local FILE
    local SQL_FILE
    local TEMP_DIR
    local MISSING_FILES=()

    if [[ -z "$REQUESTED_SCHEMA" ]]; then
        echo "[ERROR] acquire_database requires the missing SQL schema filename."
        return 1
    fi

    if [[ ! " ${SQL_FILES[*]} " =~ " ${REQUESTED_SCHEMA} " ]]; then
        echo "[ERROR] Schema is not supplied by the PEQ database archive: ${REQUESTED_SCHEMA}"
        return 1
    fi

    # Ensure defaults directory exists
    mkdir -p "$DEFAULTS_DIR" || {
        echo "[ERROR] Unable to create defaults directory: $DEFAULTS_DIR"
        return 1
    }

    # Check which SQL files are missing
    for FILE in "${SQL_FILES[@]}"; do

        if [[ -s "$DEFAULTS_DIR/$FILE" ]]; then
            echo "[INIT] EQEmu SQL file already acquired: $FILE"
        else
            echo "[INIT] EQEmu SQL file missing: $FILE"
            MISSING_FILES+=("$FILE")
        fi

    done

    # All files already acquired
    if [[ ${#MISSING_FILES[@]} -eq 0 ]]; then
        echo "[INIT] All EQEmu database SQL files are already available."
        echo "[INIT] Skipping download."
        return 0
    fi

    # Create temporary directory
    TEMP_DIR="$(mktemp -d)" || {
        echo "[ERROR] Unable to create temporary directory."
        return 1
    }

    trap 'rm -rf -- "$TEMP_DIR"' EXIT

    # Download EQEmu database archive
    echo "[INIT] Downloading EQEmu database archive..."
    echo "[DOWNLOAD] $URL"

    mkdir -p "$TEMP_DIR" || {
        echo "[ERROR] Unable to create download directory: $TEMP_DIR"
        return 1
    }

    if ! curl -fSL \
        --retry 3 \
        --retry-delay 5 \
        --connect-timeout 15 \
        "$URL" \
        -o "$TEMP_DIR/database.zip"; then

        rm -f "$TEMP_DIR/database.zip"
        echo "[ERROR] Download failed: $URL"
        echo "[ERROR] Failed to download EQEmu database archive."
        return 1
    fi

    if [[ ! -s "$TEMP_DIR/database.zip" ]]; then
        rm -f "$TEMP_DIR/database.zip"
        echo "[ERROR] Downloaded EQEmu database archive is empty."
        return 1
    fi

    echo "[DOWNLOAD] Download completed: $TEMP_DIR/database.zip"

    # Validate archive
    echo "[INIT] Validating EQEmu database archive..."

    if ! unzip -tq "$TEMP_DIR/database.zip"; then
        echo "[ERROR] EQEmu database archive is invalid."
        return 1
    fi

    # Extract archive
    mkdir -p "$TEMP_DIR/extracted"

    if ! unzip -q "$TEMP_DIR/database.zip" \
        -d "$TEMP_DIR/extracted"; then

        echo "[ERROR] Failed to extract EQEmu database archive."
        return 1
    fi

    # Copy missing SQL files into defaults directory
    for FILE in "${MISSING_FILES[@]}"; do

        SQL_FILE=$(find "$TEMP_DIR/extracted" \
            -type f \
            -name "$FILE" \
            -print \
            -quit)

        if [[ -z "$SQL_FILE" || ! -s "$SQL_FILE" ]]; then
            echo "[ERROR] Required SQL file missing or empty in archive: $FILE"
            return 1
        fi

        echo "[INIT] Acquiring SQL file: $FILE"

        if ! cp -v -- "$SQL_FILE" "$DEFAULTS_DIR/$FILE"; then
            echo "[ERROR] Failed to save SQL file: $FILE"
            echo "[ERROR] Destination directory permissions:"
            ls -ld "$DEFAULTS_DIR"
            return 1
        fi

    done

    # Verify all required SQL files
    for FILE in "${SQL_FILES[@]}"; do

        if [[ ! -s "$DEFAULTS_DIR/$FILE" ]]; then
            echo "[ERROR] EQEmu SQL file verification failed: $FILE"
            return 1
        fi

    done

    echo "[INIT] All EQEmu database SQL files acquired successfully."
    echo "[INIT] SQL files stored in: $DEFAULTS_DIR"

    return 0
)


#############################################
# Initialize System Database
#############################################
initialize_system_database() {

    initialize_database \
        "EQEmu System" \
		"true" \
        "/opt/eqemu/defaults/database/create_tables_system.sql" \
        "${EQEMU_CFG__SERVER__DATABASE__HOST:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__PORT:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__USERNAME:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__PASSWORD:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__DB:-}" \
        chatchannels
}


#############################################
# Initialize Player Database
#############################################
initialize_player_database() {

    initialize_database \
        "EQEmu Player" \
        "true" \
        "/opt/eqemu/defaults/database/create_tables_player.sql" \
        "${EQEMU_CFG__SERVER__DATABASE__HOST:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__PORT:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__USERNAME:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__PASSWORD:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__DB:-}" \
        account
}


#############################################
# Initialize State Database
#############################################
initialize_state_database() {

    initialize_database \
        "EQEmu State" \
        "true" \
        "/opt/eqemu/defaults/database/create_tables_state.sql" \
        "${EQEMU_CFG__SERVER__DATABASE__HOST:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__PORT:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__USERNAME:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__PASSWORD:-}" \
        "${EQEMU_CFG__SERVER__DATABASE__DB:-}" \
        buyer
}


#############################################
# Initialize Content Database
#############################################
initialize_content_database() {

    local DB_HOST="${EQEMU_CFG__SERVER__CONTENT_DATABASE__HOST:-${EQEMU_CFG__SERVER__DATABASE__HOST:-}}"
    local DB_PORT="${EQEMU_CFG__SERVER__CONTENT_DATABASE__PORT:-${EQEMU_CFG__SERVER__DATABASE__PORT:-}}"
    local DB_USER="${EQEMU_CFG__SERVER__CONTENT_DATABASE__USERNAME:-${EQEMU_CFG__SERVER__DATABASE__USERNAME:-}}"
    local DB_PASSWORD="${EQEMU_CFG__SERVER__CONTENT_DATABASE__PASSWORD:-${EQEMU_CFG__SERVER__DATABASE__PASSWORD:-}}"
    local DB_NAME="${EQEMU_CFG__SERVER__CONTENT_DATABASE__DB:-${EQEMU_CFG__SERVER__DATABASE__DB:-}}"

    initialize_database \
        "EQEmu Content" \
        "true" \
        "/opt/eqemu/defaults/database/create_tables_content.sql" \
        "$DB_HOST" \
        "$DB_PORT" \
        "$DB_USER" \
        "$DB_PASSWORD" \
        "$DB_NAME" \
        zone
}


#############################################
# Initialize QueryServ Database
#############################################
initialize_queryserv_database() {

	initialize_database \
		"EQEmu QueryServ" \
		"${EQEMU_ENABLE_QUERYSERV:-false}" \
		"/opt/eqemu/defaults/database/create_tables_queryserv.sql" \
		"${EQEMU_CFG__SERVER__QS_DATABASE__HOST:-}" \
		"${EQEMU_CFG__SERVER__QS_DATABASE__PORT:-}" \
		"${EQEMU_CFG__SERVER__QS_DATABASE__USERNAME:-}" \
		"${EQEMU_CFG__SERVER__QS_DATABASE__PASSWORD:-}" \
		"${EQEMU_CFG__SERVER__QS_DATABASE__DB:-}" \
		player_event_aa_purchase \
		player_event_killed_npc \
		player_event_killed_named_npc \
		player_event_killed_raid_npc \
		player_event_log_settings \
		player_event_logs \
		player_event_loot_items \
		player_event_merchant_purchase \
		player_event_merchant_sell \
		player_event_npc_handin \
		player_event_npc_handin_entries \
		player_event_speech \
		player_event_trade \
		player_event_trade_entries
}


#############################################
# Initialize Login Server Database
#############################################
initialize_login_database() {

	initialize_database \
		"EQEmu Login" \
		"${EQEMU_ENABLE_LOGIN_SERVER:-false}" \
		"/opt/eqemu/defaults/database/create_tables_login.sql" \
		"${EQEMU_LOGIN_CFG__DATABASE__HOST:-}" \
		"${EQEMU_LOGIN_CFG__DATABASE__PORT:-}" \
		"${EQEMU_LOGIN_CFG__DATABASE__USER:-}" \
		"${EQEMU_LOGIN_CFG__DATABASE__PASSWORD:-}" \
		"${EQEMU_LOGIN_CFG__DATABASE__DB:-}" \
		login_accounts \
		login_server_admins \
		login_server_list_types \
		login_world_servers \
		login_api_tokens
}


# #############################################
# Initialize or update repositories
# #############################################

initialize_repo \
    "Maps" \
    "${EQEMU_LINK_MAPS:-https://github.com/EQEmu/maps.git}" \
    "$SERVER_DIR/maps"

initialize_repo \
    "Quests" \
    "${EQEMU_LINK_QUESTS:-https://github.com/ProjectEQ/projecteqquests.git}" \
    "$SERVER_DIR/quests"

configure_json \
    "$SERVER_DIR/eqemu_config.json" \
    "EQEMU_CFG__" \
    "EQEmu Server" || exit 1

configure_json \
    "$SERVER_DIR/login.json" \
    "EQEMU_LOGIN_CFG__" \
    "Login Server" || exit 1


initialize_system_database || exit 1

initialize_player_database || exit 1

initialize_state_database || exit 1

initialize_content_database || exit 1

initialize_queryserv_database || exit 1

initialize_login_database || exit 1

echo ""
echo "[INIT] Game data initialization complete."
