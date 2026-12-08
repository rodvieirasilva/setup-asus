#!/bin/bash
# Toggle any connected monitor (built-in or external) on/off cleanly via
# Omarchy's Hyprland toggle system so re-enabling restores saved layout/scale.

set -euo pipefail

name="${1:-}"
if [[ -z $name || ! $name =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "Usage: $(basename "$0") <monitor-name>" >&2
  exit 1
fi

# Delegate built-in laptop displays to Omarchy's native toggle (with auto-recovery)
if [[ $name =~ ^(eDP|LVDS|DSI)- ]]; then
  exec omarchy-hyprland-monitor-internal toggle
fi

toggle_dir="$HOME/.local/state/omarchy/toggles/hypr"
toggle_file="$toggle_dir/monitor-disable-${name}.lua"

is_disabled=0
if [[ -f $toggle_file ]]; then
  is_disabled=1
elif hyprctl monitors all -j 2>/dev/null | jq -e --arg n "$name" 'any(.[]; .name == $n and .disabled == true)' >/dev/null 2>&1; then
  is_disabled=1
fi

if (( is_disabled )); then
  rm -f "$toggle_file"
  omarchy-restart-hyprctl
  omarchy-notification-send -g 󰍹 "$name enabled"
else
  # Never disable the last remaining active monitor
  if ! hyprctl monitors -j 2>/dev/null | jq -e 'length > 1' >/dev/null 2>&1; then
    omarchy-notification-send -g 󰍹 "Cannot disable the only active display"
    exit 1
  fi
  mkdir -p "$toggle_dir"
  printf 'hl.monitor({ output = "%s", disabled = true })\n' "$name" >"$toggle_file"
  omarchy-restart-hyprctl
  omarchy-notification-send -g 󰍹 "$name disabled"
fi
