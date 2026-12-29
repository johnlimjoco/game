#!/bin/bash
# rig.sh out_folder scale [kinds...]: bake goblins for the game, hidden in the background
d="$(cd "$(dirname "$0")"; pwd)"; log=$(mktemp -t art)
open -g -j -n -a /Applications/Godot.app --stdout "$log" --stderr "$log" --args --path "$d" res://rig.tscn -- "$@"
for _ in $(seq 280); do sleep .4; grep -qE "SAVED|SCRIPT ERROR|SHADER ERROR" "$log" && break; done
grep -vE "^Godot|^Metal|^$" "$log" | head -${LINES_MAX:-24} | cut -c1-400; pkill -f -- "--path $d res://rig.tscn"; rm -f "$log"
