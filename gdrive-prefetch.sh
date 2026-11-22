#!/usr/bin/env bash
# ==============================================================================
# gdrive-prefetch.sh - Prefetch all Google Drive files into local VFS cache
# ==============================================================================
set -euo pipefail

MOUNT_DIR="${1:-$HOME/GoogleDrive/rodvieirasilva@gmail.com}"

if [[ ! -d "$MOUNT_DIR" ]]; then
    echo "Error: Mount directory $MOUNT_DIR does not exist or is not mounted." >&2
    exit 1
fi

echo "Prefetching files from $MOUNT_DIR into local VFS cache..."
# Prefetch with rate limiting to avoid hitting Google Drive API per-minute quotas
find "$MOUNT_DIR" -type f -print0 | xargs -0 -n 1 sh -c '
    # If already cached in VFS cache, skip reading
    rel="${1#$MOUNT_DIR/}"
    cache_file="$HOME/.cache/rclone/vfs/rodvieirasilva/$rel"
    if [[ ! -f "$cache_file" ]]; then
        cat "$1" > /dev/null 2>&1 || true
        sleep 0.1
    fi
' _

echo "Prefetch complete! Current VFS cache status:"
du -sh "$HOME/.cache/rclone/vfs/rodvieirasilva/" 2>/dev/null || true
