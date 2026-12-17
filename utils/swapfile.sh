#!/usr/bin/env bash
# ==============================================================================
# swapfile.sh - Ensure the btrfs disk overflow swapfile is the requested size.
#
# Omarchy provides zram at priority 100 for hot anonymous pages. This file is
# the priority-0 cold overflow. On btrfs it must be NOCOW with preallocated
# extents, which is what `btrfs filesystem mkswapfile` creates.
#
# setup-asus disables hibernation, so the resume offset is not refreshed here.
# If hibernation is ever re-enabled, run `omarchy-hibernation-setup` after
# resizing so resume_offset matches the new file.
#
# Usage: sudo ./utils/swapfile.sh [size]   (default: 16G)
# ==============================================================================
set -euo pipefail

SIZE="${1:-16G}"
SWAP_DIR="/swap"
SWAP_FILE="$SWAP_DIR/swapfile"
FSTAB="/etc/fstab"

if [[ $(id -u) -ne 0 ]]; then
    echo "swapfile.sh must run as root (manages $SWAP_DIR and $FSTAB)." >&2
    exit 1
fi

target_bytes=$(numfmt --from=iec "$SIZE")
current_bytes=0
if [[ -f "$SWAP_FILE" ]]; then
    current_bytes=$(stat -c %s "$SWAP_FILE")
fi

ensure_fstab() {
    if ! grep -qE "^[[:space:]]*${SWAP_FILE}[[:space:]]+none[[:space:]]+swap" "$FSTAB"; then
        printf '%s\n' "$SWAP_FILE none swap defaults,pri=0 0 0" >> "$FSTAB"
        echo "Added $SWAP_FILE to $FSTAB"
    fi
}

if (( current_bytes >= target_bytes )); then
    echo "Swapfile $SWAP_FILE already has $(numfmt --to=iec "$current_bytes") (>= $SIZE); nothing to do."
    ensure_fstab
    active_swaps=$(swapon --show=NAME --noheadings --raw)
    if ! grep -qxF "$SWAP_FILE" <<< "$active_swaps"; then
        swapon --priority 0 "$SWAP_FILE"
    fi
    exit 0
fi

mkdir -p "$SWAP_DIR"
chmod 700 "$SWAP_DIR"

new_file="$SWAP_FILE.new"
cleanup() {
    if [[ -e "$new_file" ]]; then
        swapoff "$new_file" 2>/dev/null || true
        rm -f "$new_file"
    fi
}
trap cleanup EXIT

if [[ -e "$new_file" ]]; then
    swapoff "$new_file" 2>/dev/null || true
    rm -f "$new_file"
fi

echo "Creating $SIZE swapfile at $new_file..."
if [[ $(stat -f -c %T "$SWAP_DIR") == "btrfs" ]]; then
    btrfs filesystem mkswapfile --size "$SIZE" --uuid clear "$new_file"
else
    fallocate -l "$SIZE" "$new_file"
    mkswap "$new_file" >/dev/null
fi
chmod 600 "$new_file"

# Activate the new file before removing the old one so the machine never runs
# without disk swap during the resize.
swapon --priority 0 "$new_file"

if [[ -f "$SWAP_FILE" ]]; then
    echo "Swapping off old $SWAP_FILE..."
    swapoff "$SWAP_FILE"
    rm -f "$SWAP_FILE"
fi

swapoff "$new_file"
mv "$new_file" "$SWAP_FILE"
swapon --priority 0 "$SWAP_FILE"
ensure_fstab

echo "Swapfile is now $(numfmt --to=iec "$(stat -c %s "$SWAP_FILE")") at $SWAP_FILE:"
swapon --show
