#!/bin/bash
# Render contact sheets of monster attacks (one image per attack) into screenshots/attacks,
# without taking focus. Usage: tools/attack_sheets.sh [monster/attack [top|front]]
# Top and front views go in a subfolder of that name.
cd "$(dirname "$0")/.."
# A script that doesn't load would leave the window waiting forever, so check first.
if ! godot --headless --path . --check-only --script res://scripts/combat/attack_lab.gd; then exit 1; fi
log=$(mktemp -t hunt_sheets)
open -W -g -n -a /Applications/Godot.app --stdout "$log" --stderr "$log" --args --path "$PWD" res://scenes/attack_lab.tscn -- \
	--sheet "$PWD/screenshots/attacks${2:+/$2}" ${1:+--attack "$1"} ${2:+--view "$2"}
cat "$log"
rm -f "$log"
