-- Optional Media Island glass rule for Hyprland Lua configuration.
hl.layer_rule({
    name = "media-island-glass",
    match = { namespace = "^media-island-glass$" },
    blur = true,
    ignore_alpha = 0.2,
    no_anim = true
})
