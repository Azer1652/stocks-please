#!/usr/bin/env bash
# Runs every test group in its own headless Godot, side by side. Exit code 1 if any group fails.
cd "$(dirname "$0")/.." || exit 2
godot=${GODOT:-godot}; out=$(mktemp -d); pids=(); names=()
for g in "calendar content heat shredding numbers adverts jumps strokes" "packets" "market ledger endings" "saves" "evening"; do
  n=${g// /_}; names+=("$n")
  # shellcheck disable=SC2086
  HOME="$out/$n" XDG_DATA_HOME="$out/$n" timeout 60 "$godot" --headless --quit-after 30 res://tests/tests.tscn -- $g >"$out/$n.log" 2>&1 & pids+=($!)
done
bad=0
for i in "${!pids[@]}"; do
  wait "${pids[$i]}"; c=$?
  # a script that does not even parse leaves Godot idling with exit code 0, so insist on the summary line
  grep -q "checks passed, 0 failed" "$out/${names[$i]}.log" || c=1
  grep -q "SCRIPT ERROR" "$out/${names[$i]}.log" && c=1
  [ $c -ne 0 ] && { bad=1; echo "--- ${names[$i]} FAILED"; }
  grep -vE '^$|^Godot Engine' "$out/${names[$i]}.log" | head -${LINES_MAX:-25}
done
rm -rf "$out"; exit $bad
