-- Optional: review for conflicts, then source this file from hyprland.lua.
local music = 'qs -p "$HOME/.config/quickshell/media-island" ipc call mediaIsland '
hl.bind("SUPER + ALT + M", hl.dsp.exec_cmd(music .. "toggle"))
hl.bind("SUPER + ALT + P", hl.dsp.exec_cmd(music .. "playPause"))
hl.bind("SUPER + ALT + RIGHT", hl.dsp.exec_cmd(music .. "next"))
hl.bind("SUPER + ALT + LEFT", hl.dsp.exec_cmd(music .. "previous"))
