#!/bin/bash
set -Eeuo pipefail

initialize-data.sh

exec "$@"