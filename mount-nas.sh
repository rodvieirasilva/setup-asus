#!/usr/bin/env bash
# ==============================================================================
# mount-nas.sh - Mounts Ryzen NAS SMB Share and updates ~/NAS symlink
# Stores credentials in GNOME Keyring for Flea / GVFS automatic login.
# ==============================================================================
set -eo pipefail

if [[ -f "$HOME/.credentials" ]]; then
    # shellcheck disable=SC1090
    source "$HOME/.credentials"
fi

NAS_USER="${NAS_USER:-rvsil}"
NAS_PASSWORD="${NAS_PASSWORD:-}"
NAS_HOST="${NAS_HOST:-192.168.15.18}"
NAS_SHARE="${NAS_SHARE:-nas}"
UID_NUM="$(id -u)"
GVFS_DIR="/run/user/${UID_NUM}/gvfs/smb-share:server=${NAS_HOST},share=${NAS_SHARE},user=${NAS_USER}"

# Fast path: already mounted
if [[ -d "$GVFS_DIR" ]]; then
    ln -sfn "$GVFS_DIR" "$HOME/NAS"
    exit 0
fi

if [[ -z "$NAS_PASSWORD" ]]; then
    echo "NAS_PASSWORD not set (configure it in ~/.credentials). Skipping mount." >&2
    exit 0
fi

# Store credentials in GNOME Keyring so Flea/Nautilus/GVFS never asks for password
if command -v secret-tool >/dev/null 2>&1; then
    printf "%s" "$NAS_PASSWORD" | secret-tool store --label="SMB: ${NAS_HOST}/${NAS_SHARE}" protocol smb server "$NAS_HOST" share "$NAS_SHARE" user "$NAS_USER" 2>/dev/null || true
    printf "%s" "$NAS_PASSWORD" | secret-tool store --label="SMB: ${NAS_HOST}" protocol smb server "$NAS_HOST" user "$NAS_USER" 2>/dev/null || true
fi

# Wait up to 30s for network & NAS SMB ports (445 / 139) after boot/login
if command -v nc >/dev/null 2>&1; then
    nas_reachable=false
    for ((i=0; i<15; i++)); do
        if nc -z -w 2 "$NAS_HOST" 445 2>/dev/null || nc -z -w 2 "$NAS_HOST" 139 2>/dev/null; then
            nas_reachable=true
            break
        fi
        sleep 2
    done
    if [[ "$nas_reachable" != "true" ]]; then
        echo "NAS host $NAS_HOST is currently unreachable on SMB ports. Skipping mount."
        exit 0
    fi
fi

SHARE_URI="smb://${NAS_USER}@${NAS_HOST}/${NAS_SHARE}"

# Mount if not already mounted
if ! gio mount -l 2>/dev/null | grep -q "${SHARE_URI}"; then
    printf "\n%s\n" "$NAS_PASSWORD" | gio mount "$SHARE_URI" 2>/dev/null || true
fi

# Link ~/NAS to the active GVFS mount path (wait up to 5s for gvfs to expose it)
GVFS_DIR="/run/user/${UID_NUM}/gvfs/smb-share:server=${NAS_HOST},share=${NAS_SHARE},user=${NAS_USER}"
for ((i=0; i<10; i++)); do
    if [[ -d "$GVFS_DIR" ]]; then
        ln -sfn "$GVFS_DIR" "$HOME/NAS"
        echo "Mounted Ryzen NAS to $HOME/NAS successfully."
        exit 0
    fi
    sleep 0.5
done

echo "Warning: GVFS directory not ready yet at $GVFS_DIR."
