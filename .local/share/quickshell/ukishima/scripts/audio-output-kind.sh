#!/usr/bin/env bash
set -euo pipefail

sink="$(pactl get-default-sink)"

pactl -f json list sinks | jq -er --arg sink "$sink" '
    .[] | select(.name == $sink) |
    [
        .properties["device.form_factor"],
        .properties["device.icon_name"],
        .description,
        (.active_port | if type == "object" then .name else . end)
    ] |
    map(. // "" | tostring) |
    join(" ") |
    if test("headphone|headset|earbud|buds"; "i")
    then "headset"
    else "speaker"
    end
'
