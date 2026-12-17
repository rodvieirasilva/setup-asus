#!/usr/bin/env bash
# Start or stop the Lan Mouse daemon (lan-mouse.service) on demand.
# The service is intentionally not enabled at boot; this is launched from the menu.
set -euo pipefail

UNIT=lan-mouse.service

notify() {
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "Lan Mouse" "Lan Mouse" "$1" || true
    fi
    echo "$1"
}

case "${1:-toggle}" in
    start)
        systemctl --user start "$UNIT"
        notify "Lan Mouse started"
        ;;
    stop)
        systemctl --user stop "$UNIT"
        notify "Lan Mouse stopped"
        ;;
    toggle|*)
        if systemctl --user is-active --quiet "$UNIT"; then
            systemctl --user stop "$UNIT"
            notify "Lan Mouse stopped"
        else
            systemctl --user start "$UNIT"
            notify "Lan Mouse started"
        fi
        ;;
esac
