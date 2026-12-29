#!/bin/bash
# Open the game to play later, without interrupting whatever is in front now. Godot sometimes
# brings itself to the front as it starts, even when opened in the background, so for the first
# few seconds this hands the front back to the app that had it.
# Usage: tools/launch.sh [scene] [game args], e.g. tools/launch.sh testing_ground --weapon frost_staff
cd "$(dirname "$0")/.."
scene=${1:-hunt}
shift
front() { lsappinfo info -only bundleid "$(lsappinfo front)" | cut -d'"' -f4; }
before=$(front)
open -g -j -n -a /Applications/Godot.app --args --path "$PWD" "res://scenes/$scene.tscn" -- "$@"
[ -z "$before" ] || [ "$before" = "org.godotengine.godot" ] && exit
# It can grab it again once its window opens, so not just the first time.
taken=0
for _ in $(seq 40); do
	sleep 0.1
	if [ "$(front)" = "org.godotengine.godot" ]; then
		open -b "$before"
		taken=$((taken + 1))
		[ $taken -ge 3 ] && break
		sleep 0.5
	fi
done
