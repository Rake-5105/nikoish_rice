#!/usr/bin/env bash
# RAKE's Arch Rice - user configuration installer
set -Eeuo pipefail
umask 077

usage() {
    cat <<'HELP'
Usage: ./install.sh [--dry-run] [--skip-packages] [--keep-laptop-refresh]
  --dry-run              Preview staged changes; do not install packages or configs.
  --skip-packages        Use existing dependencies (no pacman transaction).
  --keep-laptop-refresh  Keep the original laptop-specific refresh-rate helper.
                         Only use on compatible hardware after reviewing it.
  -h, --help             Show this help.
Run as your normal desktop user, never with sudo. Requires Arch Linux and Python 3.
HELP
}

dry=0; packages=1; refresh=0
while (($#)); do
    case "$1" in
        --dry-run) dry=1;;
        --skip-packages) packages=0;;
        --keep-laptop-refresh) refresh=1;;
        -h|--help) usage; exit 0;;
        *) printf 'Unknown option: %s\n' "$1" >&2; usage; exit 2;;
    esac
    shift
done
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
(( EUID != 0 )) || fail 'Run as your normal user, not root.'
[[ -r /etc/os-release ]] || fail 'Cannot identify operating system.'
# shellcheck disable=SC1091
. /etc/os-release
[[ ${ID:-} == arch ]] || fail 'This installer supports Arch Linux only.'
command -v pacman >/dev/null || fail 'pacman not found.'
command -v python3 >/dev/null || fail 'Install Python first: sudo pacman -Syu --needed python'
[[ $HOME =~ ^/[a-zA-Z0-9_./-]+$ && -d $HOME && ! -L $HOME ]] || fail 'Unsupported home directory; review paths manually.'
[[ ${XDG_CONFIG_HOME:-$HOME/.config} == "$HOME/.config" && ${XDG_DATA_HOME:-$HOME/.local/share} == "$HOME/.local/share" ]] || fail 'Non-default XDG paths require manual installation.'
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
paths=(.config/hypr .config/kitty .config/quickshell/media-island .local/share/quickshell/ukishima)
for p in "${paths[@]}"; do
    [[ -d $repo/$p && ! -L $repo/$p ]] || fail "Missing source directory: $p"
done
[[ -f $repo/.config/hypr/hyprland.lua ]] || fail 'Expected Lua Hyprland configuration is missing.'
[[ -f $repo/.config/quickshell/media-island/shell.qml ]] || fail 'Expected Media Island shell.qml is missing; check repository layout.'
[[ -f $repo/.local/share/quickshell/ukishima/launch.sh ]] || fail 'Ukishima launch.sh is missing.'

# Refuse redirected destination parent directories before copying or moving anything.
check_destinations() {
    python3 - "$HOME" "${paths[@]}" <<'PY'
import sys
from pathlib import Path
home = Path(sys.argv[1])
for relative in sys.argv[2:]:
    target = home / relative
    for parent in target.parents:
        if parent == home:
            break
        if parent.is_symlink() or (parent.exists() and not parent.is_dir()):
            raise SystemExit(f"Unsafe destination parent: {parent}")
PY
}
check_destinations

# No package installs or permanent configuration writes during preview.
stage=$(mktemp -d "${TMPDIR:-/tmp}/arch-rice-stage.XXXXXXXX")
backup=''
cleanup() { rm -rf -- "$stage"; }
trap cleanup EXIT

# Copy only the approved trees, without following external symlinks. Adapt known
# home paths in UTF-8 text; do not modify original repository or binary assets.
python3 - "$repo" "$stage" "$HOME" "$refresh" "${paths[@]}" <<'PY'
import os, re, shutil, stat, sys
from pathlib import Path
repo, stage, home = map(Path, sys.argv[1:4])
keep_refresh = sys.argv[4] == '1'
paths = sys.argv[5:]
excluded_dirs = {'.git', '__pycache__', '.cache', 'node_modules', '.venv'}
excluded_names = {'.env', 'credentials.json', 'secrets.json', 'token.json'}
rewritten = []
for rel in paths:
    src, dst = repo / rel, stage / rel
    for root, dirs, files in os.walk(src, followlinks=False):
        root = Path(root)
        dirs[:] = [d for d in dirs if d not in excluded_dirs]
        for name in dirs + files:
            p = root / name
            if p.is_symlink():
                link = os.readlink(p)
                if os.path.isabs(link) or not p.resolve().is_relative_to(src.resolve()) or not p.exists():
                    raise SystemExit(f'Unsafe or broken symlink: {p.relative_to(repo)}; repair it in the public repository.')
            elif not (p.is_file() or p.is_dir()):
                raise SystemExit(f'Unsupported special file: {p.relative_to(repo)}')
    def ignore(directory, names):
        return [n for n in names if n in excluded_dirs or n in excluded_names
                or n.startswith('.env.') or n.endswith(('.pem', '.key', '.p12', '.log', '.bak'))]
    shutil.copytree(src, dst, symlinks=True, ignore=ignore)
    for p in dst.rglob('*'):
        if p.is_symlink() or not p.is_file():
            continue
        data = p.read_bytes()
        if b'\0' in data:
            continue
        try:
            text = data.decode('utf-8')
        except UnicodeDecodeError:
            continue
        # Avoid replacing /home/r4k3-other or an unrelated username.
        changed = re.sub(r'/home/r4k3(?=/|[\s\"\'`:;,)\]}]|$)', lambda _: str(home), text)
        if changed != text:
            p.write_bytes(changed.encode('utf-8'))
            rewritten.append(str(p.relative_to(stage)))
    # A copied link must still resolve after excluded files are removed.
    for p in dst.rglob('*'):
        if p.is_symlink() and (not p.exists() or not p.resolve().is_relative_to(dst.resolve())):
            raise SystemExit(f'Broken or unsafe staged link: {p.relative_to(stage)}')
helper = stage / '.config/hypr/scripts/auto-refresh.sh'
if helper.is_file() and not keep_refresh:
    if helper.is_symlink():
        raise SystemExit('Refresh helper is a symlink; review manually.')
    helper.write_text('#!/usr/bin/env bash\n# Disabled by portable Arch Rice installer.\nexit 0\n')
    helper.chmod(helper.stat().st_mode | stat.S_IXUSR)
    print('Laptop-specific auto-refresh helper disabled in staged copy.')
print(f'Adapted home paths in {len(rewritten)} text files.')
for p in rewritten:
    print(f'  {p}')
print('\nHardware-specific settings to inspect (file paths):')
pattern = re.compile(r'eDP-1|144Hz|144\.0|nvidia|AQ_DRM_DEVICES|WLR_DRM_DEVICES|/sys/class/power_supply|/sys/bus/platform|skwd-helm|hyprsaver|ukishima_eq', re.I)
for rel in paths:
    for p in (stage / rel).rglob('*'):
        if p.is_symlink() or not p.is_file() or p.stat().st_size > 2_000_000:
            continue
        if p.suffix.lower() not in {'.lua', '.sh', '.qml', '.conf', '.json', '.toml', '.py'}:
            continue
        try:
            if pattern.search(p.read_text(encoding='utf-8')):
                print(f'  {p.relative_to(stage)}')
        except UnicodeError:
            pass
PY

# Baseline official packages, not a copy of the owner's entire package inventory.
# Audio stack and AUR packages are deliberately not replaced automatically.
core=(hyprland quickshell kitty hypridle hyprlock hyprpolkitagent xdg-desktop-portal-hyprland xorg-xwayland playerctl jq curl libpulse wl-clipboard cliphist grim slurp ffmpeg btop awww ttf-jetbrains-mono-nerd noto-fonts python)
printf '\n=== Arch Rice installation plan ===\n'
for p in "${paths[@]}"; do
    if [[ -e $HOME/$p || -L $HOME/$p ]]; then status='back up and replace'; else status='create'; fi
    printf '  %s: %s\n' "$p" "$status"
done
if (( packages )); then printf '\nOfficial packages (full system upgrade):\n  %s\n' "${core[*]}"; else echo 'Package installation skipped.'; fi
printf '\nOptional dependencies to check: Skwd-wall, Hyprsaver, Cava, Nautilus, GPU Screen Recorder, power-profiles-daemon, PipeWire/WirePlumber, Tamil fonts.\n'
printf 'Review display, GPU, idle/locking and autostart settings before installing.\n'
if (( dry )); then echo 'Dry run complete. No packages or permanent configurations changed.'; exit 0; fi

[[ -t 0 ]] || fail 'Interactive terminal required for review.'
printf '\nStaged files are in:\n  %s\n' "$stage"
printf 'Review/edit them in another terminal, especially .config/hypr/hyprland.lua.\n'
printf 'No GPU drivers, display manager, system services or ZRAM settings are installed automatically.\n'
printf 'Type INSTALL after review to proceed: '
read -r answer
[[ $answer == INSTALL ]] || { echo 'Cancelled; nothing installed.'; exit 0; }
if (( packages )); then
    sudo pacman -Syu --needed "${core[@]}"
fi
check_destinations
[[ ! -L $HOME/Arch-Rice-Backups ]] || fail 'Backup directory is a symlink.'
mkdir -p -- "$HOME/Arch-Rice-Backups"
backup=$(mktemp -d "$HOME/Arch-Rice-Backups/$(date +%Y%m%d-%H%M%S).XXXXXXXX")
# Copy all existing trees before modifying any of them. Keep symlinks as links.
for p in "${paths[@]}"; do
    if [[ -e $HOME/$p || -L $HOME/$p ]]; then
        mkdir -p -- "$backup/$(dirname "$p")"
        cp -a -- "$HOME/$p" "$backup/$p"
        printf '%s\n' "$p" >> "$backup/existing.txt"
    else
        printf '%s\n' "$p" >> "$backup/new.txt"
    fi
done
printf '\nBackup saved to %s\n' "$backup"
# Move staged directories into place. Roll back affected directories if a copy fails.
changed=()
rollback() {
    local rc=$?
    trap - ERR INT TERM
    set +e
    echo "Installation interrupted or failed. Attempting configuration rollback." >&2
    for p in "${changed[@]}"; do
        rm -rf -- "$HOME/$p"
        if [[ -e $backup/$p || -L $backup/$p ]]; then
            cp -a -- "$backup/$p" "$HOME/$p" || echo "Manual recovery needed: $p" >&2
        fi
    done
    echo "Backup retained: $backup" >&2
    exit "$((rc == 0 ? 1 : rc))"
}
trap rollback ERR INT TERM
for p in "${paths[@]}"; do
    mkdir -p -- "$HOME/$(dirname "$p")"
    changed+=("$p")
    rm -rf -- "$HOME/$p"
    cp -a -- "$stage/$p" "$HOME/$p"
done
trap - ERR INT TERM
printf '\nRice configurations installed. Backup: %s\n' "$backup"
echo 'Review optional dependencies and lock-screen behavior before relying on the new session.'
echo 'Log out and select Hyprland when ready. No session restart was triggered.'
echo 'If the package update included the kernel or GPU drivers, reboot first.'
