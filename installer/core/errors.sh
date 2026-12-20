#!/usr/bin/bash

handle_error() {
    local status="$1"
    local line="$2"
    local command="$3"

    log_error "Installer failed."
    log_error "Exit status: $status"
    log_error "Line: $line"
    log_error "Command: $command"

    exit "$status"
}

handle_interrupt() {
    log_warning "Installer interrupted."
    exit 130
}
