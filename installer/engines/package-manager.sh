#!/usr/bin/bash

# Mnemosyne-X package manager engine.
# This file is sourced by the installer; it does not execute on source.

MNEMOSYNE_PACKAGE_LIST=()
MNEMOSYNE_INSTALLED_PACKAGES=()
MNEMOSYNE_MISSING_PACKAGES=()
MNEMOSYNE_UNAVAILABLE_PACKAGES=()

package_manager_error() {
    printf '[ERROR] %s\n' "$*" >&2
}

package_manager_info() {
    printf '[INFO] %s\n' "$*"
}

package_manager_success() {
    printf '[ OK ] %s\n' "$*"
}

package_manager_detect() {
    if [[ ! -r /etc/os-release ]]; then
        package_manager_error "Cannot read /etc/os-release."
        return 1
    fi

    local distro_id=""
    local distro_like=""

    . /etc/os-release
    distro_id="${ID:-}"
    distro_like="${ID_LIKE:-}"

    if [[ "$distro_id" != "arch" ]] &&
       [[ " $distro_like " != *" arch "* ]]; then
        package_manager_error "Unsupported distribution: ${distro_id:-unknown}"
        return 1
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        package_manager_error "pacman was not found."
        return 1
    fi

    package_manager_success "Detected Arch-compatible distribution with pacman."
}

package_manager_load_manifest() {
    local manifest="${MNEMOSYNE_ROOT:?MNEMOSYNE_ROOT is not set}/installer/applications/manifest.toml"
    local output

    if [[ ! -f "$manifest" ]]; then
        package_manager_error "Application manifest not found: $manifest"
        return 1
    fi

    if ! output="$(python3 - "$manifest" <<'PY'
import sys
import tomllib

path = sys.argv[1]

try:
    with open(path, "rb") as file:
        data = tomllib.load(file)
except (OSError, tomllib.TOMLDecodeError) as error:
    print(f"Manifest error: {error}", file=sys.stderr)
    raise SystemExit(1)

applications = data.get("applications")

if not isinstance(applications, dict):
    print("Manifest has no valid applications table.", file=sys.stderr)
    raise SystemExit(1)

packages = set()

for name, application in applications.items():
    if not isinstance(application, dict):
        print(f"Invalid application definition: {name}", file=sys.stderr)
        raise SystemExit(1)

    entries = application.get("packages", [])

    if not isinstance(entries, list):
        print(f"Invalid package list: {name}", file=sys.stderr)
        raise SystemExit(1)

    for package in entries:
        if not isinstance(package, str) or not package:
            print(f"Invalid package entry in {name}.", file=sys.stderr)
            raise SystemExit(1)

        packages.add(package)

for package in sorted(packages):
    print(package)
PY
)"; then
        package_manager_error "Could not read package requirements from manifest."
        return 1
    fi

    MNEMOSYNE_PACKAGE_LIST=()

    if [[ -n "$output" ]]; then
        mapfile -t MNEMOSYNE_PACKAGE_LIST <<< "$output"
    fi

    package_manager_success "Loaded ${#MNEMOSYNE_PACKAGE_LIST[@]} unique package requirements."
}

package_manager_inspect() {
    local package

    MNEMOSYNE_INSTALLED_PACKAGES=()
    MNEMOSYNE_MISSING_PACKAGES=()
    MNEMOSYNE_UNAVAILABLE_PACKAGES=()

    for package in "${MNEMOSYNE_PACKAGE_LIST[@]}"; do
        if pacman -Q "$package" >/dev/null 2>&1; then
            MNEMOSYNE_INSTALLED_PACKAGES+=("$package")
        elif pacman -Si "$package" >/dev/null 2>&1; then
            MNEMOSYNE_MISSING_PACKAGES+=("$package")
        else
            MNEMOSYNE_UNAVAILABLE_PACKAGES+=("$package")
        fi
    done

    package_manager_success "Package inspection completed."
}

package_manager_show_plan() {
    printf '\n========== PACKAGE INSTALLATION PLAN ==========\n'

    printf '\nAlready installed (%d):\n' \
        "${#MNEMOSYNE_INSTALLED_PACKAGES[@]}"

    if ((${#MNEMOSYNE_INSTALLED_PACKAGES[@]})); then
        printf '  %s\n' "${MNEMOSYNE_INSTALLED_PACKAGES[@]}"
    else
        printf '  None\n'
    fi

    printf '\nMissing and available (%d):\n' \
        "${#MNEMOSYNE_MISSING_PACKAGES[@]}"

    if ((${#MNEMOSYNE_MISSING_PACKAGES[@]})); then
        printf '  %s\n' "${MNEMOSYNE_MISSING_PACKAGES[@]}"
    else
        printf '  None\n'
    fi

    printf '\nUnavailable (%d):\n' \
        "${#MNEMOSYNE_UNAVAILABLE_PACKAGES[@]}"

    if ((${#MNEMOSYNE_UNAVAILABLE_PACKAGES[@]})); then
        printf '  %s\n' "${MNEMOSYNE_UNAVAILABLE_PACKAGES[@]}"
    else
        printf '  None\n'
    fi

    printf '\n===============================================\n'
}

package_manager_run() {
    local dry_run=false
    local answer

    if [[ "${1:-}" == "--dry-run" ]]; then
        dry_run=true
    elif [[ $# -gt 0 ]]; then
        package_manager_error "Unknown argument: $1"
        return 2
    fi

    package_manager_detect || return 1
    package_manager_load_manifest || return 1
    package_manager_inspect || return 1
    package_manager_show_plan

    if ((${#MNEMOSYNE_UNAVAILABLE_PACKAGES[@]})); then
        package_manager_error "Some packages are unavailable in your enabled repositories."
        package_manager_info "They may be AUR packages, or need an extra repository (e.g. multilib)."
        package_manager_info "Install them with your AUR helper or enable the repository, then re-run."
        return 1
    fi

    if ((${#MNEMOSYNE_MISSING_PACKAGES[@]} == 0)); then
        package_manager_success "All declared packages are already installed."
        return 0
    fi

    if [[ "$dry_run" == true ]]; then
        package_manager_info "Dry-run: no packages will be installed."
        return 0
    fi

    printf '\nInstall the missing packages using pacman? [y/N] '
    read -r answer

    case "$answer" in
        y|Y|yes|YES)
            ;;
        *)
            package_manager_info "Installation cancelled by user."
            return 3
            ;;
    esac

    if ! command -v sudo >/dev/null 2>&1; then
        package_manager_error "sudo is required for package installation."
        return 1
    fi

    package_manager_info "Installing declared packages..."

    local status=0

    if sudo pacman -S --needed "${MNEMOSYNE_MISSING_PACKAGES[@]}"; then
        package_manager_success "Package installation completed."
    else
        status=$?
        package_manager_error "pacman installation failed with status $status."
        package_manager_info "If downloads failed (404), your package database may be stale."
        package_manager_info "Run 'sudo pacman -Syu' to fully update the system, then re-run."
        return "$status"
    fi
}
