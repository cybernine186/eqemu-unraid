#!/usr/bin/env sh
set -eu

# Apply timezone if TZ is set
if [ -n "${TZ:-}" ] && [ -e "/usr/share/zoneinfo/$TZ" ]; then
    ln -snf "/usr/share/zoneinfo/$TZ" /etc/localtime
    echo "$TZ" > /etc/timezone
fi

mkdir -p /config
# Replace this placeholder with your real app/server command
exec sleep infinity