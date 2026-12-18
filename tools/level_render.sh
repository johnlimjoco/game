#!/bin/bash
# Render every viewpoint and the labelled map of the level into screenshots/level,
# without taking focus.
cd "$(dirname "$0")/.."
# A script that doesn't load would leave the window waiting forever, so check first.
for f in highland_level level_preview; do
	out=$(godot --headless --path . --check-only --script res://scripts/level/$f.gd 2>&1)
	if grep -q "ERROR" <<<"$out"; then echo "$out"; exit 1; fi
done
log=$(mktemp -t hunt_level)
open -W -g -n -a /Applications/Godot.app --stdout "$log" --stderr "$log" --args --path "$PWD" res://scenes/level_preview.tscn -- \
	--render "$PWD/screenshots/level"
cat "$log"
rm -f "$log"
