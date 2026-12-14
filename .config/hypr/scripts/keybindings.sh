#!/usr/bin/env bash
# Read-only Hyprland keybinding reference. Selecting a row never executes it.
set -uo pipefail
rows=$(python3 - <<'PY'
import json, subprocess, re, sys
from collections import OrderedDict

catalog = {}
def add(category, mask, entries):
    for key, action in entries.items():
        catalog[(mask, key.casefold())] = (category, action)

SUPER, SHIFT, ALT = 64, 1, 8
add('Applications', SUPER, {'Q':'Open Kitty terminal','E':'Open Nautilus Files','R':'Open Rofi application launcher','W':'Open Brave browser','B':'Open btop system monitor','space':'Open Ukishima app launcher'})
add('Applications', SUPER|ALT, {'F':'Open Nautilus Files'})
add('System', SUPER, {'M':'Exit Hyprland session (logout)','L':'Lock screen','Escape':'Open power menu','N':'Open notification centre','period':'Open clipboard history','A':'Open audio mixer','F12':'Start screensaver'})
add('System', SUPER|SHIFT, {'period':'Open emoji picker','C':'Open calendar','K':'Show keyboard shortcuts'})
add('Windows', SUPER, {'C':'Close active window','V':'Toggle floating window','P':'Toggle pseudo-tiling','J':'Toggle split direction (dwindle)','F':'Toggle maximized window','left':'Focus window to the left','right':'Focus window to the right','up':'Focus window above','down':'Focus window below','mouse:272':'Drag window (left mouse button)','mouse:273':'Resize window (right mouse button)'})
add('Windows', SUPER|SHIFT, {'F':'Toggle fullscreen'})
add('Windows', ALT, {'Tab':'Cycle windows backward','F4':'Close active window'})
add('Windows', ALT|SHIFT, {'Tab':'Cycle windows forward'})
add('Workspaces', SUPER, {str(i%10):f'Switch to workspace {i}' for i in range(1,11)})
add('Workspaces', SUPER|SHIFT, {str(i%10):f'Move active window to workspace {i}' for i in range(1,11)})
add('Workspaces', SUPER, {'S':'Toggle special workspace (scratchpad)','X':'Move window to special workspace','mouse_down':'Next existing workspace (scroll down)','mouse_up':'Previous existing workspace (scroll up)'})
add('Screenshots', 0, {'Print':'Copy full screenshot to clipboard'})
add('Screenshots', SUPER|SHIFT, {'S':'Copy selected area screenshot'})
add('Screenshots', SUPER, {'Print':'Capture selected area and open Satty editor'})
add('Wallpapers', SUPER|SHIFT, {'W':'Open Ukishima wallpaper selector','B':'Open Skwd wallpaper selector','F8':'Random Skwd wallpaper','left':'Previous Skwd wallpaper','right':'Next Skwd wallpaper'})
add('Music player', SUPER|ALT, {'M':'Open / close Media Island','P':'Play / pause music','right':'Next track','left':'Previous track','up':'Delay lyrics by 0.5 seconds','down':'Advance lyrics by 0.5 seconds','R':'Reset lyrics timing','S':'Open music settings','L':'Switch lyrics language'})
add('Media keys', 0, {'XF86AudioRaiseVolume':'Increase system volume by 5%','XF86AudioLowerVolume':'Decrease system volume by 5%','XF86AudioMute':'Toggle speaker mute','XF86AudioMicMute':'Toggle microphone mute','XF86MonBrightnessUp':'Increase screen brightness','XF86MonBrightnessDown':'Decrease screen brightness','XF86AudioNext':'Next track','XF86AudioPrev':'Previous track','XF86AudioPause':'Play / pause','XF86AudioPlay':'Play / pause'})

aliases = {'left':'←','right':'→','up':'↑','down':'↓','period':'.','escape':'ESC','space':'SPACE','mouse_down':'Scroll Down','mouse_up':'Scroll Up','mouse:272':'Left Mouse Drag','mouse:273':'Right Mouse Drag','print':'Print','tab':'Tab','xf86audioraisevolume':'Volume Up','xf86audiolowervolume':'Volume Down','xf86audiomute':'Speaker Mute','xf86audiomicmute':'Mic Mute','xf86monbrightnessup':'Brightness Up','xf86monbrightnessdown':'Brightness Down','xf86audionext':'Media Next','xf86audioprev':'Media Previous','xf86audiopause':'Media Pause','xf86audioplay':'Media Play'}
mods = [(64,'SUPER'),(4,'CTRL'),(8,'ALT'),(1,'SHIFT'),(2,'CAPS'),(16,'MOD2'),(32,'MOD3'),(128,'MOD5')]
order = ['Applications','System','Windows','Workspaces','Screenshots','Wallpapers','Music player','Media keys','Other']
fallback = {'exec_cmd':'Custom command — not labelled','close':'Close window','float':'Floating window action','fullscreen':'Fullscreen action','focus':'Focus action','move':'Move window','resize':'Resize window','drag':'Drag window','pseudo':'Pseudo-tiling','layout':'Layout action','toggle_special':'Special workspace action','exit':'Exit Hyprland'}
try:
    active = json.loads(subprocess.check_output(['hyprctl','binds','-j'], text=True))
except (OSError, ValueError, subprocess.CalledProcessError) as exc:
    print(f'Cannot read active Hyprland bindings: {exc}', file=sys.stderr)
    sys.exit(1)
rows = []
seen = set()
for b in active:
    mask = int(b.get('modmask',0)); key = str(b.get('key') or f"code:{b.get('keycode',0)}"); k = key.casefold()
    submap = str(b.get('submap') or '')
    description = ' '.join(str(b.get('description') or '').split())
    cat, action = catalog.get((mask,k), ('Other','')) if not submap else ('Other','')
    if not action:
        dispatcher = str(b.get('dispatcher',''))
        match = re.search(r'\(([^()]+)\)', dispatcher)
        name = (match.group(1) if match else dispatcher).split('.')[-1]
        action = description or fallback.get(name, 'Unlabelled action')
    # Prefer the actual human-written labels from the supplied config for known bindings.
    if submap:
        action += f' [submap: {submap}]'
    display_key = aliases.get(k, key.upper() if len(key)==1 or re.fullmatch(r'f\d+',k) else key)
    shortcut = ' + '.join([label for bit,label in mods if mask & bit] + [display_key])
    identity = (cat, shortcut, action)
    if identity in seen:
        continue
    seen.add(identity)
    rows.append((order.index(cat), cat, shortcut, action))
for _, cat, shortcut, action in sorted(rows, key=lambda r:(r[0], r[2].casefold(), r[3])):
    print(f'{cat.upper():<13}  {shortcut:<32}  {action}')
PY
) || exit 1

if [[ ${1:-} == --list ]]; then
    printf '%s\n' "$rows"
    exit 0
fi

theme=$(mktemp --suffix=.rasi) || exit 1
trap 'rm -f "$theme"' EXIT
cat > "$theme" <<'RASI'
* {
    font: "JetBrainsMono Nerd Font Mono 10";
    background-color: transparent;
    text-color: #e4e4e4;
}
window {
    location: center;
    anchor: center;
    width: 850px;
    background-color: #080808;
    border: 1px;
    border-color: #363636;
    border-radius: 16px;
    padding: 16px;
}
mainbox { children: [ inputbar, message, listview ]; spacing: 10px; }
inputbar { children: [ prompt, entry ]; background-color: #151515; border-radius: 9px; padding: 10px; spacing: 12px; }
prompt { text-color: #e4e4e4; }
entry { placeholder: "Search action, category or key..."; placeholder-color: #777777; }
message { padding: 3px 8px; }
textbox { text-color: #999999; }
listview { lines: 14; columns: 1; fixed-height: true; spacing: 2px; scrollbar: true; }
scrollbar { width: 4px; handle-color: #666666; border-radius: 2px; }
element { padding: 7px 9px; border-radius: 7px; }
element normal.normal { background-color: #080808; text-color: #dddddd; }
element alternate.normal { background-color: #101010; text-color: #dddddd; }
element selected.normal { background-color: #292929; text-color: #ffffff; }
element-text { background-color: inherit; text-color: inherit; }
element-icon { background-color: inherit; text-color: inherit; }
RASI
printf '%s\n' "$rows" | rofi -no-config -dmenu -i -no-custom -p 'KEYBINDINGS' -mesg 'Read-only reference  |  Esc to close' -theme "$theme" >/dev/null
# Rofi returns nonzero on Escape; closing the reference is normal.
exit 0
