#!/usr/bin/env bash
# Browser build into build/play (static files, no special headers needed).   tools/build_web.sh
# Needs the 4.7 web export template (web_nothreads_release.zip) installed for Godot.
set -e
cd "$(dirname "$0")/.."
rm -rf build/web build/play; mkdir -p build/web build/play
"${GODOT:-godot}" --headless --export-release Web build/web/index.html 2>&1 | grep -E "ERROR|WARN" || true
cp build/web/index.js build/web/index.pck build/web/index.audio.worklet.js build/web/index.audio.position.worklet.js build/play/
split -b 20000000 -d -a 1 --additional-suffix=.wasm build/web/index.wasm build/play/engine
python3 - <<'PY'
import json, re, glob, os
cfg = json.loads(re.search(r"GODOT_CONFIG = (\{.*?\});", open("build/web/index.html").read()).group(1))
cfg["focusCanvas"] = True; cfg["serviceWorker"] = ""; cfg["ensureCrossOriginIsolationHeaders"] = False
parts = sorted(os.path.basename(p) for p in glob.glob("build/play/engine*.wasm"))
s = open("tools/web/index.html").read()
s = s.replace("/*CONFIG*/{}", json.dumps(cfg)).replace("/*PARTS*/[]", json.dumps(parts))
open("build/play/index.html", "w").write(s)
PY
ls -la build/play
