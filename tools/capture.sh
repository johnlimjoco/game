#!/bin/bash
# Run the game for a test or screenshot without taking focus from other windows:
# macOS opens it hidden, in the background (-j -g), and main.gd makes the window unfocusable
# in screenshot mode. Prints the game's output when it exits.
# Runs the practice arena; set SCENE=hunt for the full level.
# Usage: tools/capture.sh [game args after --], e.g. tools/capture.sh --screenshot "$PWD/s.png" --test-combo
cd "$(dirname "$0")/.."
log=$(mktemp -t hunt_capture)
open -W -g -j -n -a /Applications/Godot.app --stdout "$log" --stderr "$log" --args --path "$PWD" "res://scenes/${SCENE:-main}.tscn" -- "$@"
cat "$log"
rm -f "$log"
