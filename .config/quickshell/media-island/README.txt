MEDIA ISLAND V8.1 — FONT AND SCROLL HOTFIX
Based on the exact V7 Compact Sync package. Default 80 x 24 compact pill,
up to 460 x 158 expanded, 520 ms morph, solid #080808, JetBrainsMono Nerd Font Mono,
centered track title, top-right close, no LIVE or LYRICS heading.

INSTALL (Arch / Hyprland)
  sudo pacman -S --needed cava python-yaml
Stop the existing instance (Ctrl+C in its terminal). Backup and unpack:
  MI="$HOME/.config/quickshell/media-island"
  cp -a "$MI" "$MI.backup-$(date +%Y%m%d-%H%M%S)"
  unzip -o "$HOME/Downloads/media-island-v8.1.zip" -d "$MI"
  qs -p "$MI"
No changes to Ukishima or Hyprland are required to test the update.
Cava and PyYAML are optional at runtime: without Cava, a decorative wave is used;
without PyYAML, standard line-synced and enhanced LRC word timing still work.

CONTROLS
Hover: preview. Move away: close unless pinned. Left-click compact pill: pin.
Top-right X: close and unpin. Right-click compact pill: open scrollable settings.
Click a setting to toggle/cycle its value; first row returns to the player.
Scroll over artwork: volume +/-5% if exposed by MPRIS.
Click progress line or timed lyric: seek if supported.
Scroll lyrics: browse; after 8s idle the timed lyrics resume following.
Shift+wheel up over timed lyrics: delay by 0.5s; down: advance by 0.5s.
Right-click lyrics: reset timing correction. Offsets persist per metadata/duration.
Playback speed, source switch, Tamil/Latin lyrics variants, font, size,
accent, animations, caching, provider fallback and fullscreen behavior are in Settings.

NEW FEATURES
Cava samples the system's default output, not just the selected player; other
sounds can affect the waveform. Its process stops while idle/fullscreen.
Album-derived accent samples the artwork when Qt Canvas can load it; otherwise
falls back to neutral. Settings can disable this or choose a fixed accent.
Karaoke uses actual enhanced LRC or Lyricsfile word timestamps; otherwise it
uses the normal line highlight. Instrumental wave appears when the provider
marks a recording instrumental, before the first timed line, or on blank timed
lines; it does not infer instrumental passages from audio.
Tamil script preferred on lookup. Latin / original may be Tanglish, English,
or another original script depending on available records; no invented translation.
Alternate lyrics may only be plain; untimed text is labeled and scrollable.
LRCLIB remains primary; lyrics.ovh is optional, plain-only and unverified.
No time stamps are manufactured for plain lyrics. Accuracy still depends on
provider metadata and recording timing. Different video edits can need manual offset.
The fallback setting sends track/artist metadata to lyrics.ovh only on misses;
LRCLIB gets track/artist metadata on cache misses. No credentials are sent.

LOCAL STORAGE
Default: ~/.local/state/media-island/state.sqlite3 (XDG_STATE_HOME if configured).
Settings, offsets and up to 300 successfully cached lyric results are stored here.
To clear cached lyrics only (not settings or offsets):
  python3 "$HOME/.config/quickshell/media-island/state.py" clear-cache
Settings > Refresh current lyrics bypasses cache.
For custom LRC, play the desired song and run in Bash:
  MI="$HOME/.config/quickshell/media-island"
  TITLE=$(playerctl metadata title)
  ARTIST=$(playerctl metadata artist 2>/dev/null || true)
  SEC=$(playerctl metadata mpris:length | awk '{print $1/1000000}')
  LRC=$(python3 "$MI/lyrics.py" --local-path "$TITLE" "$ARTIST" "$SEC")
  printf '%s\n' "$LRC"
Copy your own LRC to the printed path. Optional variants: replace .lrc with
.ta.lrc or .latin.lrc. Use Settings > Refresh current lyrics. Exact metadata
and duration distinguish recordings; the path changes when the video changes.

OPTIONAL KEYBOARD SHORTCUTS
Test: qs -p ~/.config/quickshell/media-island ipc call mediaIsland toggle
Other IPC methods: open, close, playPause, next, previous, settings, source,
language, refresh. Included hyprland-shortcuts.lua registers SUPER+ALT+M (toggle),
SUPER+ALT+P (play/pause), SUPER+ALT+Left/Right (previous/next). Review existing
bindings before sourcing that file or copying its contents to hyprland.lua.

TEST / ROLLBACK
  python3 "$HOME/.config/quickshell/media-island/selftest.py"
13 synthetic tests cover matching, language alternatives, duration, LRC offset,
word timing, plain lyrics, instrumental, cache, persistence, and local override.
No bundled commercial lyrics. Live network, Quickshell rendering, Cava output,
keyboard binding and compositor behavior require testing on your Arch desktop.
If QML fails, stop the instance and restore the timestamped backup directory.

V8.1 HOTFIX
Tamil lyric lines and Tamil metadata use Noto Sans Tamil explicitly; other text
retains the configured JetBrainsMono family. Shift-wheel accepts horizontal or
vertical deltas and accumulates high-resolution wheel movement. A separate
wheel overlay avoids competing with Flickable scrolling. Modifier delivery
may still depend on Wayland focus and compositor behavior. For timed lyrics,
right-click the music pill and use Delay lyrics / Advance lyrics / Reset lyrics
timing. These also work when Shift is not delivered. Alternative IPC methods:
  qs -p ~/.config/quickshell/media-island ipc call mediaIsland delayLyrics
  qs -p ~/.config/quickshell/media-island ipc call mediaIsland advanceLyrics
  qs -p ~/.config/quickshell/media-island ipc call mediaIsland resetLyrics
Positive offsets delay lyric display. Negative offsets advance it. Untimed
lyrics cannot be synchronized with offsets. Existing settings and cache stay
in the same local SQLite file. Live QML/input testing remains necessary.
