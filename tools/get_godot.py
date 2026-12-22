#!/usr/bin/env python3
"""Fetches the exact Godot this game is built with, and only the export templates it needs, from Godot's own releases.
usage: python3 tools/get_godot.py [--editor DIR] [web] [windows] [linux]
Everything is checked against a pinned hash. The template archive is 1.2 GB, so single members are read out of it by range."""
import hashlib, io, os, struct, sys, urllib.request, zipfile, zlib

BASE = "https://github.com/godotengine/godot/releases/download/4.7-stable/Godot_v4.7-stable_"
EDITOR = ("linux.x86_64.zip", "b639ca9c1ddea39bb3df89bd5283a51ca6047467abe6b25e9436566f2b2082ede633025073989ecf39c7d5d3c2493d80ea13e3af6dd5e261bbf89e462d6d2214")
TEMPLATES = {   # sha256 of the unpacked member
    "web": ("web_nothreads_release.zip", "6e1d01e7d8995a2dfec8b33dc530f02c034906267ec441288c2a3318d49e00b9"),
    "windows": ("windows_release_x86_64.exe", "c42eb5d17f683eb8bcd52c19a9f36ebf811b1788623878d5276a7d9ffc09f95c"),
    "linux": ("linux_release.x86_64", "3154bb4465f616e24b811dd576e9230022872cd80f8d5ab854efed2716b926d4"),
}
HOME = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share"), "godot/export_templates/4.7.stable")


def get(url, a=None, b=None):
    r = urllib.request.Request(url, headers={"Range": f"bytes={a}-{b}"} if a is not None else {})
    with urllib.request.urlopen(r, timeout=120) as f:
        return f.read(), f.headers


def check(data, want, algo, name):
    have = hashlib.new(algo, data).hexdigest()
    if have != want: sys.exit(f"{name}: expected {want}, got {have}")


def editor(folder):
    data, _ = get(BASE + EDITOR[0]); check(data, EDITOR[1], "sha512", EDITOR[0])
    os.makedirs(folder, exist_ok=True); out = os.path.join(folder, "godot")
    with zipfile.ZipFile(io.BytesIO(data)) as z: open(out, "wb").write(z.read(z.namelist()[0]))
    os.chmod(out, 0o755); print("editor", out)


def templates(names):
    url = BASE + "export_templates.tpz"
    size = int(get(url, 0, 0)[1]["Content-Range"].split("/")[1])
    tail, _ = get(url, size - 70000, size - 1)
    end = tail.rfind(b"PK\x05\x06"); _, length, start = struct.unpack("<HII", tail[end + 10:end + 20])
    index, _ = get(url, start, start + length - 1)
    members, p = {}, 0
    while index[p:p + 4] == b"PK\x01\x02":
        m = struct.unpack("<HHHHHHIIIHHHHHII", index[p + 4:p + 46])
        members[index[p + 46:p + 46 + m[9]].decode()] = (m[3], m[7], m[15]); p += 46 + m[9] + m[10] + m[11]
    os.makedirs(HOME, exist_ok=True); open(os.path.join(HOME, "version.txt"), "w").write("4.7.stable")
    for n in names:
        name, want = TEMPLATES[n]; method, packed, at = members["templates/" + name]
        head, _ = get(url, at, at + 29); a, b = struct.unpack("<HH", head[26:30]); at += 30 + a + b
        data, _ = get(url, at, at + packed - 1)
        if method == 8: data = zlib.decompress(data, -15)
        check(data, want, "sha256", name)
        out = os.path.join(HOME, name); open(out, "wb").write(data); os.chmod(out, 0o755); print(n, out)


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--editor" in args:
        i = args.index("--editor"); editor(args[i + 1]); del args[i:i + 2]
    if args: templates(args)
