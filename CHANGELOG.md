# Changelog

All notable changes to this project are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Fixed
- Installer no longer aborts when an optional application's `config/<app>`
  directory is missing from the repository. Optional entries are skipped with
  a warning; `required = true` entries still fail. The manifest validator and
  the config deployer behave the same way.
- Shebang is now on line 1 in all scripts (it was on line 2 in 18 files, which
  breaks direct execution under some shells).
- `argus/network/overview.sh`: unclosed function (`fi` instead of `}`) caused a
  syntax error.
- `scripts/detect-hardware.sh`: replaced the `chr()` workaround with a plain
  `focused` lookup.
- `hyprlock.conf`: the date label was hard-coded; it now shows the current date.
- Optional-source handling is implemented in `validate_source`, so it
  works with the existing test stubs.
- Package manager: clearer messages for packages missing from enabled
  repositories (AUR) and for stale package databases.

### Removed
- Broken, machine-specific symlinks `config/local/bin/python3.12` and
  `config/local/bin/hyprconf2lua`.
- `scripts/install-dependencies.py`, a legacy duplicate of the package
  manager engine that used a different pacman strategy (`-Syu`).

### Added
- README with requirements, usage, what the installer changes, and limitations.
- GitHub Actions CI (Arch container): shell syntax, ShellCheck, manifest
  validation and the full test suite.
- Tests for optional config sources and repository hygiene (no broken
  symlinks, shebangs on line 1, valid shell syntax, valid shipped manifest).

## [1.0.0] - 2026-12-21

### Added
- Hyprland, Waybar and local-bin configuration.
- Modular installer: preflight, hardware detection, package manager, config
  adaptation, transactional deployment, local-bin installation and validation.
- Manifest-driven application definitions.
- Backups, atomic writes, symlink protection and rollback in the deployment
  engines; managed-file tracking for Waybar.
- Unit and integration tests for the deployment engines.
