-- Media Island V8.1

-- Automatic startup
hl.on("hyprland.start", function()
    hl.exec_cmd('qs -n -d -p "$HOME/.config/quickshell/media-island"')
end)

local music = 'qs -p "$HOME/.config/quickshell/media-island" ipc call mediaIsland '

-- Playback controls
hl.bind("SUPER + ALT + M", hl.dsp.exec_cmd(music .. "toggle"))
hl.bind("SUPER + ALT + P", hl.dsp.exec_cmd(music .. "playPause"))
hl.bind("SUPER + ALT + RIGHT", hl.dsp.exec_cmd(music .. "next"))
hl.bind("SUPER + ALT + LEFT", hl.dsp.exec_cmd(music .. "previous"))

-- Lyrics synchronization
hl.bind("SUPER + ALT + UP", hl.dsp.exec_cmd(music .. "delayLyrics"))
hl.bind("SUPER + ALT + DOWN", hl.dsp.exec_cmd(music .. "advanceLyrics"))
hl.bind("SUPER + ALT + R", hl.dsp.exec_cmd(music .. "resetLyrics"))

-- Additional controls
hl.bind("SUPER + ALT + S", hl.dsp.exec_cmd(music .. "settings"))
hl.bind("SUPER + ALT + L", hl.dsp.exec_cmd(music .. "language"))
