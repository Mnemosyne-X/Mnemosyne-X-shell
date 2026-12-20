#!/usr/bin/env bash

source "$(dirname "$0")/../lib/common.sh"

title "Orphan Packages"

need sudo

orphans=$(pacman -Qdtq)

if [[ -z "$orphans" ]]; then
    success "No orphan packages found."
    pause
    exit 0
fi

echo "The following packages are no longer required:"
echo

printf '%s\n' "$orphans"

echo
read -rp "Remove them? [y/N]: " ans

[[ "$ans" =~ ^[Yy]$ ]] || exit 0

sudo pacman -Rns $orphans

success "Finished."

pause
