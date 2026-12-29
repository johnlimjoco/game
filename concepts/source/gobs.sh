#!/bin/bash
# gobs.sh w h out turn: the six goblins, one at a time, in one picture
cd "$(dirname "$0")"; for k in 3 4 5 6 7 8; do ./go.sh $PWD/g$k.png $1 $2 0 0 .84 1.89 $k ${4:-0} | grep -v SAVED | head -6; done
godot --headless -s grid.gd -- $3 3 $PWD/g{3,4,5,6,7,8}.png 2>&1 | grep -i error
