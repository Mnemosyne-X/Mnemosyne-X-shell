#!/usr/bin/env bash

source "$(dirname "$0")/../lib/common.sh"

title "Package Cache"

need sudo

CACHE_SIZE=$(du -sh /var/cache/pacman/pkg 2>/dev/null | awk '{print $1}')

info "Current cache size : $CACHE_SIZE"

echo
echo "This removes old package versions."
echo "The latest 3 versions of every package are kept."
echo

read -rp "Continue? [y/N]: " ans

[[ "$ans" =~ ^[Yy]$ ]] || exit 0

sudo paccache -r

echo
success "Package cache cleaned."

pause

