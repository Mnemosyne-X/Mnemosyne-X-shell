#!/usr/bin/bash

require_command() {
    local name="$1"

    if ! command -v "$name" >/dev/null 2>&1; then
        log_error "Required command not found: $name"
        return 1
    fi

    log_success "Found command: $name"
}

check_not_root() {
    if [[ "$EUID" -eq 0 ]]; then
        log_error "Do not run Mnemosyne-X as root."
        return 1
    fi

    log_success "Running as normal user."
}

check_arch_linux() {
    local distro_id=""
    local distro_like=""

    while IFS='=' read -r key value; do
        value="${value//\"/}"

        case "$key" in
            ID) distro_id="$value" ;;
            ID_LIKE) distro_like="$value" ;;
        esac
    done < /etc/os-release

    if [[ "$distro_id" != "arch" ]] &&
       [[ " $distro_like " != *" arch "* ]]; then
        log_error "Unsupported distribution: $distro_id"
        return 1
    fi

    log_success "Arch compatibility confirmed."
}

check_python_version() {
    python3 -c '
import sys
if sys.version_info < (3, 11):
    raise SystemExit("Python 3.11 or newer is required.")
print("[ OK ] Python version:", sys.version.split()[0])
'
}

check_project_layout() {
    local path

    for path in config scripts tests installer/core; do
        if [[ ! -d "$MNEMOSYNE_ROOT/$path" ]]; then
            log_error "Missing project directory: $path"
            return 1
        fi
    done

    log_success "Project structure verified."
}

run_preflight() {
    log_section "PREFLIGHT"

    check_not_root
    require_command bash
    require_command python3
    require_command pacman
    check_arch_linux
    check_python_version
    check_project_layout

    log_success "All preflight checks passed."
}
