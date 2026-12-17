#!/usr/bin/env bash
set -euo pipefail

export SSHPASS="${SSHPASS:-${NAS_PASSWORD:?Set SSHPASS or NAS_PASSWORD}}"
REMOTE="${1:-rvsil@192.168.15.18}"
BIN="${2:-$HOME/dev/mymessages/target/x86_64-pc-windows-msvc/release/mymessages.exe}"
DEST="${3:-N:/safe/local/app/mymessages/mymessages.exe}"
CONFIG="${4:-N:/safe/local/homelab/data/services/mymessages/mymessages.windows.toml}"

echo "[1/3] Gracefully stopping mymessages.exe on $REMOTE (Ctrl+C -> wait -> fallback taskkill)..."
sshpass -e ssh -o StrictHostKeyChecking=accept-new "$REMOTE" "herdr pane send-keys w2:p1 Ctrl+c || exit 0"
for i in $(seq 1 10); do
  if ! sshpass -e ssh -o StrictHostKeyChecking=accept-new "$REMOTE" "tasklist /FI \"IMAGENAME eq mymessages.exe\" | findstr /I mymessages.exe" >/dev/null 2>&1; then
    echo "mymessages.exe exited cleanly after ${i}s."
    break
  fi
  sleep 1
done
sshpass -e ssh -o StrictHostKeyChecking=accept-new "$REMOTE" "taskkill /IM mymessages.exe /F 2>nul || exit 0"

echo "[2/3] Copying $BIN -> $REMOTE:$DEST..."
sshpass -e scp -o StrictHostKeyChecking=accept-new "$BIN" "$REMOTE:$DEST"
echo "Deployed $BIN -> $REMOTE:$DEST"

# Restart mymessages serve in herdr pane w2:p1 on Ryzen
WIN_DEST="${DEST//\//\\}"
WIN_CONFIG="${CONFIG//\//\\}"
echo "[3/3] Starting $WIN_DEST serve --config $WIN_CONFIG in herdr pane w2:p1..."
sshpass -e ssh -o StrictHostKeyChecking=accept-new "$REMOTE" "herdr pane run w2:p1 \"$WIN_DEST serve --config $WIN_CONFIG\""
echo "Done."
