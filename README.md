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
| **Host Process Compose** | `configs/process-compose/process-compose.yaml`, `configs/systemd/user/process-compose.service` | Unified host `process-compose.service` (`:9001` API/UI, `:9002` MCP SSE) supervising all local ASUS services (starting with [`rj-home-skill`](https://github.com/rodvieirasilva/rj-home-skill)) |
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
