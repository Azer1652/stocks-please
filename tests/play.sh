#!/usr/bin/env bash
# Plays the real interface. Exit code 1 if any step did not do what a player would expect.   tests/play.sh days=3 seed=7
cd "$(dirname "$0")/.." || exit 2
d=$(mktemp -d); trap 'rm -rf "$d"' EXIT
export XDG_DATA_HOME=$d; head=--headless
[[ "$*" == *shots=* ]] && head="--resolution 1920x1080"
# shellcheck disable=SC2086
"${GODOT:-godot}" $head --audio-driver Dummy res://tests/play.tscn -- --windowed speed=12 "$@" 2>&1 | tee "$d/log" | grep -E "^day|FAIL|PLAY|SCRIPT ERROR"
grep -q "PLAY .* 0 failed" "$d/log" && ! grep -q "SCRIPT ERROR" "$d/log"
