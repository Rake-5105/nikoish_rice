#!/usr/bin/env bash

MONITOR="eDP-1"
SCALE="1.25"
AC_RATE=144
BATTERY_RATE=60

# Prevent duplicate instances
exec 9>"$XDG_RUNTIME_DIR/auto-refresh-${HYPRLAND_INSTANCE_SIGNATURE}.lock"
flock -n 9 || exit 0

shopt -s nullglob

while true; do
    online=0
    found=0

    for supply in /sys/class/power_supply/*/online; do
        found=1
        if [[ $(cat "$supply") == "1" ]]; then
            online=1
            break
        fi
    done

    if (( found == 0 )); then
        echo "No charger status detected."
        exit 1
    fi

    if (( online == 1 )); then
    	rate=$AC_RATE
    	profile="balanced"
    else
    	rate=$BATTERY_RATE
    	profile="power-saver"
    fi

  
    # Manual refresh rate override 
    override="$XDG_RUNTIME_DIR/refresh-${HYPRLAND_INSTANCE_SIGNATURE}.mode"

    if [[ -f "$override" ]]; then
    	manual_rate=$(cat "$override")

    	case "$manual_rate" in
        	60|144) rate="$manual_rate" ;;
    	esac
    fi



    monitors=$(hyprctl monitors -j) || exit 0

    current=$(jq -r --arg m "$MONITOR" \
        '.[] | select(.name == $m and .dpmsStatus != false) |
        .refreshRate | round' <<< "$monitors")

    if [[ -n "$current" && "$current" != "$rate" ]]; then
        hyprctl eval "hl.monitor({
            output = \"$MONITOR\",
            mode = \"1920x1080@$rate\",
            position = \"auto\",
            scale = $SCALE
        })"
    fi

    sleep 5
done
