#!/usr/bin/bash

log_info() {
    printf '[INFO] %s\n' "$*"
}

log_success() {
    printf '[ OK ] %s\n' "$*"
}

log_warning() {
    printf '[WARN] %s\n' "$*" >&2
}

log_error() {
    printf '[ERROR] %s\n' "$*" >&2
}

log_section() {
    printf '\n============================================================\n'
    printf ' %s\n' "$*"
    printf '============================================================\n'
}
