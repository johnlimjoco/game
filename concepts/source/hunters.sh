#!/bin/bash
# rig.sh out_folder scale [kinds...]: bake goblins for the game, hidden in the background
cp "$(dirname "$0")/../../scripts/hunter/cloak_cut.gd" "$(dirname "$0")/"; d="$(cd "$(dirname "$0")"; pwd)"; log=$(mktemp -t art)
open -g -j -n -a /Applications/Godot.app --stdout "$log" --stderr "$log" --args --path "$d" res://hunters.tscn -- "$@"
for _ in $(seq 330); do sleep .4; grep -qE "SAVED|SCRIPT ERROR|SHADER ERROR" "$log" && break; done
grep -vE "^Godot|^Metal|^$" "$log" | head -${LINES_MAX:-24} | cut -c1-400; pkill -f -- "--path $d res://hunters.tscn"; rm -f "$log"
