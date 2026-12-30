#!/bin/bash
# Run the game for a test or screenshot without taking focus from other windows. Godot brings itself
# to the front as it starts, even when opened hidden, and would catch a few seconds of typing. So
# tests run in a copy of Godot (kept in .godot, made when missing) marked as a background-only app and
# loaded with tools/stay_back.m, which ignores its requests to come forward. Prints the game's output when it exits.
# Runs the practice arena; set SCENE=hunt for the full level.
# Usage: tools/capture.sh [game args after --], e.g. tools/capture.sh --screenshot "$PWD/s.png" --test-combo
cd "$(dirname "$0")/.."
real=/Applications/Godot.app
app="$PWD/.godot/background/Godot.app"
if [ ! -d "$app" ] || [ "$real" -nt "$PWD/.godot/background/made" ] || [ tools/stay_back.m -nt "$PWD/.godot/background/made" ]; then
	rm -rf "$PWD/.godot/background"
	mkdir -p "$PWD/.godot/background"
	cp -Rc "$real" "$app"
	/usr/libexec/PlistBuddy -c "Add :LSBackgroundOnly bool true" "$app/Contents/Info.plist"
	/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier org.godotengine.godot.background" "$app/Contents/Info.plist"
	clang -dynamiclib -framework AppKit -framework ApplicationServices -Wno-deprecated-declarations \
		-o "$PWD/.godot/background/stay_back.dylib" tools/stay_back.m || exit 1
	codesign --force --deep --sign - "$app" 2>/dev/null
	touch "$PWD/.godot/background/made"
fi
log=$(mktemp -t hunt_capture)
open -W -g -j -n -a "$app" --env DYLD_INSERT_LIBRARIES="$PWD/.godot/background/stay_back.dylib" --stdout "$log" --stderr "$log" --args --path "$PWD" "res://scenes/${SCENE:-main}.tscn" -- "$@"
cat "$log"
rm -f "$log"
