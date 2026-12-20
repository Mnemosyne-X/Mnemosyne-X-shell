
#!/usr/bin/env python3
"""Mnemosyne-X application and dependency installer for Arch Linux."""

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path


# Packages used by the active Mnemosyne-X configuration.
# Package availability is checked against the user's enabled Pacman repositories.
PACKAGES = [
    # Desktop and window manager
    "hyprland",
    "waybar",
    "kitty",
    "rofi",
    "swaync",
    "quickshell",

    # Applications referenced by keybindings
    "dolphin",
    "firefox",
    "neovim",
    "kooha",
    "yazi",
    "torbrowser-launcher",
    "localsend",
    "wvkbd",

    # Clipboard and desktop integration
    "wl-clipboard",
    "cliphist",
    "libnotify",

    # Audio and media
    "pipewire",
    "pipewire-pulse",
    "wireplumber",
    "playerctl",
    "mpv",
    "mpvpaper",

    # Network and Bluetooth
    "networkmanager",
    "bluez",
    "bluez-utils",

    # Waybar scripts and system utilities
    "brightnessctl",
    "fzf",
    "curl",
    "pacman-contrib",
    "lm_sensors",
    "psensor",
    "btop",
    "nvtop",
    "ncdu",

    # Fonts referenced by the Waybar styling
    "otf-commit-mono-nerd",
    "ttf-jetbrains-mono-nerd",

    # Utilities used by desktop scripts
    "util-linux",
    "procps-ng",
]


def run(command, *, capture=False):
    return subprocess.run(
        command,
        text=True,
        stdout=subprocess.PIPE if capture else None,
        stderr=subprocess.PIPE if capture else None,
        check=False,
    )


def check_arch():
    os_release = Path("/etc/os-release")

    if not os_release.exists():
        raise RuntimeError("/etc/os-release was not found.")

    values = {}

    for line in os_release.read_text().splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values[key] = value.strip().strip('"')

    distro_id = values.get("ID", "").lower()
    id_like = values.get("ID_LIKE", "").lower()

    if distro_id != "arch" and "arch" not in id_like.split():
        raise RuntimeError(
            "This installer currently supports Arch Linux and "
            "Arch-based distributions only."
        )

    if not shutil.which("pacman"):
        raise RuntimeError("Pacman was not found.")


def package_installed(package):
    result = run(["pacman", "-Q", package], capture=True)
    return result.returncode == 0


def package_available(package):
    result = run(["pacman", "-Si", package], capture=True)
    return result.returncode == 0


def inspect_packages():
    installed = []
    available = []
    unavailable = []

    print("\nChecking package status...\n")

    for index, package in enumerate(PACKAGES, start=1):
        print(
            f"\r[{index}/{len(PACKAGES)}] Checking {package:<30}",
            end="",
            flush=True,
        )

        if package_installed(package):
            installed.append(package)
        elif package_available(package):
            available.append(package)
        else:
            unavailable.append(package)

    print("\n")
    return installed, available, unavailable


def show_list(title, packages):
    print(f"\n{title} ({len(packages)}):")

    if packages:
        for package in packages:
            print(f"  [x] {package}")
    else:
        print("  None")


def main():
    parser = argparse.ArgumentParser(
        description="Install Mnemosyne-X applications and dependencies."
    )
    parser.add_argument(
        "--check-only",
        action="store_true",
        help="Inspect packages without installing anything.",
    )
    args = parser.parse_args()

    try:
        check_arch()

        print("========================================")
        print("       MNEMOSYNE-X INSTALLER")
        print("========================================")
        print("Distribution: Arch Linux / Arch-based")
        print(f"Packages in manifest: {len(PACKAGES)}")

        installed, available, unavailable = inspect_packages()

        show_list("Already installed", installed)
        show_list("Available for installation", available)
        show_list("Unavailable in enabled repositories", unavailable)

        if args.check_only:
            print("\nCheck complete. Nothing was installed.")
            return 0

        if not available:
            print("\nAll available packages are already installed.")
            if unavailable:
                print(
                    "Some packages still need manual review "
                    "(see unavailable list above)."
                )
            return 0

        print("\nInstallation plan:")
        print(f"  Install: {len(available)} packages")
        print(f"  Already present: {len(installed)} packages")
        print(f"  Unavailable: {len(unavailable)} packages")

        print(
            "\nThe installation uses 'pacman -Syu'. "
            "This performs a full system upgrade as well as "
            "installing the missing packages."
        )
        print("Pacman will display its own final transaction summary.")

        answer = input("\nProceed? [y/N]: ").strip().lower()

        if answer not in ("y", "yes"):
            print("Installation cancelled. No packages were installed.")
            return 0

        print("\nChecking sudo permissions...")
        if run(["sudo", "-v"]).returncode != 0:
            raise RuntimeError("Could not obtain sudo permissions.")

        command = [
            "sudo",
            "pacman",
            "-Syu",
            "--needed",
            *available,
        ]

        print("\nStarting package installation...\n")
        result = run(command)

        if result.returncode != 0:
            print("\nPacman reported an installation error.")
            print("Review its output above before retrying.")
            return result.returncode

        print("\nVerifying installed packages...\n")

        verified = []
        missing = []

        for package in available:
            if package_installed(package):
                verified.append(package)
            else:
                missing.append(package)

        show_list("Successfully verified", verified)
        show_list("Not verified", missing)

        print("\n========================================")
        if not missing:
            print("INSTALLATION VERIFICATION COMPLETE")
        else:
            print("INSTALLATION INCOMPLETE")
        print("========================================")

        if unavailable:
            print(
                "\nSome packages were unavailable in the enabled "
                "repositories. They were not installed."
            )

        return 1 if missing else 0

    except (RuntimeError, OSError) as error:
        print(f"\nERROR: {error}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        print("\nInterrupted by user.")
        return 130


if __name__ == "__main__":
    sys.exit(main())
