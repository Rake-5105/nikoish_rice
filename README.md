# RAKE's Arch Linux Rice

A customized Arch Linux desktop powered by Hyprland,
Ukishima and Quickshell.

## Desktop Features

- Custom Hyprland animations and keybindings
- Ukishima desktop shell
- Media Island with synchronized lyrics
- Dynamic speaker and headset icons
- Circular battery indicator
- Real-time Wi-Fi speed monitoring
- Customized notification system
- Skwd-wall wallpaper integration
- Automatic display refresh-rate switching
- Kitty terminal customization

## Repository Structure

| Directory | Purpose |
|---|---|
| .config/hypr | Hyprland configuration and scripts |
| .config/kitty | Terminal configuration and themes |
| .config/quickshell/media-island | Customized music player |
| .local/share/quickshell/ukishima | Desktop shell and QML components |
| screenshots | Desktop showcase |

## Dependencies

- Arch Linux
- Hyprland with Lua configuration support
- Quickshell
- Kitty
- PipeWire and WirePlumber
- Hypridle
- Playerctl
- JetBrainsMono Nerd Font
- Skwd-wall (optional)

Additional dependencies may be required by individual scripts.

## Installation

1. Download or clone this repository.
2. Back up your existing desktop configurations.
3. Review the configuration files and dependencies.
4. Replace hardcoded home-directory paths with your own.
5. Adapt monitor, GPU, battery and refresh-rate settings.
6. Copy the reviewed configurations into the appropriate
   locations in your home directory.
7. Reload Hyprland and restart Quickshell.

This rice is hardware-specific in places.
Do not blindly overwrite an existing desktop configuration.

## Privacy

This repository is intended to contain shareable desktop
configurations, not personal system backups or credentials.

## Credits

Credit belongs to the original developers of Hyprland,
Ukishima, Quickshell, Skwd-wall and Kitty.

Upstream software retains its original licensing terms.

## Automated Installation

Clone the repository and run the installer:

```bash
git clone https://github.com/Rake-5105/arch-rice.git
cd arch-rice
./install.sh
{ _ble_edit_exec_gexec__save_lastarg "$@"; } 4>&1 5>&2 &>/dev/null

## Desktop Showcase

![Desktop Showcase](screenshots/niko1sh.png)

![Desktop Showcase](screenshots/nikoish.png)

