# setup-asus

Complete provisioning scripts and dotfiles for the **ASUS K501UX** running **Omarchy Linux** (Arch + Hyprland + Quickshell).

## What's Included

- **Hyprland & Input** (`configs/hypr/`, `configs/XCompose`, `configs/fcitx5/`, `configs/omarchy/keyboard-layouts`):
  - US-International layout with dead keys + `<dead_acute> <c>` $\rightarrow$ `ç` / `Ç` via `~/.XCompose` and Fcitx5 (`keyboard-us-intl`).
  - Custom clipboard shortcuts, touchpad gestures, and lid-close clamshell policy.
- **Omarchy Shell & Bar** (`configs/omarchy/shell.json`, `configs/omarchy/extensions/`):
  - Bar layout with `rvs.asus-fan` ([`rodvieirasilva/omarchy-asus-fan`](https://github.com/rodvieirasilva/omarchy-asus-fan)), `dc.ai-usage`, `soundthis`, and Google Drive.
  - Persistent `performance` power profile and stay-awake idle config.
- **ASUS Fan Control udev Rule** (`configs/udev/99-asus-fan-pwm.rules`):
  - Grants `wheel` group write permissions on `asus-nb-wmi` `pwm1_enable` (`0` = Full Speed, `2` = BIOS Auto).
- **Custom RJ Blue Plymouth Boot Splash & Bootloader** (`configs/plymouth/rj/`):
  - Personalized blue romantic `R ♥ J` calligraphy splash screen (Great Vibes font, matching blue progress bar on `#1a1b26`) and 5-second Limine boot timeout.
- **OpenSSH Server** (`configs/ssh/10-rvs-password.conf`):
  - Enables `sshd` for user `rvs` with password authentication (`PermitRootLogin no`) and UFW rate-limiting rule.
- **Networking, NAS & Peripherals** (`mount-nas.sh`, `configs/systemd/`, `configs/lan-mouse/`, `configs/remmina/`):
  - Auto-mounting Ryzen NAS SMB share (`~/NAS`) with boot-time network retry.
  - Lan-Mouse, Canon PIXMA G3010 printer/scanner, PhoneCam (`v4l2loopback`), and lid/hibernation policies.

## Usage

1. Create `~/.credentials` (not tracked in git) with:
   ```bash
   LINUX_PASSWORD="..."
   NAS_USER="rvsil"
   NAS_PASSWORD="..."
   ```
2. Run the provisioning script:
   ```bash
   ./setup-asus.sh
   ```

## Tests

```bash
./tests/test_setup.sh
```

GitHub Actions automatically runs syntax validation, `shellcheck`, config integrity checks, and secret-leak checks on every push and pull request.
