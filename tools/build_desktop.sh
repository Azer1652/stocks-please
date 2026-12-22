#!/usr/bin/env bash
# Desktop builds, one file each.   tools/build_desktop.sh
#   build/windows/stocks-please.exe     Windows 10 and later
#   build/linux/stocks-please.x86_64    Linux and Steam Deck
# Needs the 4.7 export templates: python3 tools/get_godot.py windows linux
cd "$(dirname "$0")/.." || exit 2
mkdir -p build/windows build/linux; bad=0
for p in "Windows build/windows/stocks-please.exe" "Linux build/linux/stocks-please.x86_64"; do
  # shellcheck disable=SC2086
  set -- $p; rm -f "$2"
  "${GODOT:-godot}" --headless --export-release "$1" "$2" 2>&1 | grep -E "ERROR|WARN"
  [ -s "$2" ] || { echo "$1: no build"; bad=1; }
done
ls -la build/windows build/linux; exit $bad
