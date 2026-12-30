#!/usr/bin/env bash
# ==============================================================================
# setup-asus.sh - Complete Setup & Provisioning Script for Asus Omarchy Laptop
#
# This script applies all personal system configurations, keyboard settings,
# touchpad gestures, power/lid policies, network mounts, and Lan-Mouse setup.
# All settings reference real configuration files stored in ./configs/.
#
# Can be executed as regular user (prompts for sudo if needed, or uses
# LINUX_PASSWORD from ~/.credentials) or directly with sudo.
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIGS_DIR="$SCRIPT_DIR/configs"

# Determine target user and user home
if [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != "root" ]]; then
    TARGET_USER="$SUDO_USER"
    TARGET_HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
    TARGET_UID="$(id -u "$SUDO_USER")"
else
    TARGET_USER="$(id -un)"
    TARGET_HOME="$HOME"
    TARGET_UID="$(id -u)"
fi

# Load credentials if available for non-interactive sudo
SUDO_PASS=""
if [[ -f "$TARGET_HOME/.credentials" ]]; then
    # shellcheck disable=SC1090
    source "$TARGET_HOME/.credentials"
    SUDO_PASS="${LINUX_PASSWORD:-}"
fi

run_sudo() {
    if [[ $(id -u) -eq 0 ]]; then
        "$@"
    elif [[ -n "$SUDO_PASS" ]]; then
        echo "$SUDO_PASS" | sudo -S "$@"
    elif command -v run0 >/dev/null 2>&1; then
        run0 "$@"
    else
        sudo "$@"
    fi
}

run_as_user() {
    if [[ $(id -u) -eq 0 && -n "${SUDO_USER:-}" ]]; then
        sudo -u "$TARGET_USER" \
            XDG_RUNTIME_DIR="/run/user/$TARGET_UID" \
            DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$TARGET_UID/bus" \
            HOME="$TARGET_HOME" \
            "$@"
    else
        "$@"
    fi
}

LOG_DIR="$TARGET_HOME/.local/state/setup-asus"
LOG_FILE="$LOG_DIR/setup-asus.log"
mkdir -p "$LOG_DIR"
chown "$TARGET_USER:$TARGET_USER" "$LOG_DIR" 2>/dev/null || true
exec > >(tee -a "$LOG_FILE") 2>&1

echo "=== [$(date '+%Y-%m-%d %H:%M:%S')] Starting Asus Laptop Setup for user: $TARGET_USER ==="

if [[ ! -d "$CONFIGS_DIR" ]]; then
    echo "Error: Configurations directory not found at $CONFIGS_DIR" >&2
    exit 1
fi

# Verify required local credential files (never committed to git)
GDRIVE_CLIENT_SECRET_FILE=""
if [[ -f "$TARGET_HOME/.client_secret.apps.googleusercontent.json" ]]; then
    GDRIVE_CLIENT_SECRET_FILE="$TARGET_HOME/.client_secret.apps.googleusercontent.json"
elif [[ -f "$TARGET_HOME/dev/.client_secret.apps.googleusercontent.json" ]]; then
    GDRIVE_CLIENT_SECRET_FILE="$TARGET_HOME/dev/.client_secret.apps.googleusercontent.json"
fi

missing_creds=()
[[ -f "$TARGET_HOME/.credentials" ]] || missing_creds+=("$TARGET_HOME/.credentials")
[[ -f "$TARGET_HOME/.smbcredentials" ]] || missing_creds+=("$TARGET_HOME/.smbcredentials")
[[ -n "$GDRIVE_CLIENT_SECRET_FILE" ]] || missing_creds+=("$TARGET_HOME/.client_secret.apps.googleusercontent.json")

if (( ${#missing_creds[@]} > 0 )); then
    echo "Error: Required credential file(s) missing:" >&2
    for f in "${missing_creds[@]}"; do
        echo "  - $f" >&2
    done
    exit 1
fi

# ------------------------------------------------------------------------------
# 1. User Configurations Deployment
# ------------------------------------------------------------------------------
echo "[-] Deploying user configurations to $TARGET_HOME/.config/..."

mkdir -p "$TARGET_HOME/.config/hypr"
mkdir -p "$TARGET_HOME/.config/omarchy/backgrounds"
mkdir -p "$TARGET_HOME/.config/lan-mouse"
mkdir -p "$TARGET_HOME/.config/gtk-3.0"
mkdir -p "$TARGET_HOME/.config/remmina"
mkdir -p "$TARGET_HOME/.config/systemd/user"
mkdir -p "$TARGET_HOME/.local/share/remmina"
mkdir -p "$TARGET_HOME/.local/share/applications"

cp -v "$CONFIGS_DIR/hypr/input.lua" "$TARGET_HOME/.config/hypr/input.lua"
cp -v "$CONFIGS_DIR/hypr/bindings.lua" "$TARGET_HOME/.config/hypr/bindings.lua"
cp -v "$CONFIGS_DIR/hypr/autostart.lua" "$TARGET_HOME/.config/hypr/autostart.lua"

cp -v "$CONFIGS_DIR/omarchy/shell.json" "$TARGET_HOME/.config/omarchy/shell.json"
cp -v "$CONFIGS_DIR/omarchy/keyboard-layouts" "$TARGET_HOME/.config/omarchy/keyboard-layouts"
if [[ -d "$CONFIGS_DIR/omarchy/plugins/rvs.monitor" ]]; then
    mkdir -p "$TARGET_HOME/.config/omarchy/plugins/rvs.monitor"
    cp -v "$CONFIGS_DIR/omarchy/plugins/rvs.monitor/"* "$TARGET_HOME/.config/omarchy/plugins/rvs.monitor/"
    chmod +x "$TARGET_HOME/.config/omarchy/plugins/rvs.monitor/toggle-monitor.sh"
fi
cp -v "$CONFIGS_DIR/XCompose" "$TARGET_HOME/.XCompose"
if ! pgrep -u "$TARGET_UID" -x fcitx5 >/dev/null 2>&1 && [[ -f "$CONFIGS_DIR/fcitx5/profile" ]]; then
    mkdir -p "$TARGET_HOME/.config/fcitx5"
    cp -v "$CONFIGS_DIR/fcitx5/profile" "$TARGET_HOME/.config/fcitx5/profile"
    chmod 600 "$TARGET_HOME/.config/fcitx5/profile"
fi
cp -v "$CONFIGS_DIR/backgrounds/black.png" "$TARGET_HOME/.config/omarchy/backgrounds/black.png"

cp -v "$CONFIGS_DIR/lan-mouse/config.toml" "$TARGET_HOME/.config/lan-mouse/config.toml"
cp -v "$CONFIGS_DIR/gtk-3.0/bookmarks" "$TARGET_HOME/.config/gtk-3.0/bookmarks"
cp -v "$CONFIGS_DIR/mimeapps.list" "$TARGET_HOME/.config/mimeapps.list"

cp -v "$CONFIGS_DIR/remmina/remmina.pref" "$TARGET_HOME/.config/remmina/remmina.pref"
cp -v "$CONFIGS_DIR/remmina/ryzen-nas.remmina" "$TARGET_HOME/.local/share/remmina/ryzen-nas.remmina"
rm -f "$TARGET_HOME/.config/autostart/remmina-applet.desktop"

# Deploy application launchers
if [[ -d "$CONFIGS_DIR/applications" ]]; then
    cp -v "$CONFIGS_DIR/applications/"*.desktop "$TARGET_HOME/.local/share/applications/"
fi
rm -f "$TARGET_HOME/.local/share/applications/samsung-webcam.desktop"

# Deploy application icons
mkdir -p "$TARGET_HOME/.local/share/icons/hicolor/scalable/apps"
if [[ -d "$CONFIGS_DIR/icons" ]]; then
    cp -v "$CONFIGS_DIR/icons/"* "$TARGET_HOME/.local/share/icons/hicolor/scalable/apps/"
fi

cp -v "$CONFIGS_DIR/systemd/user/mount-nas.service" "$TARGET_HOME/.config/systemd/user/mount-nas.service"
if [[ -f "$CONFIGS_DIR/systemd/user/mount-nas.timer" ]]; then
    cp -v "$CONFIGS_DIR/systemd/user/mount-nas.timer" "$TARGET_HOME/.config/systemd/user/mount-nas.timer"
fi
cp -v "$CONFIGS_DIR/systemd/user/lan-mouse.service" "$TARGET_HOME/.config/systemd/user/lan-mouse.service"
if [[ -f "$CONFIGS_DIR/systemd/user/process-compose.service" ]]; then
    cp -v "$CONFIGS_DIR/systemd/user/process-compose.service" "$TARGET_HOME/.config/systemd/user/process-compose.service"
fi
if [[ -f "$CONFIGS_DIR/process-compose/process-compose.yaml" ]]; then
    mkdir -p "$TARGET_HOME/.config/process-compose/logs"
    sed "s|/home/rvs|$TARGET_HOME|g" "$CONFIGS_DIR/process-compose/process-compose.yaml" \
        > "$TARGET_HOME/.config/process-compose/process-compose.yaml"
    echo "Installed $TARGET_HOME/.config/process-compose/process-compose.yaml"
fi
if [[ -f "$CONFIGS_DIR/otelcol/otelcol.yaml" ]]; then
    mkdir -p "$TARGET_HOME/.config/otelcol"
    cp -v "$CONFIGS_DIR/otelcol/otelcol.yaml" "$TARGET_HOME/.config/otelcol/otelcol.yaml"
    if [[ -n "${OPENOBSERVE_PASSWORD:-}" ]]; then
        (umask 077 && printf '%s:%s' "${OPENOBSERVE_USER:-admin@local.arpa}" "$OPENOBSERVE_PASSWORD" | base64 -w0 > "$TARGET_HOME/.config/otelcol/.auth_b64")
        chmod 600 "$TARGET_HOME/.config/otelcol/.auth_b64"
    fi
fi
if [[ -f "$CONFIGS_DIR/systemd/user/omarchy-google-drive-mount@.service" ]]; then
    cp -v "$CONFIGS_DIR/systemd/user/omarchy-google-drive-mount@.service" "$TARGET_HOME/.config/systemd/user/omarchy-google-drive-mount@.service"
fi

# Ensure mount-nas.sh is executable
if [[ -f "$SCRIPT_DIR/mount-nas.sh" ]]; then
    chmod +x "$SCRIPT_DIR/mount-nas.sh"
    chown "$TARGET_USER:$TARGET_USER" "$SCRIPT_DIR/mount-nas.sh"
fi

# Ensure ~/.local/bin exists
mkdir -p "$TARGET_HOME/.local/bin"

# Ensure zed CLI symlink exists in user's ~/.local/bin
ln -sf /usr/bin/zeditor "$TARGET_HOME/.local/bin/zed"
chown -h "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.local/bin/zed"

# Ensure mise-managed binaries (lan-mouse, process-compose) are installed and linked into ~/.local/bin
if run_as_user command -v mise >/dev/null 2>&1; then
    echo "[-] Ensuring lan-mouse is installed via mise (GitHub Releases)..."
    run_as_user mise install "github:feschber/lan-mouse@latest" >/dev/null 2>&1 || true
    LM_DIR="$(run_as_user mise where "github:feschber/lan-mouse@latest" 2>/dev/null || true)"
    if [[ -n "$LM_DIR" && -x "$LM_DIR/lan-mouse" ]]; then
        ln -sf "$LM_DIR/lan-mouse" "$TARGET_HOME/.local/bin/lan-mouse"
        chown -h "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.local/bin/lan-mouse"
    fi

    echo "[-] Ensuring process-compose is installed via mise..."
    run_as_user mise install process-compose@latest >/dev/null 2>&1 || true
    PC_BIN="$(run_as_user mise which process-compose 2>/dev/null || true)"
    if [[ -n "$PC_BIN" && -x "$PC_BIN" ]]; then
        ln -sf "$PC_BIN" "$TARGET_HOME/.local/bin/process-compose"
        chown -h "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.local/bin/process-compose"
    fi
fi

# Ensure minimal OpenTelemetry hostmetrics collector (otelcol-host) is built
if [[ ! -x "$TARGET_HOME/.local/bin/otelcol-host" && -d "$TARGET_HOME/dev/setup-motog8power/submodules/opentelemetry-collector" ]]; then
    echo "[-] Building minimal otelcol-host (linux/amd64)..."
    run_as_user bash -c "cd '$TARGET_HOME/dev/setup-motog8power' && \
        mkdir -p .build/openobserve && \
        (cd submodules/opentelemetry-collector/cmd/builder && go build -o '$TARGET_HOME/dev/setup-motog8power/.build/openobserve/ocb' .) && \
        CGO_ENABLED=0 GOOS=linux GOARCH=amd64 .build/openobserve/ocb --config=openobserve/otelcol-manifest.yaml --ldflags='-s -w' && \
        install -m 0755 .build/openobserve/otelcol-src/otelcol-host '$TARGET_HOME/.local/bin/otelcol-host'" || true
fi

# Ensure PhoneCam (Rust + Qt Quick virtual webcam) is installed
if [[ -d "$TARGET_HOME/dev/phonecam" ]]; then
    echo "[-] Installing/updating PhoneCam..."
    run_as_user bash -c "cd '$TARGET_HOME/dev/phonecam' && cargo run --release -- install" >/dev/null 2>&1 || true
fi

# Ensure ~/Work -> ~/dev symlink compatibility
if [[ ! -e "$TARGET_HOME/Work" ]]; then
    ln -s "$TARGET_HOME/dev" "$TARGET_HOME/Work"
    chown -h "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/Work"
fi

# Ensure proper ownership
mkdir -p "$TARGET_HOME/.config/fcitx5"
chown -R "$TARGET_USER:$TARGET_USER" \
    "$TARGET_HOME/.XCompose" \
    "$TARGET_HOME/.config/fcitx5" \
    "$TARGET_HOME/.config/hypr" \
    "$TARGET_HOME/.config/omarchy" \
    "$TARGET_HOME/.config/lan-mouse" \
    "$TARGET_HOME/.config/gtk-3.0" \
    "$TARGET_HOME/.config/remmina" \
    "$TARGET_HOME/.config/process-compose" \
    "$TARGET_HOME/.config/otelcol" \
    "$TARGET_HOME/.config/systemd" \
    "$TARGET_HOME/.config/mimeapps.list" \
    "$TARGET_HOME/.local/share/remmina" \
    "$TARGET_HOME/.local/share/applications" \
    "$TARGET_HOME/.local/share/icons"

# Update desktop database for launchers
run_as_user update-desktop-database "$TARGET_HOME/.local/share/applications" 2>/dev/null || true

# ------------------------------------------------------------------------------
# 2. Bashrc Integration
# ------------------------------------------------------------------------------
echo "[-] Verifying $TARGET_HOME/.bashrc integration..."
if ! grep -q "dev/setup-asus/init.sh" "$TARGET_HOME/.bashrc" 2>/dev/null; then
    cat << 'EOF' >> "$TARGET_HOME/.bashrc"

# User custom init script
[[ -f "$HOME/dev/setup-asus/init.sh" ]] && source "$HOME/dev/setup-asus/init.sh"
EOF
    chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.bashrc"
    echo "  Added init.sh source to ~/.bashrc"
else
    echo "  init.sh is already configured in ~/.bashrc"
fi

# ------------------------------------------------------------------------------
# 3. Systemd User Services (NAS Mount & Lan-Mouse Autostart)
# ------------------------------------------------------------------------------
echo "[-] Enabling systemd user services for $TARGET_USER..."
run_as_user systemctl --user daemon-reload || true
run_as_user systemctl --user enable mount-nas.service || true
run_as_user systemctl --user enable --now mount-nas.timer || true
# Keep lan-mouse manual (not auto-started); toggle on demand with `utils/lan-mouse-toggle.sh` or `systemctl --user start lan-mouse.service`
run_as_user systemctl --user disable lan-mouse.service 2>/dev/null || true

if run_as_user systemctl --user is-active --quiet mount-nas.service 2>/dev/null; then
    run_as_user systemctl --user restart mount-nas.service || true
else
    run_as_user systemctl --user start mount-nas.service || true
fi

# Enable unified host process-compose supervisor (API :9001, MCP :9002)
if [[ -f "$TARGET_HOME/.config/systemd/user/process-compose.service" && -x "$TARGET_HOME/.local/bin/process-compose" ]]; then
    run_as_user systemctl --user enable process-compose.service || true
    if ! run_as_user systemctl --user is-active --quiet process-compose.service 2>/dev/null; then
        run_as_user systemctl --user start process-compose.service || true
    fi
fi

# Enable Google Drive mount service if configured and apply personal OAuth client_id/client_secret + dir cache
if [[ -f "$TARGET_HOME/.config/omarchy-google-drive/rodvieirasilva/env" ]]; then
    GDRIVE_ENV="$TARGET_HOME/.config/omarchy-google-drive/rodvieirasilva/env"
    GDRIVE_RCLONE_CONF="$TARGET_HOME/.config/omarchy-google-drive/rodvieirasilva/rclone.conf"
    if grep -q '^GOOGLEDRIVE_DIR_CACHE_TIME=' "$GDRIVE_ENV"; then
        sed -i 's|^GOOGLEDRIVE_DIR_CACHE_TIME=.*|GOOGLEDRIVE_DIR_CACHE_TIME=8760h|' "$GDRIVE_ENV"
    else
        echo 'GOOGLEDRIVE_DIR_CACHE_TIME=8760h' >> "$GDRIVE_ENV"
    fi
    if [[ -f "$GDRIVE_RCLONE_CONF" && -n "$GDRIVE_CLIENT_SECRET_FILE" ]]; then
        python3 - "$GDRIVE_CLIENT_SECRET_FILE" "$GDRIVE_RCLONE_CONF" <<'PY'
import configparser, json, pathlib, sys
cred = json.loads(pathlib.Path(sys.argv[1]).read_text())
inner = cred.get("installed") or cred.get("web") or cred
cid, csec = inner.get("client_id", ""), inner.get("client_secret", "")
conf_path = pathlib.Path(sys.argv[2])
cfg = configparser.ConfigParser()
cfg.read(conf_path)
if cid and csec and "rodvieirasilva" in cfg:
    if not cfg["rodvieirasilva"].get("client_id") or not cfg["rodvieirasilva"].get("client_secret"):
        cfg["rodvieirasilva"]["client_id"] = cid
        cfg["rodvieirasilva"]["client_secret"] = csec
        with conf_path.open("w") as f:
            cfg.write(f)
PY
        chmod 600 "$GDRIVE_RCLONE_CONF"
        chown "$TARGET_USER:$TARGET_USER" "$GDRIVE_ENV" "$GDRIVE_RCLONE_CONF"
    fi
    run_as_user systemctl --user enable omarchy-google-drive-mount@rodvieirasilva.service || true
    run_as_user systemctl --user restart omarchy-google-drive-mount@rodvieirasilva.service || true
fi

# ------------------------------------------------------------------------------
# 4. Omarchy Shell Settings, Fan Control Plugin, Flea & Keyring Secrets
# ------------------------------------------------------------------------------
echo "[-] Configuring Omarchy idle, power profile, fan control, background, and default editor..."
if run_as_user command -v omarchy >/dev/null 2>&1; then
    run_as_user omarchy default editor zed || true
    run_as_user omarchy toggle idle stay-awake || true
    run_as_user omarchy powerprofiles set ac performance || true
    run_as_user omarchy theme bg set "$TARGET_HOME/.config/omarchy/backgrounds/black.png" || true

    # Install rvs.asus-fan plugin if missing
    if [[ ! -e "$TARGET_HOME/.config/omarchy/plugins/rvs.asus-fan" ]]; then
        if [[ -d "$TARGET_HOME/dev/omarchy-asus-fan" ]]; then
            ln -sfn "$TARGET_HOME/dev/omarchy-asus-fan" "$TARGET_HOME/.config/omarchy/plugins/rvs.asus-fan"
            chown -h "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.config/omarchy/plugins/rvs.asus-fan"
            run_as_user omarchy-shell shell rescanPlugins || true
            run_as_user omarchy plugin enable rvs.asus-fan || true
        else
            run_as_user omarchy plugin add https://github.com/rodvieirasilva/omarchy-asus-fan --enable --yes || true
        fi
    fi
fi

# Configure Flea sidebar favourites
if command -v flea >/dev/null 2>&1; then
    echo "[-] Configuring Flea sidebar favourites..."
    run_as_user flea --ui-state '{"places":{"favourites":[{"path":"'"$TARGET_HOME"'/GoogleDrive/rodvieirasilva@gmail.com","label":"Google Drive"},{"path":"'"$TARGET_HOME"'/NAS","label":"Ryzen NAS"},{"path":"'"$TARGET_HOME"'/dev","label":"dev"}]}}' >/dev/null 2>&1 || true
fi

# Store NAS credentials in GNOME Keyring via secret-tool (for passwordless Flea / GVFS access)
if [[ -n "${NAS_USER:-}" && -n "${NAS_PASSWORD:-}" ]] && command -v secret-tool >/dev/null 2>&1; then
    echo "[-] Registering Ryzen NAS credentials in GNOME Keyring..."
    run_as_user bash -c "printf '%s' '$NAS_PASSWORD' | secret-tool store --label='Ryzen NAS SMB' protocol smb server 192.168.15.18 user '$NAS_USER'" 2>/dev/null || true
fi

# ------------------------------------------------------------------------------
# 4.1 RJ Branding: Boot Splash, Login Screen, Shutdown, Lock Screen & Screensaver
# ------------------------------------------------------------------------------
echo "[-] Applying RJ branding to boot splash, login screen, shutdown, lock screen and screensaver..."

# Omarchy 4.6 uses Quickshell for both the boot/LUKS splash (omarchy-splash in
# initramfs) and the greetd login screen (default/splash/greeter). Keep a
# user-owned copy of the UI in /usr/local/share/rj-splash/ui with real file
# copies (not symlinks, which Qt canonicalizes back to /usr/share/omarchy/)
# and our own Logo.qml.
OMARCHY_SPLASH_SRC=/usr/share/omarchy/default/splash
RJ_SPLASH_ROOT=/usr/local/share/rj-splash
if [[ -d "$OMARCHY_SPLASH_SRC/ui" && -f "$CONFIGS_DIR/splash/Logo.qml" ]]; then
    run_sudo mkdir -p "$RJ_SPLASH_ROOT/ui"
    for f in "$OMARCHY_SPLASH_SRC"/ui/*.qml; do
        [[ ${f##*/} == Logo.qml ]] && continue
        run_sudo rm -f "$RJ_SPLASH_ROOT/ui/${f##*/}"
        run_sudo install -m 0644 "$f" "$RJ_SPLASH_ROOT/ui/${f##*/}"
    done
    run_sudo install -m 0644 "$CONFIGS_DIR/splash/Logo.qml" "$RJ_SPLASH_ROOT/ui/Logo.qml"
    # The repo logo is 16-bit RGBA, which Qt's software renderer draws blank;
    # an 8-bit copy renders everywhere (greeter, lock screen, initramfs).
    if command -v magick >/dev/null 2>&1; then
        magick "$CONFIGS_DIR/plymouth/rj/logo.png" -depth 8 /tmp/rj-splash-logo.png
        run_sudo install -m 0644 /tmp/rj-splash-logo.png "$RJ_SPLASH_ROOT/logo.png"
        rm -f /tmp/rj-splash-logo.png
    else
        run_sudo install -m 0644 "$CONFIGS_DIR/plymouth/rj/logo.png" "$RJ_SPLASH_ROOT/logo.png"
    fi
    run_sudo chmod 0755 "$RJ_SPLASH_ROOT" "$RJ_SPLASH_ROOT/ui"

    # Install mkinitcpio hook + drop-in so Omarchy 4.6's omarchy-splash boot &
    # LUKS unlock screen keeps the RJ logo across kernel and Omarchy updates.
    if [[ -f "$CONFIGS_DIR/initcpio/install/rj-splash" && -f "$CONFIGS_DIR/mkinitcpio.conf.d/99-rj-splash.conf" ]]; then
        run_sudo mkdir -p /etc/initcpio/install /etc/mkinitcpio.conf.d
        run_sudo install -m 0644 "$CONFIGS_DIR/initcpio/install/rj-splash" /etc/initcpio/install/rj-splash
        run_sudo install -m 0644 "$CONFIGS_DIR/mkinitcpio.conf.d/99-rj-splash.conf" /etc/mkinitcpio.conf.d/99-rj-splash.conf
    fi

    # Startup cover copy (used between login and desktop reveal) with RJ Logo.qml
    if [[ -f /usr/share/omarchy/shell/startup-cover.qml && -f "$CONFIGS_DIR/splash/omarchy-launch-shell" ]]; then
        run_sudo mkdir -p "$RJ_SPLASH_ROOT/startup-cover"
        run_sudo ln -sfn /usr/share/omarchy/shell/Commons "$RJ_SPLASH_ROOT/startup-cover/Commons"
        sed 's|Util\.fileUrl(Quickshell\.env("OMARCHY_PATH") + "/default/splash/ui/Logo\.qml")|Util.fileUrl("/usr/local/share/rj-splash/ui/Logo.qml")|' \
            /usr/share/omarchy/shell/startup-cover.qml > /tmp/rj-startup-cover.qml
        run_sudo install -m 0644 /tmp/rj-startup-cover.qml "$RJ_SPLASH_ROOT/startup-cover/startup-cover.qml"
        rm -f /tmp/rj-startup-cover.qml
        run_sudo chmod 0755 "$RJ_SPLASH_ROOT/startup-cover"
        run_sudo install -m 0755 "$CONFIGS_DIR/splash/omarchy-launch-shell" /usr/local/bin/omarchy-launch-shell
    fi

    # greeter launcher + Hyprland config pointing at the RJ UI copy
    run_sudo mkdir -p /etc/greetd
    sed 's|/usr/share/omarchy/default/splash/greeter.lua|/etc/greetd/rj-greeter.lua|' \
        "$OMARCHY_SPLASH_SRC/greeter" > /tmp/rj-greeter
    sed 's|quickshell --path /usr/share/omarchy/default/splash/ui/greeter.qml|quickshell --path /usr/local/share/rj-splash/ui/greeter.qml|' \
        "$OMARCHY_SPLASH_SRC/greeter.lua" > /tmp/rj-greeter.lua
    run_sudo install -m 0755 /tmp/rj-greeter /etc/greetd/rj-greeter
    run_sudo install -m 0644 /tmp/rj-greeter.lua /etc/greetd/rj-greeter.lua
    rm -f /tmp/rj-greeter /tmp/rj-greeter.lua

    if [[ -f /etc/greetd/config.toml ]]; then
        if grep -q '^command = "/usr/share/omarchy/default/splash/greeter' /etc/greetd/config.toml; then
            run_sudo sed -i 's|^command = "/usr/share/omarchy/default/splash/greeter|command = "/etc/greetd/rj-greeter|' /etc/greetd/config.toml
        fi
        echo "  Login screen takes the RJ branding at the next greetd start."
    fi
fi

# Omarchy 4.6's ShutdownCover.qml and Plymouth shutdown both display
# /var/lib/omarchy/login/shutdown.png on black. Replace the generated square
# Omarchy icon with the 8-bit RJ shutdown logo.
if [[ -f "$CONFIGS_DIR/plymouth/rj/shutdown.png" ]]; then
    run_sudo install -d -m 0755 -o root -g root /var/lib/omarchy/login
    run_sudo install -m 0644 "$CONFIGS_DIR/plymouth/rj/shutdown.png" /var/lib/omarchy/login/shutdown.png
fi

# The lock screen is the omarchy.lock shell plugin. Clone it once (the clone
# replaces the built-in and survives updates) and add the RJ logo to the view.
LOCK_CLONE="$TARGET_HOME/.config/omarchy/plugins/$TARGET_USER.lock"
if [[ -f "$CONFIGS_DIR/lock/rj-lock-logo.qml" ]]; then
    if [[ ! -d "$LOCK_CLONE" ]] && run_as_user command -v omarchy >/dev/null 2>&1; then
        run_as_user omarchy plugin clone omarchy.lock || true
    fi
    if [[ -f "$LOCK_CLONE/LockView.qml" ]] && ! grep -q "RJ lock logo" "$LOCK_CLONE/LockView.qml"; then
        echo "  Adding the RJ logo to the lock screen..."
        run_as_user bash -c "cd '$LOCK_CLONE' &&
            head -n -1 LockView.qml > LockView.qml.new &&
            cat '$CONFIGS_DIR/lock/rj-lock-logo.qml' >> LockView.qml.new &&
            echo '}' >> LockView.qml.new &&
            mv LockView.qml.new LockView.qml"
    fi
fi

# The idle screensaver's ASCII logo, through the same transcoder Omarchy's
# branding menu uses (Appearance > Branding > Screensaver).
if run_as_user command -v omarchy >/dev/null 2>&1 && [[ -f "$CONFIGS_DIR/plymouth/rj/logo.png" ]]; then
    mkdir -p "$TARGET_HOME/.config/omarchy/branding"
    run_as_user omarchy transcode ascii "$CONFIGS_DIR/plymouth/rj/logo.png" \
        "$TARGET_HOME/.config/omarchy/branding/screensaver.txt" --width 80 || true
fi

# ------------------------------------------------------------------------------
# 5. System-Wide Settings (Requires sudo)
# ------------------------------------------------------------------------------
echo "[-] Applying system-wide policies (sudo)..."

# 5.1 Ensure essential packages are installed
run_sudo pacman -S --needed --noconfirm remmina freerdp libsecret scrcpy android-tools v4l2loopback-dkms || true

# 5.2 Printing & Scanning Subsystem (Canon PIXMA G3010 @ 192.168.15.31)
echo "[-] Setting up Printing & Scanning subsystem (Canon G3010)..."
run_sudo pacman -S --needed --noconfirm \
    cups cups-filters libcupsfilters system-config-printer \
    sane sane-airscan simple-scan gthumb libxml2-legacy || true

# Enable and start CUPS and Avahi services
run_sudo systemctl enable --now cups.service || true
run_sudo systemctl enable --now avahi-daemon.service || true

# Ensure Canon G3010 scanner entry in sane-airscan
if [[ -f /etc/sane.d/airscan.conf ]]; then
    if ! grep -q "192.168.15.31" /etc/sane.d/airscan.conf; then
        run_sudo sed -i '/\[devices\]/a "Canon G3010" = http://192.168.15.31:80/wsd/scanservice.cgi, wsd' /etc/sane.d/airscan.conf
    fi
fi

# Ensure CUPS default printer queue: Canon_G3010 (IPP Everywhere driverless)
if ! lpstat -v Canon_G3010 >/dev/null 2>&1; then
    run_sudo lpadmin -p Canon_G3010 -E -v "ipp://192.168.15.31:631/ipp/print" -m everywhere -D "Canon G3010 Series" -L "Network" || true
    run_sudo lpadmin -d Canon_G3010 || true
fi

# Build & install cnijfilter2-g3010 from AUR if not present and yay exists
if ! pacman -Qi cnijfilter2-g3010 >/dev/null 2>&1 && command -v yay >/dev/null 2>&1; then
    echo "[-] Installing official Canon driver cnijfilter2-g3010 via yay..."
    run_as_user yay --sudo /usr/bin/run0 -S --needed --noconfirm cnijfilter2-g3010 || true
fi

# Ensure CUPS photo queue: Canon_G3010_Photo (Official driver with photo paper presets)
if [[ -f /usr/share/ppd/canong3010.ppd ]]; then
    if ! lpstat -v Canon_G3010_Photo >/dev/null 2>&1; then
        run_sudo lpadmin -p Canon_G3010_Photo -E \
            -v "cnijbe2://Canon/?port=net&serial=F8-A2-6D-05-29-42" \
            -P "/usr/share/ppd/canong3010.ppd" \
            -D "Canon G3010 Photo (Official Driver)" \
            -L "Network" || true
    fi
fi

# 5.3 System-wide CLI symlink for zed
run_sudo ln -sf /usr/bin/zeditor /usr/local/bin/zed

# 5.4 Keyboard layout system-wide (US International with Dead Keys)
run_sudo localectl set-x11-keymap us pc105 intl

# 5.5 Power & Lid Switch (Never sleep / suspend / hibernate on lid close)
run_sudo mkdir -p /etc/systemd/logind.conf.d
run_sudo cp -v "$CONFIGS_DIR/systemd/logind.conf.d/30-lid.conf" /etc/systemd/logind.conf.d/30-lid.conf
run_sudo systemctl kill -s HUP systemd-logind || true

# 5.6 Hibernation Policies (Completely disable hibernation)
run_sudo mkdir -p /etc/systemd/sleep.conf.d
run_sudo cp -v "$CONFIGS_DIR/systemd/sleep.conf.d/disable-hibernate.conf" /etc/systemd/sleep.conf.d/disable-hibernate.conf
run_sudo systemctl mask hibernate.target hybrid-sleep.target suspend-then-hibernate.target || true

# 5.7 Firewall Configuration for Lan-Mouse and Printer
if command -v ufw >/dev/null 2>&1 && run_sudo ufw status | grep -q "Status: active"; then
    echo "[-] Configuring UFW rules for Lan-Mouse and Printer..."
    run_sudo ufw allow from 192.168.15.17 to any port 4242 proto udp comment "lan-mouse from 5jmlq04-lnx" || true
    run_sudo ufw allow from 192.168.15.17 to any port 4242 proto tcp comment "lan-mouse from 5jmlq04-lnx" || true
    run_sudo ufw allow from 192.168.15.31 comment "Canon G3010 Printer & Scanner" || true
fi

# 5.8 Passwordless v4l2loopback management for PhoneCam Virtual Camera
if [[ -f "$CONFIGS_DIR/sudoers.d/v4l2loopback" ]]; then
    echo "[-] Configuring passwordless sudo rules for v4l2loopback..."
    run_sudo mkdir -p /etc/sudoers.d
    run_sudo cp -v "$CONFIGS_DIR/sudoers.d/v4l2loopback" /etc/sudoers.d/v4l2loopback
    run_sudo chmod 0440 /etc/sudoers.d/v4l2loopback
fi

# 5.9 ASUS Fan PWM udev rule (allows wheel group to control pwm1_enable without sudo)
if [[ -f "$CONFIGS_DIR/udev/99-asus-fan-pwm.rules" ]]; then
    echo "[-] Configuring udev rule for ASUS fan pwm1_enable..."
    run_sudo mkdir -p /etc/udev/rules.d
    run_sudo cp -v "$CONFIGS_DIR/udev/99-asus-fan-pwm.rules" /etc/udev/rules.d/99-asus-fan-pwm.rules
    run_sudo udevadm control --reload-rules || true
    for pwm_file in /sys/devices/platform/asus-nb-wmi/hwmon/hwmon*/pwm1_enable; do
        if [[ -e "$pwm_file" ]]; then
            run_sudo chgrp wheel "$pwm_file" || true
            run_sudo chmod 664 "$pwm_file" || true
        fi
    done
fi

# 5.10 OpenSSH Server (password authentication enabled for user rvs)
if [[ -f "$CONFIGS_DIR/ssh/10-rvs-password.conf" ]]; then
    echo "[-] Configuring OpenSSH server for user rvs..."
    run_sudo pacman -S --needed --noconfirm openssh || true
    run_sudo ssh-keygen -A >/dev/null 2>&1 || true
    run_sudo mkdir -p /etc/ssh/sshd_config.d
    run_sudo cp -v "$CONFIGS_DIR/ssh/10-rvs-password.conf" /etc/ssh/sshd_config.d/10-rvs-password.conf
    run_sudo chmod 0644 /etc/ssh/sshd_config.d/10-rvs-password.conf
    if run_sudo sshd -t; then
        run_sudo systemctl enable --now sshd.service || true
        run_sudo systemctl reload-or-restart sshd.service || true
    fi
    if command -v ufw >/dev/null 2>&1; then
        run_sudo ufw limit 22/tcp comment "sshd" || true
        run_sudo ufw status | grep -q "Status: active" && run_sudo ufw reload || true
    fi
fi

# 5.10b Authorize the PicoClaw agent on the Moto G8 Power for SSH key login
# The local key pair and SSH config live in gitignored ssh.local/ so the
# private key never enters git.
PICOCLAW_PUBKEY_FILE="$SCRIPT_DIR/ssh.local/id_ed25519.pub"
if [[ -f "$PICOCLAW_PUBKEY_FILE" ]]; then
    echo "[-] Authorizing PicoClaw SSH key for $TARGET_USER..."
    PICOCLAW_PUBKEY="$(tr -d '\r\n' < "$PICOCLAW_PUBKEY_FILE")"
    if [[ -n "$PICOCLAW_PUBKEY" ]]; then
        mkdir -p "$TARGET_HOME/.ssh"
        chmod 700 "$TARGET_HOME/.ssh"
        touch "$TARGET_HOME/.ssh/authorized_keys"
        chmod 600 "$TARGET_HOME/.ssh/authorized_keys"
        if ! grep -qF "$PICOCLAW_PUBKEY" "$TARGET_HOME/.ssh/authorized_keys"; then
            printf '%s\n' "$PICOCLAW_PUBKEY" >> "$TARGET_HOME/.ssh/authorized_keys"
            echo "  Added PicoClaw public key to $TARGET_HOME/.ssh/authorized_keys"
        else
            echo "  PicoClaw public key already authorized"
        fi
        chown -R "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.ssh"
    fi
else
    echo "[i] No $PICOCLAW_PUBKEY_FILE - skipping PicoClaw SSH authorization"
fi

# 5.11 Custom RJ Blue Plymouth Theme & Limine 5s Boot Timeout
if [[ -f "$CONFIGS_DIR/plymouth/rj/logo.png" && -d /usr/share/plymouth/themes/omarchy ]]; then
    echo "[-] Installing custom RJ blue Plymouth boot splash..."
    run_sudo rm -rf /usr/share/plymouth/themes/rj
    run_sudo cp -a /usr/share/plymouth/themes/omarchy /usr/share/plymouth/themes/rj
    run_sudo mv /usr/share/plymouth/themes/rj/omarchy.plymouth /usr/share/plymouth/themes/rj/rj.plymouth
    run_sudo mv /usr/share/plymouth/themes/rj/omarchy.script /usr/share/plymouth/themes/rj/rj.script
    run_sudo sed -i \
        -e 's|^Name=.*|Name=RJ|' \
        -e 's|^Description=.*|Description=RJ blue romantic Omarchy splash screen.|' \
        -e 's|/usr/share/plymouth/themes/omarchy|/usr/share/plymouth/themes/rj|g' \
        -e 's|omarchy\.script|rj.script|g' \
        /usr/share/plymouth/themes/rj/rj.plymouth
    run_sudo cp -v "$CONFIGS_DIR/plymouth/rj/logo.png" /usr/share/plymouth/themes/rj/logo.png
    run_sudo cp -v "$CONFIGS_DIR/plymouth/rj/progress_bar.png" /usr/share/plymouth/themes/rj/progress_bar.png
    if [[ -f "$CONFIGS_DIR/plymouth/rj/shutdown.png" ]]; then
        run_sudo cp -v "$CONFIGS_DIR/plymouth/rj/shutdown.png" /usr/share/plymouth/themes/rj/shutdown.png
        run_sudo chmod 0644 /usr/share/plymouth/themes/rj/shutdown.png
    fi
    run_sudo chmod 0644 /usr/share/plymouth/themes/rj/logo.png /usr/share/plymouth/themes/rj/progress_bar.png
    run_sudo plymouth-set-default-theme rj || true
    if [[ -f /boot/limine.conf ]]; then
        if [[ -f "$CONFIGS_DIR/limine/rj-limine.png" ]]; then
            run_sudo cp -v "$CONFIGS_DIR/limine/rj-limine.png" /boot/rj-limine.png
            run_sudo chmod 0600 /boot/rj-limine.png
        fi
        # Limine's interface_* colors are RRGGBB hex, not palette indices
        # ("6" would mean #000006, black on the dark wallpaper).
        run_sudo sed -i \
            -e 's|^timeout:.*|timeout: 5|' \
            -e 's|^quiet:.*|quiet: no|' \
            -e 's|^default_entry:.*|default_entry: 2|' \
            -e 's|^interface_branding:.*|interface_branding: RJ|' \
            -e 's|^interface_branding_color:.*|interface_branding_color: 7aa2f7|' \
            -e 's|^interface_help_color:.*|interface_help_color: 7dcfff|' \
            -e 's|^interface_help_color_bright:.*|interface_help_color_bright: 7aa2f7|' \
            -e 's|^term_background:.*|term_background: ff1a1b26|' \
            /boot/limine.conf
        if ! run_sudo grep -q '^wallpaper:' /boot/limine.conf; then
            run_sudo sed -i '/^backdrop:/a wallpaper: boot():/rj-limine.png\nwallpaper_style: centered' /boot/limine.conf
        fi
    fi
    if command -v omarchy-update-boot-splash >/dev/null 2>&1; then
        run_sudo omarchy-update-boot-splash || true
    elif command -v limine-mkinitcpio >/dev/null 2>&1; then
        run_sudo limine-mkinitcpio || true
    fi
fi

# 5.12 Memory & Swap (16 GiB disk overflow behind zram)
# Omarchy ships zram at prio 100 and vm.swappiness=1 tuned for zram-only.
# A disk swapfile at prio 0 needs a higher swappiness or it stays idle until
# reclaim is already critical; oomd's local 85% override also killed apps
# before Omarchy's documented 90% swap limit.
echo "[-] Configuring memory and swap..."
run_sudo mkdir -p /etc/sysctl.d /etc/systemd/oomd.conf.d
run_sudo cp -v "$CONFIGS_DIR/sysctl.d/99-swapfile.conf" /etc/sysctl.d/99-swapfile.conf
run_sudo cp -v "$CONFIGS_DIR/systemd/oomd.conf.d/20-swap-limit.conf" /etc/systemd/oomd.conf.d/20-swap-limit.conf
run_sudo sysctl --system >/dev/null || true
run_sudo systemctl restart systemd-oomd 2>/dev/null || true
if [[ -f "$SCRIPT_DIR/utils/swapfile.sh" ]]; then
    run_sudo bash "$SCRIPT_DIR/utils/swapfile.sh" 16G
else
    echo "Warning: utils/swapfile.sh not found; skipping swapfile resize" >&2
fi

# 5.13 OpenTelemetry eBPF Network Flows (OBI -> otelcol-host -> OpenObserve)
if [[ -f "$SCRIPT_DIR/utils/install-obi.sh" && -e /sys/kernel/btf/vmlinux ]]; then
    echo "[-] Installing OBI eBPF network flows service..."
    run_sudo bash "$SCRIPT_DIR/utils/install-obi.sh" || true
fi

# ------------------------------------------------------------------------------
# 6. Apply Hyprland & Shell Changes Live
# ------------------------------------------------------------------------------
echo "[-] Reloading Hyprland configuration..."
if run_as_user command -v hyprctl >/dev/null 2>&1; then
    run_as_user hyprctl reload || true
    run_as_user hyprctl configerrors || true
fi

if run_as_user command -v omarchy >/dev/null 2>&1; then
    if [[ -f /usr/share/omarchy/default/input-methods/configure.py ]]; then
        run_as_user env OMARCHY_PATH=/usr/share/omarchy python3 /usr/share/omarchy/default/input-methods/configure.py configure --defaults || true
    fi
    run_as_user omarchy restart xcompose || true
    run_as_user omarchy restart shell || true
fi

echo "=== Asus Laptop Setup Completed Successfully! ==="
