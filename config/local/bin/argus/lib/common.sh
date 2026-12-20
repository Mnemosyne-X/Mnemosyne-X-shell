#!/usr/bin/env bash

# ==========================================================
# ARGUS
# Shared Library
# Every Argus tool sources this file.
# ==========================================================

set -o pipefail

ARGUS_HOME="$HOME/.local/bin/argus"
ARGUS_DATA="$HOME/.local/share/argus"

ARGUS_LOGS="$ARGUS_DATA/logs"
ARGUS_REPORTS="$ARGUS_DATA/reports"

mkdir -p "$ARGUS_LOGS" "$ARGUS_REPORTS"


# ==========================================================
# Colors
# ==========================================================

RESET="\033[0m"
BOLD="\033[1m"

WHITE="\033[97m"
GREY="\033[38;5;245m"

BLUE="\033[38;5;75m"
GREEN="\033[38;5;114m"
YELLOW="\033[38;5;221m"
RED="\033[38;5;203m"


# ==========================================================
# Icons
# ==========================================================

ICON_OK="✓"
ICON_INFO="●"
ICON_WARN="▲"
ICON_ERR="✖"
ICON_ARROW="➜"
ICON_SHIELD="🛡"
ICON_GEAR="⚙"
ICON_PACKAGE="📦"
ICON_NET="🌐"
ICON_FILE="📄"


# ==========================================================
# Header
# ==========================================================

argus_header() {

clear

printf "${GREY}"
printf "────────────────────────────────────────────────────────────────────\n"
printf "${RESET}"

printf "${WHITE}${BOLD}"
printf " ARGUS "
printf "${RESET}"

printf "${GREY}"
printf "• %s\n" "$(date '+%A, %d %B %Y  %H:%M:%S')"
printf " Host   : %s\n" "$(hostname)"
printf " User   : %s\n" "$USER"
printf " Kernel : %s\n" "$(uname -r)"

printf "────────────────────────────────────────────────────────────────────\n"
printf "${RESET}"

}


# ==========================================================
# Title
# ==========================================================

title() {

printf "\n"

printf "${BLUE}${BOLD}"
printf "════════════════════════════════════════════════════════════\n"

printf " ${ICON_GEAR} ARGUS • %s\n" "$1"

printf "════════════════════════════════════════════════════════════\n"

printf "${RESET}"

}


# ==========================================================
# Sections
# ==========================================================

section() {

printf "\n"
printf "${BLUE}${BOLD}%s${RESET}\n" "$1"

printf "${GREY}"
printf "──────────────────────────────────────────────\n"
printf "${RESET}"

}


# ==========================================================
# Status Messages
# ==========================================================

ok() {

printf "${GREEN}${ICON_OK}${RESET} %s\n" "$1"

}


info() {

printf "${WHITE}${ICON_INFO}${RESET} %s\n" "$1"

}


warn() {

printf "${YELLOW}${ICON_WARN}${RESET} %s\n" "$1"

}


error() {

printf "${RED}${ICON_ERR}${RESET} %s\n" "$1"

}


fail() {

error "$1"
exit 1

}


# ==========================================================
# Command Runner
# ==========================================================

run() {

printf "${BLUE}${ICON_ARROW}${RESET} ${GREY}%s${RESET}\n" "$*"

"$@"

}


# ==========================================================
# Confirmation
# ==========================================================

confirm() {

local answer

printf "\n"

read -rp "Continue? [y/N] : " answer

[[ "$answer" =~ ^[Yy]$ ]]

}


# ==========================================================
# Pause
# ==========================================================

pause() {

printf "\n"

read -rp "Press Enter to continue..."

}


# ==========================================================
# Logging / Reports
# ==========================================================

log_file() {

echo "$ARGUS_LOGS/$1-$(date +%F_%H-%M-%S).log"

}


report_file() {

echo "$ARGUS_REPORTS/$1-$(date +%F_%H-%M-%S).txt"

}


save_report() {

local destination="$1"

tee "$destination"

}


# ==========================================================
# Privileges
# ==========================================================

need_root() {

if [[ $EUID -eq 0 ]]; then
    return 0
fi

if ! sudo -v; then
    fail "Administrator authentication failed."
fi

}


# Compatibility alias
need() {

need_root

}


# ==========================================================
# Dependencies
# ==========================================================

command_exists() {

command -v "$1" >/dev/null 2>&1

}


require() {

for cmd in "$@"; do

    if ! command_exists "$cmd"; then
        fail "Missing dependency: $cmd"
    fi

done

}


# ==========================================================
# Cleanup
# ==========================================================

argus_exit() {

printf "${RESET}"

}

trap argus_exit EXIT
