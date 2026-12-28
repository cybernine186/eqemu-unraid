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
# EQEmu Server Configuration
#############################################
configure_eqemu() {
    echo
    echo "#############################################"
    echo "# EQEmu Server Configuration"
    echo "#############################################"

	# EQEMU Server Config File
    local CONFIG="$SERVER_DIR/eqemu_config.json"
    local TEMP_FILE="${CONFIG}.tmp"


    if [[ ! -f "$CONFIG" ]]; then
        echo "[ERROR] EQEmu configuration file not found."
        return 1
    fi

    jq \
        --arg db_host "${EQEMU_DB_HOST:-mariadb}" \
        --arg db_port "${EQEMU_DB_PORT:-3306}" \
        --arg db_user "${EQEMU_DB_USER:-eqemu}" \
        --arg db_password "${EQEMU_DB_PASSWORD:-eqemu}" \
        --arg db_name "${EQEMU_DB_NAME:-peq}" \
        --arg qsdb_host "${EQEMU_QS_DB_HOST:-mariadb}" \
        --arg qsdb_port "${EQEMU_QS_DB_PORT:-3306}" \
        --arg qsdb_user "${EQEMU_QS_DB_USER:-eqemu}" \
        --arg qsdb_password "${EQEMU_QS_DB_PASSWORD:-eqemu}" \
        --arg qsdb_name "${EQEMU_QS_DB_NAME:-peq}" \
        --arg world_shortname "${EQEMU_WORLD_SHORTNAME:-Docker PEQ Installer}" \
        --arg world_longname "${EQEMU_WORLD_LONGNAME:-Docker PEQ Installer}" \
		--arg world_localaddress "${EQEMU_WORLD_LOCALADDRESS:-127.0.0.1}" \
		--arg world_address "${EQEMU_WORLD_ADDRESS}" \
		--arg world_maxclients "${EQEMU_WORLD_MAXCLIENTS:--1}" \
		--arg world_locked "${EQEMU_WORLD_LOCKED:-false}" \
        --arg world_key "${EQEMU_WORLD_KEY:-$(head -c 256 /dev/urandom | tr -dc 'a-zA-Z0-9' | head -c 32)}" \
        --arg world_tcp_ip "${EQEMU_WORLD_TCP_IP:-0.0.0.0}" \
        --arg world_tcp_port "${EQEMU_WORLD_TCP_PORT:-9001}" \
        --arg world_telnet_ip "${EQEMU_WORLD_TELNET_IP:-0.0.0.0}" \
        --arg world_telnet_port "${EQEMU_WORLD_TELNET_PORT:-9000}" \
        --arg world_telnet_enabled "${EQEMU_WORLD_TELNET_ENABLED:-true}" \
        --arg world_loginserver1_account "${EQEMU_WORLD_LOGIN1_ACCOUNT}" \
        --arg world_loginserver1_password "${EQEMU_WORLD_LOGIN1_PASSWORD}" \
        --arg world_loginserver1_legacy "${EQEMU_WORLD_LOGIN1_LEGACY}" \
        --arg world_loginserver1_host "${EQEMU_WORLD_LOGIN1_HOST}" \
        --arg world_loginserver1_port "${EQEMU_WORLD_LOGIN1_PORT}" \
        --arg world_loginserver2_account "${EQEMU_WORLD_LOGIN2_ACCOUNT}" \
        --arg world_loginserver2_password "${EQEMU_WORLD_LOGIN2_PASSWORD}" \
        --arg world_loginserver2_legacy "${EQEMU_WORLD_LOGIN2_LEGACY}" \
        --arg world_loginserver2_host "${EQEMU_WORLD_LOGIN2_HOST}" \
        --arg world_loginserver2_port "${EQEMU_WORLD_LOGIN2_PORT}" \
        --arg world_loginserver3_account "${EQEMU_WORLD_LOGIN3_ACCOUNT}" \
        --arg world_loginserver3_password "${EQEMU_WORLD_LOGIN3_PASSWORD}" \
        --arg world_loginserver3_legacy "${EQEMU_WORLD_LOGIN3_LEGACY}" \
        --arg world_loginserver3_host "${EQEMU_WORLD_LOGIN3_HOST}" \
        --arg world_loginserver3_port "${EQEMU_WORLD_LOGIN3_PORT}" \
        --arg ucs_host "${EQEMU_UCS_HOST:-}" \
        --arg ucs_port "${EQEMU_UCS_PORT:-7778}" \
        --arg zones_defaultstatus "${EQEMU_ZONES_DEFAULTSTATUS:-0}" \
        --arg zones_port_low "${EQEMU_ZONES_PORT_LOW:-7000}" \
        --arg zones_port_high "${EQEMU_ZONES_PORT_HIGH:-7400}" \
		--arg plugins_dir "${EQEMU_PLUGINS_DIR:-quests/plugins/}" \
		--arg lua_modules_dir "${EQEMU_LUA_MODULES_DIR:-quests/lua_modules/}" \
		--arg zone_exe "bin/zone" \
		--arg disable_config_checks "${EQEMU_DISABLE_CONFIG_CHECKS}" \
        '
        .server.database.host = $db_host |
        .server.database.port = $db_port |
        .server.database.username = $db_user |
        .server.database.password = $db_password |
        .server.database.db = $db_name |

        .server.qsdatabase.host = $qsdb_host |
        .server.qsdatabase.port = $qsdb_port |
        .server.qsdatabase.username = $qsdb_user |
        .server.qsdatabase.password = $qsdb_password |
        .server.qsdatabase.db = $qsdb_name |

        .server.world.shortname = $world_shortname |
        .server.world.longname = $world_longname |
		.server.world.localaddress = $world_localaddress |
		.server.world.address = $world_address |
		.server.world.maxclients = $world_maxclients |
		.server.world.locked = $world_locked |
        .server.world.key = $world_key |
        .server.world.tcp.ip = $world_tcp_ip |
        .server.world.tcp.port = $world_tcp_port |
        .server.world.telnet.ip = $world_telnet_ip |
        .server.world.telnet.port = $world_telnet_port |
        .server.world.telnet.enabled = $world_telnet_enabled |
        .server.world.loginserver1.account = $world_loginserver1_account |
        .server.world.loginserver1.password = $world_loginserver1_password |
        .server.world.loginserver1.legacy = $world_loginserver1_legacy |
        .server.world.loginserver1.host = $world_loginserver1_host |
        .server.world.loginserver1.port = $world_loginserver1_port |
        .server.world.loginserver2.account = $world_loginserver2_account |
        .server.world.loginserver2.password = $world_loginserver2_password |
        .server.world.loginserver2.legacy = $world_loginserver2_legacy |
        .server.world.loginserver2.host = $world_loginserver2_host |
        .server.world.loginserver2.port = $world_loginserver2_port |
		.server.world.loginserver3.account = $world_loginserver3_account |
        .server.world.loginserver3.password = $world_loginserver3_password |
        .server.world.loginserver3.legacy = $world_loginserver3_legacy |
        .server.world.loginserver3.host = $world_loginserver3_host |
        .server.world.loginserver3.port = $world_loginserver3_port |
        .server.ucs.host = $ucs_host |
        .server.ucs.port = $ucs_port |
        .server.zones.defaultstatus = $zones_defaultstatus |
        .server.zones.ports.low = $zones_port_low |
        .server.zones.ports.high = $zones_port_high |
        .server.directories.plugins = $plugins_dir |
        .server.directories.lua_modules = $lua_modules_dir |
		.server.launcher.exe = $zone_exe |
		.server.disable_config_checks = $disable_config_checks
        ' "$CONFIG" > "$TEMP_FILE"

    # Replace the original only after jq succeeds.
    jq empty "$TEMP_FILE"
    mv "$TEMP_FILE" "$CONFIG"

    echo "[INIT] EQEmu configuration updated successfully."
}


#############################################
# Login Server Configuration
#############################################
configure_login_config() {
    echo
    echo "#############################################"
    echo "# Login Server Configuration"
    echo "#############################################"
	
	# Login Config File
    local CONFIG_FILE="$SERVER_DIR/login.json"
    local TEMP_FILE

    # Database configuration
    local DB_HOST="${EQEMU_LOGIN_DB_HOST:-mariadb}"
    local DB_PORT="${EQEMU_LOGIN_DB_PORT:-3306}"
    local DB_NAME="${EQEMU_LOGIN_DB_NAME:-peq}"
    local DB_USER="${EQEMU_LOGIN_DB_USER:-eqemu}"
    local DB_PASSWORD="${EQEMU_LOGIN_DB_PASSWORD:-eqemu}"

    # Account configuration
    local AUTO_CREATE_ACCOUNTS="${EQEMU_LOGIN_AUTO_CREATE_ACCOUNTS:-true}"

    # World server configuration
    local UNREGISTERED_ALLOWED="${EQEMU_LOGIN_UNREGISTERED_ALLOWED:-true}"
    local SHOW_PLAYER_COUNT="${EQEMU_LOGIN_SHOW_PLAYER_COUNT:-false}"
    local DEV_TEST_BOTTOM="${EQEMU_LOGIN_DEV_TEST_BOTTOM:-false}"
    local SPECIAL_CHARACTER_BOTTOM="${EQEMU_LOGIN_SPECIAL_CHARACTER_BOTTOM:-false}"
    local REJECT_DUPLICATE_SERVERS="${EQEMU_LOGIN_REJECT_DUPLICATE_SERVERS:-false}"

    # Web API configuration
    local WEB_API_ENABLED="${EQEMU_LOGIN_WEB_API_ENABLED:-true}"
    local WEB_API_PORT="${EQEMU_LOGIN_WEB_API_PORT:-6000}"

    # Security configuration
    local SECURITY_MODE="${EQEMU_LOGIN_SECURITY_MODE:-14}"
    local ALLOW_PASSWORD_LOGIN="${EQEMU_LOGIN_ALLOW_PASSWORD:-true}"
    local ALLOW_TOKEN_LOGIN="${EQEMU_LOGIN_ALLOW_TOKEN:-true}"

    # Logging configuration
    local LOG_TRACE="${EQEMU_LOGIN_LOG_TRACE:-false}"
    local WORLD_TRACE="${EQEMU_LOGIN_WORLD_TRACE:-false}"
    local DUMP_PACKETS_IN="${EQEMU_LOGIN_DUMP_PACKETS_IN:-false}"
    local DUMP_PACKETS_OUT="${EQEMU_LOGIN_DUMP_PACKETS_OUT:-false}"

    # Client configuration
    local TITANIUM_PORT="${EQEMU_LOGIN_TITANIUM_PORT:-5998}"
    local TITANIUM_OPCODES="${EQEMU_LOGIN_TITANIUM_OPCODES:-login_opcodes.conf}"

    local SOD_PORT="${EQEMU_LOGIN_SOD_PORT:-5999}"
    local SOD_OPCODES="${EQEMU_LOGIN_SOD_OPCODES:-login_opcodes_sod.conf}"

    local DISPLAY_EXPANSIONS="${EQEMU_LOGIN_DISPLAY_EXPANSIONS:-true}"
    local MAX_EXPANSIONS_MASK="${EQEMU_LOGIN_MAX_EXPANSIONS_MASK:-524287}"

    # Update configuration
    echo "[INIT] Configuring Login Server..."

    TEMP_FILE=$(mktemp "${CONFIG_FILE}.XXXXXX")

    if ! jq \
        --arg db_host "$DB_HOST" \
        --arg db_port "$DB_PORT" \
        --arg db_name "$DB_NAME" \
        --arg db_user "$DB_USER" \
        --arg db_password "$DB_PASSWORD" \
        --argjson auto_create "$AUTO_CREATE_ACCOUNTS" \
        --argjson unregistered "$UNREGISTERED_ALLOWED" \
        --argjson player_count "$SHOW_PLAYER_COUNT" \
        --argjson dev_test "$DEV_TEST_BOTTOM" \
        --argjson special_character "$SPECIAL_CHARACTER_BOTTOM" \
        --argjson reject_duplicates "$REJECT_DUPLICATE_SERVERS" \
        --argjson web_api_enabled "$WEB_API_ENABLED" \
        --argjson web_api_port "$WEB_API_PORT" \
        --argjson security_mode "$SECURITY_MODE" \
        --argjson password_login "$ALLOW_PASSWORD_LOGIN" \
        --argjson token_login "$ALLOW_TOKEN_LOGIN" \
        --argjson log_trace "$LOG_TRACE" \
        --argjson world_trace "$WORLD_TRACE" \
        --argjson dump_in "$DUMP_PACKETS_IN" \
        --argjson dump_out "$DUMP_PACKETS_OUT" \
        --argjson titanium_port "$TITANIUM_PORT" \
        --arg titanium_opcodes "$TITANIUM_OPCODES" \
        --argjson sod_port "$SOD_PORT" \
        --arg sod_opcodes "$SOD_OPCODES" \
        --argjson display_expansions "$DISPLAY_EXPANSIONS" \
        --argjson expansions_mask "$MAX_EXPANSIONS_MASK" \
        '
        .database.host = $db_host |
        .database.port = $db_port |
        .database.db = $db_name |
        .database.user = $db_user |
        .database.password = $db_password |

        .account.auto_create_accounts = $auto_create |

        .worldservers.unregistered_allowed = $unregistered |
        .worldservers.show_player_count = $player_count |
        .worldservers.dev_test_servers_list_bottom = $dev_test |
        .worldservers.special_character_start_list_bottom = $special_character |
        .worldservers.reject_duplicate_servers = $reject_duplicates |

        .web_api.enabled = $web_api_enabled |
        .web_api.port = $web_api_port |

        .security.mode = $security_mode |
        .security.allow_password_login = $password_login |
        .security.allow_token_login = $token_login |

        .logging.trace = $log_trace |
        .logging.world_trace = $world_trace |
        .logging.dump_packets_in = $dump_in |
        .logging.dump_packets_out = $dump_out |

        .client_configuration.titanium_port = $titanium_port |
        .client_configuration.titanium_opcodes = $titanium_opcodes |
        .client_configuration.sod_port = $sod_port |
        .client_configuration.sod_opcodes = $sod_opcodes |
        .client_configuration.display_expansions = $display_expansions |
        .client_configuration.max_expansions_mask = $expansions_mask
        ' "$CONFIG_FILE" > "$TEMP_FILE"; then

        echo "[ERROR] Failed to configure Login Server JSON."
        rm -f "$TEMP_FILE"
        return 1
    fi

    # Validate and replace configuration
    if ! jq empty "$TEMP_FILE"; then
        echo "[ERROR] Login Server configuration validation failed."
        rm -f "$TEMP_FILE"
        return 1
    fi

    mv "$TEMP_FILE" "$CONFIG_FILE"

    echo "[INIT] Login Server configuration completed."
    echo "[INIT] Configuration: $CONFIG_FILE"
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

configure_eqemu
configure_login_config
initialize_peq_database
initialize_login_database

echo ""
echo "[INIT] Game data initialization complete."
