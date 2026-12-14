# Install RAKE's Arch Rice

This installer copies the public Hyprland, Kitty, Media Island and Ukishima configuration trees. It is **not** an Arch Linux operating-system installer, a GPU driver installer or a complete backup of the author's laptop.

## Requirements

- A working Arch Linux installation, a normal desktop user and access to a TTY for recovery.
- Git and Python 3. If missing, install them with `sudo pacman -Syu --needed git python`.
- Default XDG configuration/data directories (`~/.config`, `~/.local/share`).
- A Hyprland release supporting the Lua configuration used by this rice and a compatible Quickshell/Qt release. The original configuration was developed with Hyprland 0.57.2; compatibility with other versions is not guaranteed.
- A working graphics driver, network and audio setup appropriate for your hardware. Review the source and upstream licenses before installing or redistributing.

## Quick start

```bash
git clone https://github.com/Rake-5105/arch-rice.git
cd arch-rice
./install.sh --dry-run
./install.sh
```

Read the installation plan. The installer prepares an isolated temporary copy of the configurations and displays its location. Before typing `INSTALL`, open that location in another terminal and check the staged `hyprland.lua`, display/output rules, GPU environment variables, lock screen and autostart commands. Make necessary changes to the staged copy. Do not run the installer with `sudo`; it invokes sudo only for the optional official package transaction. Use `--skip-packages` if your dependencies are already installed.

## What the installer does

- Exports four specific user configuration trees into a temporary staging directory; it never copies Git history or the author's personal backup archives.
- Replaces the known `/home/r4k3` prefix in UTF-8 text files with the target user's home directory. Other hardcoded paths, usernames, device names, display rules and binary assets may still require manual changes.
- Refuses broken/external symlinks and skips several common cache and credential file names. This is not a secret scanner and does not certify source contents.
- Disables the original laptop-specific `auto-refresh.sh` helper by default. The rest of the monitor rules are not changed automatically.
- Offers a full Arch package update and a baseline set of official dependencies. It does not silently install AUR packages, replace the existing audio stack or change the system's GPU drivers, bootloader, login manager, services or ZRAM configuration.
- Backs up existing destination directories before replacing them, and attempts to roll back configuration changes on an installation failure. Package upgrades are not rolled back.
- Leaves the current desktop session running. Log out and start Hyprland after reviewing the setup; reboot if a kernel or graphics-driver upgrade requires it.

## Options

| Option | Effect |
|---|---|
| `--dry-run` | Preview without installing packages or permanent configuration changes. Temporary staging is cleaned up automatically. |
| `--skip-packages` | Install the reviewed configurations without invoking pacman. |
| `--keep-laptop-refresh` | Preserve the original refresh-rate script; only for compatible displays after checking output names, modes and battery detection. |
| `--help` | Show usage. |

## Configuration paths

| Source/destination relative to home | Contents |
|---|---|
| `.config/hypr/` | Lua window manager configuration, shortcuts, idle settings and scripts |
| `.config/kitty/` | Kitty appearance and themes |
| `.config/quickshell/media-island/` | Music UI, lyrics scripts, artwork and settings |
| `.local/share/quickshell/ukishima/` | Desktop shell, panel, notifications, widgets and lock screen |

## Optional functionality

The baseline dependency list is not a complete dependency audit. Install and configure any missing optional components from trusted upstream sources: Skwd-wall (`skwd-walld`, `skwd-helm`), Hyprsaver, Cava, Nautilus, GPU Screen Recorder, PipeWire/WirePlumber (if not already using a compatible audio stack), power-profiles-daemon and Tamil fonts. If these are unavailable, adjust the relevant launch commands or shortcuts. Configure any wallpaper directories, APIs and private settings locally; the author's credentials and private state are not needed or supplied by this installer. Do not assume lock-screen behavior is correct until you test it safely.

## Recovery

Each successful configuration backup is stored in `~/Arch-Rice-Backups/<timestamp>.<suffix>/`. It contains copies of pre-existing trees plus `existing.txt` and/or `new.txt` manifests. From a TTY, stop the desktop session before recovering. For each entry in `existing.txt`, move the current directory to a separate recovery location and copy the original directory from the backup to its former home-relative path using `cp -a`. For each entry in `new.txt`, move the newly installed directory aside. Do not delete your backup. Package upgrades and any manual system changes are outside the scope of this recovery method.

## Known limits

The original monitor, graphics, idle, optional application and runtime state settings are hardware-specific. The installer does not guarantee an identical desktop on every computer. It must be tested against the actual repository and a spare Arch user account or VM before being described as fully supported. Upstream licensing and public secret-scanning review are separate release requirements.
