#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { echo "  [PASS] $1"; PASS=$((PASS + 1)); }
fail() { echo "  [FAIL] $1" >&2; FAIL=$((FAIL + 1)); }

echo "=== 1. Bash syntax checks (bash -n) ==="
while IFS= read -r -d '' script; do
    if bash -n "$script"; then
        pass "bash -n ${script#"$ROOT_DIR"/}"
    else
        fail "bash -n ${script#"$ROOT_DIR"/}"
    fi
done < <(find "$ROOT_DIR" -maxdepth 2 -name '*.sh' -print0)

echo "=== 2. ShellCheck (errors) ==="
if command -v shellcheck >/dev/null 2>&1; then
    while IFS= read -r -d '' script; do
        if shellcheck -S error "$script"; then
            pass "shellcheck ${script#"$ROOT_DIR"/}"
        else
            fail "shellcheck ${script#"$ROOT_DIR"/}"
        fi
    done < <(find "$ROOT_DIR" -maxdepth 2 -name '*.sh' -print0)
else
    echo "  [SKIP] shellcheck not installed"
fi

echo "=== 3. JSON config validation ==="
while IFS= read -r -d '' jf; do
    if python3 -m json.tool "$jf" >/dev/null 2>&1; then
        pass "valid JSON: ${jf#"$ROOT_DIR"/}"
    else
        fail "invalid JSON: ${jf#"$ROOT_DIR"/}"
    fi
done < <(find "$ROOT_DIR/configs" -name '*.json' -print0)

echo "=== 4. Required config files exist ==="
required_files=(
    "setup-asus.sh"
    "init.sh"
    "mount-nas.sh"
    "configs/XCompose"
    "configs/fcitx5/profile"
    "configs/hypr/input.lua"
    "configs/hypr/bindings.lua"
    "configs/hypr/autostart.lua"
    "configs/omarchy/shell.json"
    "configs/omarchy/keyboard-layouts"
    "configs/omarchy/plugins/rvs.monitor/manifest.json"
    "configs/omarchy/plugins/rvs.monitor/Panel.qml"
    "configs/omarchy/plugins/rvs.monitor/toggle-monitor.sh"
    "configs/ssh/10-rvs-password.conf"
    "configs/udev/99-asus-fan-pwm.rules"
    "configs/sysctl.d/99-swapfile.conf"
    "configs/systemd/oomd.conf.d/20-swap-limit.conf"
    "configs/systemd/user/mount-nas.service"
    "configs/systemd/user/lan-mouse.service"
    "configs/systemd/user/process-compose.service"
    "configs/process-compose/process-compose.yaml"
    "configs/otelcol/otelcol.yaml"
    "configs/obi/obi.yaml"
    "configs/systemd/system/obi-netflows.service"
    "utils/install-obi.sh"
    "utils/swapfile.sh"
    "configs/plymouth/rj/logo.png"
    "configs/plymouth/rj/progress_bar.png"
    "configs/plymouth/rj/shutdown.png"
    "configs/limine/rj-limine.png"
    "configs/splash/Logo.qml"
    "configs/splash/omarchy-launch-shell"
    "configs/initcpio/install/rj-splash"
    "configs/mkinitcpio.conf.d/99-rj-splash.conf"
    "configs/lock/rj-lock-logo.qml"
)
for rel in "${required_files[@]}"; do
    if [[ -s "$ROOT_DIR/$rel" ]]; then
        pass "exists: $rel"
    else
        fail "missing or empty: $rel"
    fi
done

echo "=== 5. Plymouth & Limine PNG validation ==="
for img in configs/plymouth/rj/logo.png configs/plymouth/rj/progress_bar.png configs/plymouth/rj/shutdown.png configs/limine/rj-limine.png; do
    if file "$ROOT_DIR/$img" | grep -q "PNG image data"; then
        pass "valid PNG: $img"
    else
        fail "not a valid PNG: $img"
    fi
done

echo "=== 6. Secret-leak check ==="
if grep -rnE 'NAS_PASSWORD="[^$]|LINUX_PASSWORD="[^$]|secret=[A-Za-z0-9+/=]{16,}' \
    "$ROOT_DIR"/*.sh "$ROOT_DIR/configs" >/dev/null 2>&1; then
    fail "hardcoded secret detected in repository files!"
else
    pass "no hardcoded secrets detected"
fi

echo "=== 7. Path consistency check ==="
if grep -q 'dev/scripts/init.sh' "$ROOT_DIR/setup-asus.sh"; then
    fail "setup-asus.sh still references old dev/scripts/init.sh"
else
    pass "setup-asus.sh references dev/setup-asus/init.sh"
fi

echo "=== 8. Memory & swap configuration ==="
if grep -qx 'vm.swappiness=10' "$ROOT_DIR/configs/sysctl.d/99-swapfile.conf"; then
    pass "swappiness drop-in sets 10"
else
    fail "swappiness drop-in missing vm.swappiness=10"
fi
if grep -qx 'SwapUsedLimit=90%' "$ROOT_DIR/configs/systemd/oomd.conf.d/20-swap-limit.conf"; then
    pass "oomd drop-in sets 90% swap limit"
else
    fail "oomd drop-in missing SwapUsedLimit=90%"
fi
if grep -q 'btrfs filesystem mkswapfile' "$ROOT_DIR/utils/swapfile.sh"; then
    pass "swapfile helper uses btrfs mkswapfile"
else
    fail "swapfile helper does not create a btrfs swapfile"
fi

echo "=== 9. Unified process-compose host supervisor ==="
if grep -qx 'Environment="PROCESS_COMPOSE_BIND_ADDR=127.0.0.1"' "$ROOT_DIR/configs/systemd/user/process-compose.service"; then
    pass "process-compose.service binds the API to 127.0.0.1 by default"
else
    fail "process-compose.service missing Environment=\"PROCESS_COMPOSE_BIND_ADDR=127.0.0.1\""
fi
if grep -q -- 'ExecStart=%h/.local/bin/process-compose up -f %h/.config/process-compose/process-compose.yaml --address ${PROCESS_COMPOSE_BIND_ADDR} -p 9001 -t=false' "$ROOT_DIR/configs/systemd/user/process-compose.service"; then
    pass "process-compose.service listens on \${PROCESS_COMPOSE_BIND_ADDR}:9001 headless"
else
    fail "process-compose.service missing --address \${PROCESS_COMPOSE_BIND_ADDR} -p 9001 -t=false"
fi
if grep -qx 'StandardOutput=null' "$ROOT_DIR/configs/systemd/user/process-compose.service"; then
    pass "process-compose.service discards duplicated child stdout"
else
    fail "process-compose.service missing StandardOutput=null"
fi
if grep -qx 'StandardError=append:%h/.config/process-compose/logs/process-compose.stderr.log' "$ROOT_DIR/configs/systemd/user/process-compose.service"; then
    pass "process-compose.service appends stderr to process-compose.stderr.log"
else
    fail "process-compose.service missing StandardError=append:%h/.config/process-compose/logs/process-compose.stderr.log"
fi
if grep -q 'port: 9002' "$ROOT_DIR/configs/process-compose/process-compose.yaml"; then
    pass "process-compose.yaml enables MCP server on port 9002"
else
    fail "process-compose.yaml missing MCP server on port 9002"
fi
if grep -q 'otelcol-host:' "$ROOT_DIR/configs/process-compose/process-compose.yaml"; then
    pass "process-compose.yaml runs otelcol-host agent"
else
    fail "process-compose.yaml missing otelcol-host agent"
fi
if grep -q 'obi_network_flow_bytes:' "$ROOT_DIR/configs/obi/obi.yaml" && grep -q 'name: motog8power' "$ROOT_DIR/configs/obi/obi.yaml"; then
    pass "obi.yaml configures eBPF network flows with named homelab CIDRs"
else
    fail "obi.yaml missing obi_network_flow_bytes or named CIDRs"
fi
if grep -q 'ExecStart=/usr/local/bin/obi -config /etc/obi/obi.yaml' "$ROOT_DIR/configs/systemd/system/obi-netflows.service"; then
    pass "obi-netflows.service runs /usr/local/bin/obi with /etc/obi/obi.yaml"
else
    fail "obi-netflows.service missing expected ExecStart"
fi

echo "=== 10. Lan-Mouse upstream release setup ==="
if grep -rnE 'dev/lan-mouse|app/lan-mouse-linux-x86_64' \
    "$ROOT_DIR/setup-asus.sh" \
    "$ROOT_DIR/init.sh" \
    "$ROOT_DIR/configs/applications/de.feschber.LanMouse.desktop" \
    "$ROOT_DIR/configs/systemd/user/lan-mouse.service" >/dev/null 2>&1; then
    fail "stale local-build or ~/app lan-mouse path still present"
else
    pass "no stale local-build or ~/app lan-mouse paths"
fi
if grep -qx 'ExecStart=%h/.local/bin/lan-mouse daemon' "$ROOT_DIR/configs/systemd/user/lan-mouse.service"; then
    pass "lan-mouse.service runs %h/.local/bin/lan-mouse daemon"
else
    fail "lan-mouse.service missing ExecStart=%h/.local/bin/lan-mouse daemon"
fi
if grep -qx 'Exec=lan-mouse' "$ROOT_DIR/configs/applications/de.feschber.LanMouse.desktop"; then
    pass "LanMouse desktop entry uses Exec=lan-mouse"
else
    fail "LanMouse desktop entry missing Exec=lan-mouse"
fi
if grep -q 'github:feschber/lan-mouse@latest' "$ROOT_DIR/setup-asus.sh"; then
    pass "setup-asus.sh installs lan-mouse from GitHub releases via mise"
else
    fail "setup-asus.sh missing mise github:feschber/lan-mouse@latest install"
fi

echo "=== 11. OpenTelemetry collector (otelcol-host) ==="
OTEL_CONFIG="$ROOT_DIR/configs/otelcol/otelcol.yaml"
if grep -q 'force_flush_period: 0' "$OTEL_CONFIG"; then
    pass "otelcol.yaml filelog disables force flush (force_flush_period: 0)"
else
    fail "otelcol.yaml filelog missing force_flush_period: 0"
fi
if grep -q 'on_truncate: read_new' "$OTEL_CONFIG"; then
    pass "otelcol.yaml filelog resumes at the new end on truncation (on_truncate: read_new)"
else
    fail "otelcol.yaml filelog missing on_truncate: read_new"
fi
if grep -q 'on_error: send' "$OTEL_CONFIG" && ! grep -q 'on_error: drop' "$OTEL_CONFIG"; then
    pass "otelcol.yaml json_parser keeps non-JSON lines (on_error: send, no on_error: drop)"
else
    fail "otelcol.yaml json_parser must use on_error: send and no on_error: drop"
fi
if grep -Fq 'expr: '\''attributes.process == "otelcol-host"'\''' "$OTEL_CONFIG"; then
    pass "otelcol.yaml drops the collector's own (otelcol-host) log lines"
else
    fail "otelcol.yaml missing otelcol-host filter"
fi
if grep -q 'key: deployment.environment.name' "$OTEL_CONFIG" && ! grep -q 'key: deployment.environment$' "$OTEL_CONFIG"; then
    pass "otelcol.yaml uses deployment.environment.name (not the legacy deployment.environment)"
else
    fail "otelcol.yaml must use deployment.environment.name without legacy deployment.environment"
fi
if grep -q 'key: host.name' "$OTEL_CONFIG" && grep -q 'value: asus' "$OTEL_CONFIG"; then
    pass "otelcol.yaml sets host.name=asus resource attribute"
else
    fail "otelcol.yaml missing host.name=asus resource attribute"
fi
if grep -q 'endpoint: 127.0.0.1:4318' "$OTEL_CONFIG"; then
    pass "otelcol.yaml OTLP/HTTP receiver listens on 127.0.0.1:4318"
else
    fail "otelcol.yaml missing OTLP/HTTP receiver on 127.0.0.1:4318"
fi
if grep -q 'endpoint: 127.0.0.1:13133' "$OTEL_CONFIG"; then
    pass "otelcol.yaml health_check listens on 127.0.0.1:13133"
else
    fail "otelcol.yaml missing health_check on 127.0.0.1:13133"
fi
if grep -q 'stream-name: homelab_logs' "$OTEL_CONFIG" && grep -q 'receivers: \[filelog/process_compose, otlp\]' "$OTEL_CONFIG"; then
    pass "otelcol.yaml logs/homelab pipeline ships filelog+otlp to homelab_logs"
else
    fail "otelcol.yaml missing logs/homelab pipeline or homelab_logs exporter"
fi
if python3 -c 'import yaml' >/dev/null 2>&1; then
    if python3 -c 'import sys, yaml; yaml.safe_load(open(sys.argv[1]))' "$OTEL_CONFIG" >/dev/null 2>&1; then
        pass "otelcol.yaml is valid YAML"
    else
        fail "otelcol.yaml is not valid YAML"
    fi
else
    echo "  [SKIP] PyYAML not installed"
fi
if [[ -x "$HOME/.local/bin/otelcol-host" ]]; then
    if OPENOBSERVE_AUTH_B64="$(cat "$HOME/.config/otelcol/.auth_b64" 2>/dev/null || echo test)" \
        "$HOME/.local/bin/otelcol-host" validate --config="$OTEL_CONFIG" >/dev/null 2>&1; then
        pass "otelcol-host validate --config=configs/otelcol/otelcol.yaml"
    else
        fail "otelcol-host validate --config=configs/otelcol/otelcol.yaml"
    fi
else
    echo "  [SKIP] otelcol-host not installed"
fi

echo ""
echo "Summary: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
