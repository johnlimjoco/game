#!/bin/bash
# turn.sh w h: every view of both, one at a time
cd "$(dirname "$0")"; n=0; for who in 0 1; do for t in 0 -1.35 3.14; do n=$((n+1)); ./go.sh $PWD/t$n.png $1 $2 0 0 1.12 2.5 $who $t | grep -v SAVED; done; done
