#!/usr/bin/env bash
# Browser builds.   tools/build_web.sh
#   build/play/               static files for any web host, no special headers needed (GitHub Pages serves this)
#   build/stocks-please.html  the whole game in one file: double-click it
# Needs the 4.7 web export template: python3 tools/get_godot.py web
set -e
cd "$(dirname "$0")/.."
rm -rf build/web build/play; mkdir -p build/web build/play
"${GODOT:-godot}" --headless --export-release Web build/web/index.html 2>&1 | grep -E "ERROR|WARN" || true
cp tools/web/icon-*.png build/web/index.js build/web/index.audio.worklet.js build/web/index.audio.position.worklet.js build/play/
python3 - <<'PY'
import base64, gzip, hashlib, json, re, subprocess
cfg = json.loads(re.search(r"GODOT_CONFIG = (\{.*?\});", open("build/web/index.html").read()).group(1))
cfg["focusCanvas"] = True; cfg["serviceWorker"] = ""; cfg["ensureCrossOriginIsolationHeaders"] = False
packed = {n: gzip.compress(open("build/web/" + n, "rb").read(), 9, mtime=0) for n in ("index.wasm", "index.pck")}
files = {}
for n, b in packed.items():
    name = "%s-%s.bin" % ({"index.wasm": "engine", "index.pck": "desk"}[n], hashlib.sha256(b).hexdigest()[:10])
    open("build/play/" + name, "wb").write(b); files[n] = [name, len(b)]
git = lambda *a: subprocess.run(["git", *a], capture_output=True, text=True).stdout.strip()
build = "Build " + git("log", "-1", "--format=%h, %cd", "--date=format:%d %b %Y")
t = open("tools/web/index.html").read().replace("/*CONFIG*/{}", json.dumps(cfg)).replace("<!--BUILD-->", build)
open("build/play/index.html", "w").write(t.replace("/*FILES*/{}", json.dumps(files)))
json.dump({"name": "Stocks, Please", "short_name": "Stocks", "start_url": ".", "display": "fullscreen", "orientation": "landscape",
    "background_color": "#04140d", "theme_color": "#04060c",
    "icons": [{"src": "icon-%d.png" % n, "sizes": "%dx%d" % (n, n), "type": "image/png"} for n in (192, 512)]}, open("build/play/manifest.webmanifest", "w"))

# one file: everything goes inside the page, and the links to neighbours come out
s = re.sub(r"<!--SITE-->.*?<!--/SITE-->\n", "", t).replace("/*FILES*/{}", "{}")
js = open("build/web/index.js").read().replace("</script", "<\\/script")
one = "<script>" + js + "</script>"
for n, b in packed.items():
    one += '\n<script type="text/plain" id="f:%s">%s</script>' % (n, base64.b64encode(b).decode())
for n in ("index.audio.worklet.js", "index.audio.position.worklet.js"):
    one += '\n<script type="text/plain" id="f:%s">%s</script>' % (n, open("build/web/" + n).read())
assert s.count('<script src="index.js"></script>') == 1
open("build/stocks-please.html", "w").write(s.replace('<script src="index.js"></script>', one))
PY
ls -la build/play build/stocks-please.html
