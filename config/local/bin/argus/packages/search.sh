#!/usr/bin/env bash

source "$(dirname "$0")/../lib/common.sh"

title "Package Search"

query="$*"

if [[ -z "$query" ]]; then
    read -rp "Search package: " query
fi

[[ -z "$query" ]] && exit 0

echo

pacman -Ss "$query"

pause
