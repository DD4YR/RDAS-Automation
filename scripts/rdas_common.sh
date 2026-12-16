#!/usr/bin/env bash

# RDAS Automation - Shared configuration and helpers

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

CONFIG_FILE="${RDAS_CONFIG:-$PROJECT_DIR/config/rdas.conf}"

if [ ! -r "$CONFIG_FILE" ]; then
    echo "ERROR: Configuration file not found: $CONFIG_FILE" >&2
    echo "Copy config/rdas.conf.example to config/rdas.conf and edit it." >&2
    exit 1
fi

source "$CONFIG_FILE"

mkdir -p "$OUTPUT_ROOT" "$ARCHIVE_DIR" "$LOCK_DIR" "$LOG_DIR"

require_command() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "ERROR: Required command not found: $1" >&2
        exit 1
    fi
}
