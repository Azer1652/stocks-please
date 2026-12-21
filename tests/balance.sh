#!/usr/bin/env bash
# Every simulated player, 4 at a time.   tests/balance.sh [runs]
cd "$(dirname "$0")/.." || exit 2
printf '%s\n' ${POLICIES:-careful average timid greedy sloppy blind shredder honest honest_lazy kingpin} |
  xargs -P 4 -I{} sh -c 'd=$(mktemp -d); HOME=$d XDG_DATA_HOME=$d timeout 100 "${GODOT:-godot}" --headless res://tests/sim.tscn -- {} '"${1:-20}"' 2>&1 | grep -vE "^$|^Godot Engine"; rm -rf "$d"'
