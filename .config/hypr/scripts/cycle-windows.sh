#!/usr/bin/env bash

direction="${1:-1}"

active=$(hyprctl activewindow -j)
current=$(jq -r '.address // empty' <<< "$active")
workspace=$(hyprctl activeworkspace -j | jq '.id')

target=$(hyprctl clients -j | jq -r \
    --arg current "$current" \
    --argjson ws "$workspace" \
    --argjson step "$direction" '
    [
        .[] | select(
            .workspace.id == $ws
            and .mapped == true
            and .hidden != true
        )
    ]
    | sort_by(.address)
    | map(.address)
    | length as $n
    | if $n == 0 then empty
      else
        (index($current) // 0) as $i
        | .[($i + $step + $n) % $n]
      end
')

if [[ "$target" =~ ^0x[0-9a-fA-F]+$ ]]; then
    hyprctl dispatch "hl.dsp.focus({window = \"address:$target\"})"
fi
