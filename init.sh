#!/usr/bin/env bash
# ==============================================================================
# ~/dev/setup-asus/init.sh
# Sourced automatically in every interactive bash session via ~/.bashrc.
# ==============================================================================

# 1. Lan-Mouse Aliases (prefers patched PR #507 build in ~/dev if available)
if [[ -x "$HOME/dev/lan-mouse/target/release/lan-mouse" ]]; then
    alias lan-mouse="$HOME/dev/lan-mouse/target/release/lan-mouse"
    alias lan-mouse-cli="$HOME/dev/lan-mouse/target/release/lan-mouse cli"
    alias lm="$HOME/dev/lan-mouse/target/release/lan-mouse"
elif [[ -f "$HOME/app/lan-mouse-linux-x86_64" ]]; then
    alias lan-mouse="$HOME/app/lan-mouse-linux-x86_64"
    alias lan-mouse-cli="$HOME/app/lan-mouse-linux-x86_64 cli"
    alias lm="$HOME/app/lan-mouse-linux-x86_64"
fi

# 2. Source private credentials if available
if [[ -f "$HOME/.credentials" ]]; then
    source "$HOME/.credentials"
fi

# 3. Default Editor Configuration (Zed)
export EDITOR="zeditor"
export VISUAL="zeditor"
alias zed="zeditor"

# 4. Convenient Navigation & Management Aliases
alias reload-hypr="hyprctl reload && hyprctl configerrors"
alias nas="cd $HOME/NAS 2>/dev/null || echo 'NAS not mounted'"
alias nas-log="tail -n 50 $HOME/.local/state/setup-asus/mount-nas.log 2>/dev/null || journalctl --user -u mount-nas.service -n 30 --no-pager"
alias scripts="cd $HOME/dev/setup-asus"
alias setup-asus="cd $HOME/dev/setup-asus"
alias rdp-nas="remmina -c \$HOME/.local/share/remmina/ryzen-nas.remmina"
alias rdp="remmina"

# 5. Development Workspace & Tries Configuration (~/dev)
export DEV_PATH="$HOME/dev"
export TRY_PATH="$HOME/dev/tries"
export TRY_PROJECTS="$HOME/dev"
export OMARCHY_PKGBUILDS_DIR="$HOME/dev/omarchy-pkgs/pkgbuilds"
export WORKSPACE_DIR="$HOME/dev"

if command -v try &> /dev/null; then
  try() {
    unset -f try
    eval "$(SHELL=/bin/bash command try init "$HOME/dev/tries")"
    try "$@"
  }
fi

alias t='tmux attach || tmux new -s dev'
alias dev='cd "$HOME/dev"'

# 6. Printer & Scanner Shortcuts (Canon G3010 @ 192.168.15.31)
alias printer-status="lpstat -p -d"
alias scanner="simple-scan >/dev/null 2>&1 &"
alias printer-web="xdg-open http://192.168.15.31/ >/dev/null 2>&1 &"
