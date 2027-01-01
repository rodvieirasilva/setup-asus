# setup-asus

[![CI](https://github.com/rodvieirasilva/setup-asus/actions/workflows/ci.yml/badge.svg)](https://github.com/rodvieirasilva/setup-asus/actions/workflows/ci.yml)

Personal provisioning scripts, dotfiles, and system policies for the **ASUS K501UX** running **Omarchy Linux** (Arch Linux + Hyprland + Quickshell).

## Bootloader & Loading Screen (`RJ` Blue Theme)

### Limine Bootloader (5s auto-boot)
![RJ Blue Limine Bootloader](configs/limine/preview.png)

### Plymouth Loading Screen (`rj` theme)
![RJ Blue Plymouth Boot Splash](configs/plymouth/rj/preview.png)

> Rendered in **Great Vibes** calligraphy (`R ♥ J`) in sapphire/sky blue (`#7aa2f7` / `#7dcfff`) on Omarchy's `#1a1b26` background. Installed as an independent Plymouth theme (`/usr/share/plymouth/themes/rj/`) plus a matching Limine wallpaper (`/boot/rj-limine.png`, 5s timeout on `linux-omarchy`).

### Boot Splash, Login, Shutdown, Lock & Screensaver Branding (Omarchy 4.6)

> Omarchy 4.6 replaced SDDM with `greetd`, Plymouth boot with `omarchy-splash` (Quickshell in initramfs), and logout/shutdown with `ShutdownCover.qml` + Plymouth reading `/var/lib/omarchy/login/shutdown.png`. `setup-asus.sh` keeps a user-owned copy of the splash UI in `/usr/local/share/rj-splash/ui/` with our RJ `Logo.qml`, installs an update-safe `rj-splash` mkinitcpio hook (`/etc/initcpio/install/rj-splash` + `/etc/mkinitcpio.conf.d/99-rj-splash.conf`) so the boot/LUKS unlock screen keeps the RJ logo across kernel/Omarchy updates, wraps `omarchy-launch-shell` in `/usr/local/bin/` so the startup cover transition also shows the RJ logo, points `greetd` at `/etc/greetd/rj-greeter`, replaces `/var/lib/omarchy/login/shutdown.png` and `/usr/share/plymouth/themes/rj/shutdown.png` with the 8-bit RJ shutdown logo, clones `omarchy.lock` with the RJ logo, and generates the idle screensaver art from the same logo.

---

## What's Included

| Area | Files | Details |
| :--- | :--- | :--- |
| **Hyprland & Input** | `configs/hypr/`, `configs/XCompose`, `configs/fcitx5/`, `configs/omarchy/keyboard-layouts` | US-International dead keys + `' + c` $\rightarrow$ `ç` / `Ç` via `~/.XCompose` & Fcitx5 (`keyboard-us-intl`), universal clipboard shortcuts, 3-finger gestures, clamshell lid policy |
| **Omarchy Shell & Bar** | `configs/omarchy/shell.json`, `configs/omarchy/extensions/` | Custom top bar layout with `rvs.asus-fan` ([`omarchy-asus-fan`](https://github.com/rodvieirasilva/omarchy-asus-fan)), `dc.ai-usage`, `soundthis`, and Google Drive; `performance` AC power profile & stay-awake idle config |
| **ASUS Fan Control** | `configs/udev/99-asus-fan-pwm.rules` | Grants `wheel` group write access to `asus-nb-wmi` `pwm1_enable` (`0` = Full Speed, `2` = BIOS Auto) |
| **Boot Splash & Bootloader** | `configs/plymouth/rj/` | Blue `R ♥ J` Plymouth splash (`Theme=rj`) + 5-second Limine boot timeout + automatic `limine-mkinitcpio` UKI rebuild |
| **OpenSSH Server** | `configs/ssh/10-rvs-password.conf`, `ssh.local/` (ignored) | Enables `sshd` for `rvs` with password auth (`PermitRootLogin no`), UFW `limit 22/tcp`, and authorizes the PicoClaw phone agent key from gitignored `ssh.local/id_ed25519.pub` |
| **Host Process Compose** | `configs/process-compose/process-compose.yaml`, `configs/systemd/user/process-compose.service` | Unified host `process-compose.service` (`127.0.0.1:9001` API/UI, `:9002` MCP SSE) supervising all local ASUS services (starting with [`rj-home-skill`](https://github.com/rodvieirasilva/rj-home-skill)); stdout is discarded (process-compose duplicates child lines there) and stderr goes to `~/.config/process-compose/logs/process-compose.stderr.log` |
| **Host Observability** | `configs/otelcol/otelcol.yaml` | `otelcol-host` agent: host metrics (`Infrastructure → Hosts` as `asus`), `process-compose.log` → `homelab_logs`, local OTLP/HTTP relay on `127.0.0.1:4318`, health on `127.0.0.1:13133` |
| **NAS, Peripherals & Power** | `mount-nas.sh`, `configs/systemd/`, `configs/lan-mouse/`, `configs/remmina/`, `configs/sudoers.d/` | Auto-mounting Ryzen NAS SMB share (`~/NAS`) with boot-time network retry, Lan-Mouse, Canon PIXMA G3010 printer/scanner, PhoneCam (`v4l2loopback`), and lid/hibernation policies |
| **Memory & Swap** | `configs/sysctl.d/99-swapfile.conf`, `configs/systemd/oomd.conf.d/20-swap-limit.conf`, `utils/swapfile.sh` | 16 GiB btrfs overflow swapfile at `/swap/swapfile` (prio 0) behind Omarchy's zram (prio 100), `vm.swappiness=10` so cold pages reach disk before pressure spikes, and oomd's documented 90% swap limit instead of a local 85% override |

---

## Memory & Swap

- **zram** (priority 100) is Omarchy's hot compressed swap and is left to its own `90-omarchy.conf` tuning (`min(ram/2, 8G)`, `lzo-rle`).
- **Disk overflow** is `/swap/swapfile` at priority 0, kept at 16 GiB by `utils/swapfile.sh` (btrfs `mkswapfile`, NOCOW + preallocated). It is never shrunk.
- **`vm.swappiness=10`** (`configs/sysctl.d/99-swapfile.conf`) overrides Omarchy's zram-only `vm.swappiness=1`, which leaves the disk swapfile idle until reclaim is already stalling.
- **oomd** stays at the documented `SwapUsedLimit=90%` (`configs/systemd/oomd.conf.d/20-swap-limit.conf`); the local 85% override killed apps at ~16 GiB of swap before the disk swapfile was exhausted.
- Hibernation remains disabled (§5.6). If it is ever re-enabled, run `sudo omarchy-hibernation-setup` after changing the swapfile size so `resume_offset` is refreshed.

---

## Host Observability (`process-compose` → `otelcol-host` → OpenObserve)

The Asus runs a minimal OpenTelemetry Collector (`otelcol-host`) as a process of the user
`process-compose.service` stack. The as-code source is
[`configs/otelcol/otelcol.yaml`](configs/otelcol/otelcol.yaml); `setup-asus.sh` installs it
to `~/.config/otelcol/otelcol.yaml` and writes the Basic-auth value to the 0600 file
`~/.config/otelcol/.auth_b64` (from `OPENOBSERVE_USER`/`OPENOBSERVE_PASSWORD` in
`~/.credentials`).

### Pipelines

| Pipeline | Receivers | Exporters / destination |
| :--- | :--- | :--- |
| `metrics/hostmetrics` | `hostmetrics`, `otlp` | `otlphttp/openobserve` → OpenObserve `default` stream (`Infrastructure → Hosts` as `asus`); also relays OTLP metrics |
| `logs/homelab` | `filelog/process_compose`, `otlp` | `otlphttp/openobserve_logs` → `homelab_logs` |
| `traces/homelab` | `otlp` | `otlphttp/openobserve` → OpenObserve traces |

Resource attributes added by `processors.resource/host` to every record that passes through:

| Attribute | Value |
| :--- | :--- |
| `host.name` / `host.id` | `asus` |
| `host.arch` | `amd64` |
| `os.type` | `linux` |
| `os.description` | `Arch Linux / Omarchy (Asus)` |
| `deployment.environment.name` | `homelab` |

`service.name` and `service.version` are not overwritten by the collector: OTLP senders set
their own, and the collector's own resource is `service.name=otelcol-host` with the build's
`service.version` (currently `0.167.0`).

### `filelog/process_compose` settings

`otelcol-host` tails `/home/rvs/.config/process-compose/logs/process-compose.log` (the
process-compose `log_location`, one JSON object per process line) with:

- `force_flush_period: 0` — wait for the newline instead of the default 500 ms force flush,
  which split long lines written in chunks into partial JSON fragments (`json_parser` errors
  and garbage entries).
- `on_truncate: read_new` — if the log is truncated in place, continue from the new end.
- `json_parser` with `on_error: send` — non-JSON lines are kept as plain text instead of
  being dropped.
- `filter` `attributes.process == "otelcol-host"` — drops the collector's own log lines so
  there is no ingestion feedback loop.
- `move` `attributes.message` → `body` so OpenObserve's `parse_homelab_logs` VRL sees the
  inner app message.

process-compose echoes every child line to its own stdout (a duplicate of
`process-compose.log`). `process-compose.service` therefore uses `StandardOutput=null` and
`StandardError=append:%h/.config/process-compose/logs/process-compose.stderr.log`.

### Adding an app

**App managed by process-compose (the normal case):** add it to
[`configs/process-compose/process-compose.yaml`](configs/process-compose/process-compose.yaml)
and make it log one JSON object per line on stdout/stderr, e.g.:

```json
{"level":"info","logger":"my_app::http","message":"request completed","request_id":"r1","method":"GET","route":"/healthz","status":200,"duration_ms":1.2}
```

Do **not** enable a second direct OTLP exporter in that app: the `filelog` receiver already
ships its lines from `process-compose.log` to `homelab_logs`, with `process` set to the
process-compose process name. Non-JSON lines are still shipped as plain text.

**App NOT managed by process-compose** (systemd user service, desktop app, script): send
OTLP/HTTP JSON to the local relay at `http://127.0.0.1:4318/v1/logs` with at least
`service.name` and `service.version` resource attributes (the collector adds `host.name=asus`
and `deployment.environment.name=homelab`). Example:

```bash
curl -s -H 'Content-Type: application/json' \
  -d '{"resourceLogs":[{"resource":{"attributes":[
    {"key":"service.name","value":{"stringValue":"my-service"}},
    {"key":"service.version","value":{"stringValue":"1.0.0"}}]},
    "scopeLogs":[{"logRecords":[{
      "timeUnixNano":"'"$(date +%s%N)"'","severityText":"INFO",
      "body":{"stringValue":"{\"level\":\"info\",\"message\":\"hello\"}"}}]}]}]}' \
  http://127.0.0.1:4318/v1/logs
```

The relay accepts `/v1/logs` (→ `homelab_logs`), `/v1/metrics` and `/v1/traces`. The
OpenObserve auth header and `stream-name: homelab_logs` header are set by the collector, so
local senders do not need credentials.

### Operating and troubleshooting

```bash
# validate the config (repo copy or deployed copy)
OPENOBSERVE_AUTH_B64="$(cat ~/.config/otelcol/.auth_b64)" \
  ~/.local/bin/otelcol-host validate --config=configs/otelcol/otelcol.yaml

# deploy the as-code config
cp configs/otelcol/otelcol.yaml ~/.config/otelcol/otelcol.yaml

# restart only the agent (never the whole process-compose stack for a collector change)
~/.local/bin/process-compose process restart otelcol-host -p 9001

# health check
curl -fsS http://127.0.0.1:13133/

# collector logs
~/.local/bin/process-compose process logs otelcol-host -p 9001
```

Check that Asus logs arrived in OpenObserve (`homelab_logs`):

```bash
set -a; source /home/rvs/.credentials; set +a
S=$(( ($(date +%s) - 900) * 1000000 )); E=$(( $(date +%s) * 1000000 ))
curl -s -u "$OPENOBSERVE_USER:$OPENOBSERVE_PASSWORD" \
  -H 'Content-Type: application/json' \
  -d "{\"query\":{\"sql\":\"SELECT * FROM \\\"homelab_logs\\\" WHERE host_name = 'asus' ORDER BY _timestamp DESC\",\"start_time\":$S,\"end_time\":$E,\"from\":0,\"size\":5}}" \
  'http://observe.home.arpa/api/default/_search?type=logs' | jq -c '.hits[0]'
```

Common symptoms:

- `json_parser ... invalid character` / `unexpected end of JSON input` in collector logs:
  the log file was read mid-line. Keep `force_flush_period: 0` and check whether the file was
  truncated; `on_truncate: read_new` resumes at the new end.
- Duplicate lines in `journalctl --user -u process-compose.service`: stdout is still attached
  to journald (the unit change needs a `systemctl --user daemon-reload` and service restart
  to take effect).
- `~/.config/process-compose/logs/process-compose.log` growth: it is the process-compose
  `log_location` and is not rotated by default. The `filelog` receiver drops `otelcol-host`
  lines to prevent its own error loop from feeding back into this file.

---

## Usage

1. Place the three required credential files in your home directory (never tracked in git):
   - `~/.credentials` (`LINUX_PASSWORD`, `NAS_USER`, `NAS_PASSWORD`)
   - `~/.smbcredentials` (SMB credentials)
   - `~/.client_secret.apps.googleusercontent.json` (Google Cloud Desktop OAuth credentials for `rclone` Google Drive)
2. Optionally keep the phone SSH client files in gitignored `ssh.local/` (a backup of the key pair and client config used by PicoClaw on the Moto G8 Power):
   - `ssh.local/id_ed25519` and `ssh.local/id_ed25519.pub` (the public key is added to `~/.ssh/authorized_keys` by `setup-asus.sh`)
   - `ssh.local/config` (the `Host asus` client config installed on the phone)
   - `ssh.local/known_hosts` and `ssh.local/authorized_keys` (local copies)
3. Run provisioning:
   ```bash
   ./setup-asus.sh
   ```

## Tests & CI

```bash
./tests/test_setup.sh
```

GitHub Actions (`.github/workflows/ci.yml`) runs `bash -n`, `shellcheck`, JSON validation, required file checks, PNG validation, path consistency, and secret-leak checks on every push and pull request.
