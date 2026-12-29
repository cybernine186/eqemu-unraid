#!/bin/bash
set -euo pipefail

SERVER_DIR="/home/eqemu/server"


#############################################
# Common Utility Functions
#############################################

# Download a file
download_file() {
    local URL="$1"
    local DESTINATION="$2"
    local DEST_DIR

    DEST_DIR="$(dirname "$DESTINATION")"

    echo "[DOWNLOAD] $URL"

    mkdir -p "$DEST_DIR"

    if ! curl -fSL \
        --retry 3 \
        --retry-delay 5 \
        --connect-timeout 15 \
        "$URL" \
        -o "$DESTINATION"; then

        rm -f "$DESTINATION"
        echo "[ERROR] Download failed: $URL"
        return 1
    fi

    if [[ ! -s "$DESTINATION" ]]; then
        rm -f "$DESTINATION"
        echo "[ERROR] Downloaded file is empty: $DESTINATION"
        return 1
    fi

    echo "[DOWNLOAD] Download completed: $DESTINATION"
}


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


# Import an SQL file into a MariaDB database
#
# Arguments:
#   1. SQL file
#   2. Host
#   3. Port
#   4. Username
#   5. Password
#   6. Database
#
import_sql() {
    local SQL_FILE="$1"

    shift

    if [[ ! -f "$SQL_FILE" ]]; then
        echo "[ERROR] SQL file not found: $SQL_FILE"
        return 1
    fi

    if [[ ! -s "$SQL_FILE" ]]; then
        echo "[ERROR] SQL file is empty: $SQL_FILE"
        return 1
    fi

    echo "[DATABASE] Importing: $(basename "$SQL_FILE")"

    if ! mariadb_exec "$@" < "$SQL_FILE"; then
        echo "[ERROR] SQL import failed: $SQL_FILE"
        return 1
    fi

    echo "[DATABASE] Successfully imported: $(basename "$SQL_FILE")"
}


initialize_repo() {
    local NAME="$1"
    local REPO="$2"
    local DESTINATION="$3"
	
    echo
    echo "#############################################"
    echo "# Initialize Repo: $NAME"
    echo "#############################################"

    echo ""
    echo "[INIT] Checking $NAME..."

    # Repository already exists
    if git -C "$DESTINATION" rev-parse --is-inside-work-tree >/dev/null 2>&1; then

        echo "[INIT] Existing repository found: $NAME"
        echo "[INIT] Checking GitHub for updates..."

        git -C "$DESTINATION" fetch --prune origin

        # Update only when a fast-forward is possible
        git -C "$DESTINATION" merge --ff-only '@{u}'

        echo "[INIT] $NAME is up to date."

    # Directory does not exist or is empty
    elif [[ ! -d "$DESTINATION" ]] || \
         [[ -z "$(find "$DESTINATION" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then

        echo "[INIT] Downloading $NAME..."

        mkdir -p "$(dirname "$DESTINATION")"

        git clone "$REPO" "$DESTINATION"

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
            ) as $parts

            | ($parts[-1]) as $marker

            | (
                if (
                    ["BOOL", "NUMBER", "JSON"]
                    | index($marker)
                ) != null
                then $parts[0:-1]
                else $parts
                end
                | map(ascii_downcase)
            ) as $path

            | (
                if $marker == "BOOL" then

                    if $entry.value == "true" then
                        true
                    elif $entry.value == "false" then
                        false
                    else
                        error(
                            "Invalid boolean value for "
                            + $entry.key
                            + ": "
                            + $entry.value
                        )
                    end

                elif $marker == "NUMBER" then

                    try (
                        $entry.value | tonumber
                    ) catch (
                        error(
                            "Invalid numeric value for "
                            + $entry.key
                            + ": "
                            + $entry.value
                        )
                    )

                elif $marker == "JSON" then

                    try (
                        $entry.value | fromjson
                    ) catch (
                        error(
                            "Invalid JSON value for "
                            + $entry.key
                        )
                    )

                else
                    $entry.value
                end
            ) as $value

            | setpath($path; $value)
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
# Initialize PEQ Database
#############################################
initialize_peq_database() (
    echo
    echo "#############################################"
    echo "# Initialize PEQ Database"
    echo "#############################################"

    local URL="https://db.eqemu.dev/latest"

    local DB_HOST="${EQEMU_DB_HOST:-mariadb}"
    local DB_PORT="${EQEMU_DB_PORT:-3306}"
    local DB_USER="${EQEMU_DB_USER:-eqemu}"
    local DB_PASSWORD="${EQEMU_DB_PASSWORD:-}"
    local DB_NAME="${EQEMU_DB_NAME:-peq}"

    local TEMP_DIR
    local SQL_FILE
    local TABLE_EXISTS

    local SQL_FILES=(
        "create_tables_content.sql"
        "create_tables_system.sql"
        "create_tables_state.sql"
        "create_tables_player.sql"
        "create_tables_login.sql"
    )

    local CHECK_TABLES=(
        "zone"
        "chatchannels"
        "buyer"
        "account"
        "login_server_list_types"
    )

    # Temporary directory
    TEMP_DIR="$(mktemp -d)"

    # Automatically clean up when this function exits.
    trap 'rm -rf -- "$TEMP_DIR"' EXIT

    # Identify missing table groups
    local MISSING_FILES=()
    local MISSING_TABLES=()

    for i in "${!SQL_FILES[@]}"; do
        local TABLE="${CHECK_TABLES[$i]}"
        local FILE="${SQL_FILES[$i]}"

        TABLE_EXISTS=$(mariadb_exec \
            "$DB_HOST" \
            "$DB_PORT" \
            "$DB_USER" \
            "$DB_PASSWORD" \
            "$DB_NAME" \
            -Nse "SELECT COUNT(*) FROM information_schema.tables
                  WHERE table_schema = DATABASE()
                  AND table_name = '${TABLE}';")

        if [[ "$TABLE_EXISTS" -eq 1 ]]; then
            echo "[INIT] Table '${TABLE}' exists. Skipping ${FILE}."
        else
            echo "[INIT] Table '${TABLE}' missing. ${FILE} requires import."

            MISSING_FILES+=("$FILE")
            MISSING_TABLES+=("$TABLE")
        fi
    done

    # Nothing to import
    if [[ ${#MISSING_FILES[@]} -eq 0 ]]; then
        echo "[INIT] All five PEQ database table groups exist."
        echo "[INIT] Skipping database download."
        return 0
    fi

    # Download database archive
    echo "[INIT] Downloading PEQ database archive..."

    download_file "$URL" "$TEMP_DIR/peq-latest.zip" || return 1

    # Validate and extract archive
    echo "[INIT] Validating PEQ database archive..."

    if ! unzip -tq "$TEMP_DIR/peq-latest.zip"; then
        echo "[ERROR] PEQ database archive is invalid."
        return 1
    fi

    mkdir -p "$TEMP_DIR/extracted"

    if ! unzip -q "$TEMP_DIR/peq-latest.zip" \
        -d "$TEMP_DIR/extracted"; then

        echo "[ERROR] Failed to extract PEQ database."
        return 1
    fi

    # Verify required SQL files
    local SQL_PATHS=()

    for FILE in "${MISSING_FILES[@]}"; do
        SQL_FILE=$(find "$TEMP_DIR/extracted" \
            -type f \
            -name "$FILE" \
            -print \
            -quit)

        if [[ -z "$SQL_FILE" || ! -s "$SQL_FILE" ]]; then
            echo "[ERROR] Required SQL file missing or empty: $FILE"
            return 1
        fi

        SQL_PATHS+=("$SQL_FILE")
    done

    # Import missing SQL files
    for i in "${!SQL_PATHS[@]}"; do
        FILE="${MISSING_FILES[$i]}"
        TABLE="${MISSING_TABLES[$i]}"
        SQL_FILE="${SQL_PATHS[$i]}"

        echo "[INIT] Importing ${FILE}..."

        if ! import_sql \
            "$SQL_FILE" \
            "$DB_HOST" \
            "$DB_PORT" \
            "$DB_USER" \
            "$DB_PASSWORD" \
            "$DB_NAME"; then

            echo "[ERROR] Failed importing ${FILE}."
            return 1
        fi

        # Verify import
        TABLE_EXISTS=$(mariadb_exec \
            "$DB_HOST" \
            "$DB_PORT" \
            "$DB_USER" \
            "$DB_PASSWORD" \
            "$DB_NAME" \
            -Nse "SELECT COUNT(*) FROM information_schema.tables
                  WHERE table_schema = DATABASE()
                  AND table_name = '${TABLE}';")

        if [[ "$TABLE_EXISTS" -ne 1 ]]; then
            echo "[ERROR] Import completed but expected table '${TABLE}' was not found."
            return 1
        fi

        echo "[INIT] Successfully imported ${FILE}."
    done

    echo "[INIT] PEQ database initialization completed."
)


#############################################
# Initialize EQEmu Login Server Database
#############################################
initialize_login_database() {
    echo
    echo "#############################################"
    echo "# Initialize EQEmu Login Server Database"
    echo "#############################################"
	
	
    local SCHEMA_FILE="/ops/eqemu/defaults/login_schema.sql"

    local DB_HOST="${EQEMU_LOGIN_DB_HOST:-mariadb}"
    local DB_PORT="${EQEMU_LOGIN_DB_PORT:-3306}"
    local DB_USER="${EQEMU_LOGIN_DB_USER:-eqemu}"
    local DB_PASSWORD="${EQEMU_LOGIN_DB_PASSWORD:-eqemu}"
    local DB_NAME="${EQEMU_LOGIN_DB_NAME:-peq}"

    local TABLE_COUNT

    echo
    echo "#############################################"
    echo "# Login Server Database Initialization"
    echo "#############################################"

    # Check existing schema
    TABLE_COUNT=$(mariadb_exec \
        "$DB_HOST" \
        "$DB_PORT" \
        "$DB_USER" \
        "$DB_PASSWORD" \
        "$DB_NAME" \
        -Nse "SELECT COUNT(*) FROM information_schema.tables
              WHERE table_schema = DATABASE()
              AND table_name IN (
                  'login_accounts',
                  'login_server_admins',
                  'login_server_list_types',
                  'login_world_servers',
                  'login_api_tokens'
              )")

    if [[ "$TABLE_COUNT" -eq 5 ]]; then
        echo "[INIT] Login Server schema already exists. Skipping."
        return 0
    fi

    # Import schema
    echo "[INIT] Initializing Login Server database..."

    import_sql \
        "$SCHEMA_FILE" \
        "$DB_HOST" \
        "$DB_PORT" \
        "$DB_USER" \
        "$DB_PASSWORD" \
        "$DB_NAME" || return 1

    echo "[INIT] Login Server database initialization completed."

    return 0
}


# #############################################
# Initialize or update repositories
# #############################################

initialize_repo \
    "Maps" \
    "https://github.com/EQEmu/maps.git" \
    "$SERVER_DIR/maps"

initialize_repo \
    "Quests" \
    "https://github.com/ProjectEQ/projecteqquests.git" \
    "$SERVER_DIR/quests"

configure_json \
    "$SERVER_DIR/eqemu_config.json" \
    "EQEMU_CFG__" \
    "EQEmu Server" || exit 1

configure_json \
    "$SERVER_DIR/login.json" \
    "EQEMU_LOGIN_CFG__" \
    "Login Server" || exit 1

initialize_peq_database
initialize_login_database

echo ""
echo "[INIT] Game data initialization complete."
