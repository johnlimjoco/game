#!/bin/bash
# go.sh out w h mode [x y zoom]: hidden, in the background
d="$(cd "$(dirname "$0")"; pwd)"; log=$(mktemp -t art)
open -g -j -n -a /Applications/Godot.app --stdout "$log" --stderr "$log" --args --path "$d" -- "$@"
for _ in $(seq 100); do sleep .4; grep -qE "SAVED" "$log" && break; done
grep -vE "^Godot|^Metal|^$" "$log" | head -${LINES_MAX:-14}; pkill -f -- "--path $d -- $1" ; rm -f "$log"
