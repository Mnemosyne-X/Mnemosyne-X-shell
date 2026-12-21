# Mnemosyne-X

A customized **Hyprland** desktop for Arch Linux, plus a safety-first installer
that deploys it: dry-run by default, backups before every overwrite, and
rollback if a deployment fails.

> **Status:** v1.0.x. The installer is covered by automated tests, but a
> complete install on a fresh Arch machine has **not** been verified yet.
> Try it in a VM or a spare user account first, and read
> [Limitations](#limitations).

## What's included

| Component | Purpose |
| --------- | ------- |
| `config/hypr` | Hyprland configuration (Lua) and hyprlock |
| `config/waybar` | Status bar, sidebar, Catppuccin themes and helper scripts |
| `config/local/bin` | Utility scripts, including the `argus` maintenance toolkit |
| `installer/`, `install.sh` | Modular installer (stages, engines, manifest) |

Optional applications (Quickshell, Rofi, Kitty, Fastfetch) are listed in the
manifest. If their `config/<app>` directory is not present in the repository,
they are skipped with a warning.

## Requirements

- Arch Linux or an Arch-based distribution (detected through `ID` / `ID_LIKE`)
- `pacman` and `sudo`
- Python **3.11 or newer** and Bash
- A Hyprland release that supports the Lua configuration used here
  (`config/hypr/hyprland.lua`)
- Run as a **normal user**. The installer refuses to run as root.

## Install

```bash
git clone https://github.com/Mnemosyne-X/Mnemosyne-X-shell.git
cd Mnemosyne-X-shell

./install.sh --dry-run    # inspect only; nothing is changed (default)
./install.sh --apply      # install, with a confirmation at each stage
```

In `--apply` mode the installer runs these stages, asking before each one that
changes your system:

1. **Preflight**: not root, Arch-compatible, Python version, project layout.
2. **Hardware detection**: reads monitors through `hyprctl`. Non-fatal.
3. **Dependencies**: installs missing packages from the manifest with
   `sudo pacman -S --needed`.
4. **Configuration adaptation**: interactive monitor and temperature-sensor
   setup.
5. **Deployment**: copies configs into `~/.config` as one transaction
   (generic engine + Waybar engine). Any failure rolls everything back.
6. **Local bin**: copies scripts to `~/.local/bin`. Existing files are skipped.
7. **Validation**: manifest, Python syntax and shell syntax checks.

## What it changes on your system

| Location | What happens |
| -------- | ------------ |
| `~/.config/hypr`, `~/.config/waybar` (and optional apps) | Files are **replaced** after being backed up |
| `~/.local/bin` | New scripts are added; existing files are never overwritten |
| `~/.local/state/mnemosyne/` | Backups and Waybar's managed-file record |
| System packages | Installed with `pacman` after you confirm |

Nothing is merged: if you have edited a managed file, your version is saved to
the backup directory and then replaced. Files the repository no longer ships
are removed only if you have not modified them.

### Restoring a backup

Backups live in `~/.local/state/mnemosyne/backups/<timestamp>/`. Copy the files
you want back into place.

## Not included: things you provide yourself

- `~/.config/hypr/pfp.webp`: profile picture shown by hyprlock
- `~/Pictures/wallpapers/w0.jpg`: hyprlock background
- `~/.config/protonvpn/random-server.sh` plus WireGuard configs: used by the
  sidebar VPN toggle, which writes `/etc/wireguard/wg0.conf` via `sudo`
- Rofi launcher scripts under `~/.config/rofi` (used by the keybindings) unless
  `config/rofi` is added to the repository

## Packages the config expects

The installer installs only the packages declared in
`installer/applications/manifest.toml`. The configuration also references
these, which you install yourself (some may be AUR-only):

- **Desktop:** `swaync`, `wl-clipboard`, `cliphist`, `libnotify`, `wvkbd`
- **Apps used by keybindings:** `dolphin`, `firefox`, `neovim`, `kooha`,
  `yazi`, `torbrowser-launcher`, `localsend`
- **Media and wallpaper:** `mpv`, `mpvpaper`, `playerctl`, `pipewire`,
  `pipewire-pulse`, `wireplumber`
- **Waybar helpers:** `networkmanager`, `bluez`, `bluez-utils`,
  `brightnessctl`, `fzf`, `curl`, `pacman-contrib`, `lm_sensors`, `psensor`,
  `btop`, `nvtop`, `ncdu`
- **Fonts:** `otf-commit-mono-nerd`, `ttf-jetbrains-mono-nerd`

## Privacy and `sudo` notes

- The Waybar weather widget requests `wttr.in`, which sees your IP address and
  approximate location.
- Several `argus` scripts call `sudo` for `pacman`, `ufw`/`nft` and similar.
  Read them before running them.

## Adding an application

Add an entry to `installer/applications/manifest.toml`:

```toml
[applications.myapp]
description = "My application"
required = false            # false: skipped if config/myapp is missing
packages = ["myapp"]
config_source = "config/myapp"
config_destination = "~/.config/myapp"
```

Then check it with `python3 installer/validate-manifest.py`.

## Development

```bash
python3 -m pytest tests          # unit + integration tests (use temp dirs only)
python3 installer/validate-manifest.py
shellcheck -S error $(git ls-files '*.sh')
```

CI runs the same checks on an Arch container for every push and pull request.

```
install.sh                 entry point
installer/core/            logging, errors, preflight checks
installer/engines/         package manager, config deployer, coordinator
installer/stages/          the numbered installation stages
installer/applications/    manifest.toml
scripts/                   Waybar deployer, local-bin installer, configurators
tests/                     tests (never touch your real ~/.config)
config/                    the configurations that get deployed
```

## Limitations

- No complete fresh-machine Arch install has been verified yet.
- Deployment rollback runs in-process. There is no crash-recovery journal, so a
  power loss mid-deployment may need manual recovery from the backup directory.
- Configurations are replaced, not merged.
- Arch and Arch-based distributions only.

## License

MIT. See [LICENSE](LICENSE). The color palettes come from
[Catppuccin](https://github.com/catppuccin/catppuccin) (MIT).

<!-- TODO: credit any other upstream projects the Waybar configuration is adapted from. -->
