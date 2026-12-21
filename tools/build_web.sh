#!/usr/bin/env bash
# Browser builds.   tools/build_web.sh
#   build/play/               static files for any web host, no special headers needed
#   build/stocks-please.html  the whole game in one file: double-click it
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

import base64, gzip
js = open("build/web/index.js").read().replace("</script", "<\\/script")
one = "<script>" + js + "</script>"
for n in ("index.wasm", "index.pck"):
    one += '\n<script type="text/plain" id="f:%s">%s</script>' % (n, base64.b64encode(gzip.compress(open("build/web/" + n, "rb").read(), 9)).decode())
for n in ("index.audio.worklet.js", "index.audio.position.worklet.js"):
    one += '\n<script type="text/plain" id="f:%s">%s</script>' % (n, open("build/web/" + n).read())
assert s.count('<script src="index.js"></script>') == 1
open("build/stocks-please.html", "w").write(s.replace('<script src="index.js"></script>', one))
PY
ls -la build/play build/stocks-please.html
