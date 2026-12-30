#!/usr/bin/env bash
# Install and enable OpenTelemetry eBPF Instrumentation (OBI) network flows
# on Asus -> local otelcol-host (127.0.0.1:4318) -> OpenObserve.
#
# Run with sudo: sudo ./utils/install-obi.sh
set -euo pipefail

OBI_VERSION="${OBI_VERSION:-v1.0.1}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIGS_DIR="$SCRIPT_DIR/configs"
USER_OBI_BIN="${SUDO_USER:+$(getent passwd "$SUDO_USER" | cut -d: -f6)/.local/bin/obi}"

if [[ ! -x /usr/local/bin/obi ]]; then
    if [[ -n "$USER_OBI_BIN" && -x "$USER_OBI_BIN" ]]; then
        echo "[-] Installing /usr/local/bin/obi from $USER_OBI_BIN..."
        install -m 0755 "$USER_OBI_BIN" /usr/local/bin/obi
    else
        echo "[-] Downloading OBI ${OBI_VERSION} (linux/amd64)..."
        tmp="$(mktemp -d)"
        trap 'rm -rf "$tmp"' EXIT
        asset="obi-${OBI_VERSION}-linux-amd64.tar.gz"
        base_url="https://github.com/open-telemetry/opentelemetry-ebpf-instrumentation/releases/download/${OBI_VERSION}"
        curl -fsSL -o "$tmp/$asset" "$base_url/$asset"
        curl -fsSL -o "$tmp/SHA256SUMS" "$base_url/SHA256SUMS"
        (cd "$tmp" && grep " ${asset}\$" SHA256SUMS | sha256sum -c -)
        tar -xzf "$tmp/$asset" -C "$tmp" obi
        install -m 0755 "$tmp/obi" /usr/local/bin/obi
    fi
fi

mkdir -p /etc/obi
install -m 0644 "$CONFIGS_DIR/obi/obi.yaml" /etc/obi/obi.yaml
install -m 0644 "$CONFIGS_DIR/systemd/system/obi-netflows.service" /etc/systemd/system/obi-netflows.service

systemctl daemon-reload
systemctl enable --now obi-netflows.service
systemctl restart obi-netflows.service
systemctl --no-pager --lines=5 status obi-netflows.service
