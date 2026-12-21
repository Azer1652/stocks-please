"""Synthesises every sound in the game. usage: python tools/gen_audio.py   (numpy, scipy, ffmpeg for the ogg loops)"""
import os, subprocess, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
SR = 32000
rng = np.random.default_rng(1999)


def t(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.uniform(-1, 1, int(d * SR))
def filt(x, kind, f, order=2): return sosfilt(butter(order, np.array(f) / (SR / 2), kind, output="sos"), x)
def lp(x, f, o=2): return filt(x, "low", f, o)
def hp(x, f, o=2): return filt(x, "high", f, o)
def bp(x, a, b, o=2): return filt(x, "band", [a, b], o)
def env(n, a=.002, d=.1, curve=5.): e = np.exp(-curve * np.arange(n) / SR / d); k = max(1, int(a * SR)); e[:k] *= np.linspace(0, 1, k); return e
def tone(f, d, shape="sin"):
    ph = 2 * np.pi * np.cumsum(np.broadcast_to(f, (int(d * SR),)) / SR)
    if shape == "sin": return np.sin(ph)
    if shape == "sq": return np.sign(np.sin(ph)) * .6
    if shape == "saw": return ((ph / np.pi) % 2) - 1
    return 2 * np.abs(((ph / np.pi) % 2) - 1) - 1
def mix(d, *parts):
    o = np.zeros(int(d * SR))
    for at, x in parts:
        i = int(at * SR); n = min(len(x), len(o) - i)
        if n > 0: o[i:i + n] += x[:n]
    return o
def reverb(x, d=1.2, wet=.25, damp=3500):
    ir = lp(noise(d), damp) * np.exp(-5 * t(d) / d); ir /= np.sqrt(np.sum(ir ** 2))
    y = fftconvolve(np.concatenate([x, np.zeros(int(d * SR))]), ir); y = y[:len(x) + int(d * SR)]
    return np.concatenate([x, np.zeros(int(d * SR))]) * (1 - wet * .5) + y * wet
def crush(x, bits=7): q = 2 ** (bits - 1); return np.round(x * q) / q


def save(name, x, peak=.8, sr=SR):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    k = min(120, len(x) // 4); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype("<i2").tobytes())


def loop(name, x, fade=1.0, peak=.6):
    """crossfade the tail into the head so it loops cleanly, then encode"""
    k = int(fade * SR); body = x[:-k].copy(); r = np.linspace(0, 1, k)
    body[:k] = body[:k] * np.sqrt(r) + x[-k:] * np.sqrt(1 - r)
    save("_tmp", body, peak); src = os.path.join(OUT, "_tmp.wav")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, name + ".ogg")], check=True); os.remove(src)


# ---- paper and desk
def rustle(d, f0=1800, f1=7000, grains=14):
    x = np.zeros(int(d * SR))
    for _ in range(grains):
        n = rng.uniform(.01, .05); g = bp(noise(n), f0 * rng.uniform(.8, 1.3), f1) * np.hanning(int(n * SR)); i = int(rng.uniform(0, max(.001, d - n)) * SR); x[i:i + len(g)] += g * rng.uniform(.3, 1)
    return x
save("paper_pick", rustle(.16), .35); save("paper_drop", mix(.2, (0, rustle(.1, 1200, 5000, 6)), (.02, lp(noise(.08), 500) * env(int(.08 * SR), d=.04) * 1.2)), .4)
save("page", rustle(.34, 1400, 8000, 26) * np.hanning(int(.34 * SR)), .45)
save("tear", bp(noise(.35), 900, 6000) * (rng.uniform(0, 1, int(.35 * SR)) > .6) * np.hanning(int(.35 * SR)), .4)
save("snap", mix(.16, (0, hp(noise(.02), 2500) * env(int(.02 * SR), d=.01)), (.012, tone(1500, .1) * env(int(.1 * SR), d=.04) * .5)), .5)
save("stamp", mix(.4, (0, lp(noise(.2), 240) * env(int(.2 * SR), d=.09) * 3), (0, tone(np.linspace(130, 52, int(.25 * SR)), .25) * env(int(.25 * SR), d=.1)), (.004, hp(noise(.03), 2000) * env(int(.03 * SR), d=.012) * .4)), .95)
save("scribble", mix(.42, *[(i * .045, bp(noise(.05), 2200, 5200) * np.hanning(int(.05 * SR)) * rng.uniform(.5, 1)) for i in range(8)]), .4)
sh = noise(1.25); sh = bp(sh, 300, 4200) * (.55 + .45 * np.sign(np.sin(2 * np.pi * 47 * t(1.25)))) + tone(94, 1.25, "saw") * .35 + tone(188, 1.25, "sq") * .15
save("shred", lp(sh, 5200) * np.minimum(1, t(1.25) / .07) * np.minimum(1, (1.25 - t(1.25)) / .25), .7)
fd = tone(np.linspace(160, 260, int(.55 * SR)), .55, "saw") * .4 + bp(noise(.55), 700, 3000) * .5
save("feed", mix(.95, (0, lp(fd, 2600) * np.hanning(int(.55 * SR))), (.56, tone(988, .1, "sq") * .35), (.68, tone(1318, .2, "sq") * env(int(.2 * SR), d=.12) * .35)), .55)
save("drawer", mix(.5, (0, bp(noise(.3), 150, 900) * np.hanning(int(.3 * SR))), (.27, lp(noise(.12), 300) * env(int(.12 * SR), d=.05) * 3)), .7)
# ---- machines
fx = mix(2.5, (0, tone(1100, .32) * .5), (.36, tone(2100, .3) * .4), (.7, (tone(1650, .34) * .3 + tone(1850, .34) * .3) * (.6 + .4 * np.sin(2 * np.pi * 30 * t(.34)))), (1.05, bp(noise(.28), 900, 3000) * .5))
for k in range(18): fx += mix(2.5, (1.35 + k * .06, lp(tone(150 + (k % 3) * 18, .045, "saw"), 1800) * np.hanning(int(.045 * SR)) * .7))
save("fax", crush(bp(fx, 260, 4200), 6), .45)
pr = np.zeros(int(1.5 * SR))
for k in range(5):
    seg = bp(noise(.2), 1800, 5200) * (np.sin(2 * np.pi * 210 * t(.2)) > .1); pr += mix(1.5, (k * .29, seg * .9), (k * .29 + .215, tone(320, .05, "saw") * .5))
save("printer", pr, .45)
def key(f): return mix(.09, (0, hp(noise(.012), 1500) * env(int(.012 * SR), d=.006)), (.002, tone(f, .05) * env(int(.05 * SR), d=.018) * .7), (.045, hp(noise(.01), 2500) * env(int(.01 * SR), d=.005) * .4))
for i, f in enumerate((210, 245, 190)): save(f"key{i+1}", key(f), .4)
save("bigkey", mix(.3, (0, lp(noise(.1), 900) * env(int(.1 * SR), d=.04) * 2), (0, tone(np.linspace(180, 90, int(.14 * SR)), .14) * env(int(.14 * SR), d=.06)), (.09, hp(noise(.02), 1500) * env(int(.02 * SR), d=.01) * .6)), .9)
save("click", mix(.05, (0, hp(noise(.008), 1800) * env(int(.008 * SR), d=.004)), (0, tone(900, .03) * env(int(.03 * SR), d=.008) * .4)), .35)
save("notch", mix(.07, (0, lp(noise(.03), 1400) * env(int(.03 * SR), d=.012) * 1.5), (0, tone(330, .04) * env(int(.04 * SR), d=.014))), .5)
save("beep_ok", mix(.3, (0, tone(880, .08, "sq")), (.1, tone(1175, .14, "sq") * env(int(.14 * SR), d=.12))), .25)
save("beep_err", mix(.4, (0, tone(196, .14, "sq")), (.18, tone(185, .2, "sq"))), .3)
save("uv", (tone(120, .7, "saw") * .3 + tone(240, .7) * .4 + hp(noise(.7), 6000) * .1) * np.minimum(1, t(.7) / .2) * np.minimum(1, (.7 - t(.7)) / .3), .2)
save("scanner", bp(noise(.7), 600, 2600) * (np.repeat(rng.uniform(.1, 1, 28), int(.7 * SR) // 28 + 1)[:int(.7 * SR)]), .3)
# ---- clock and bell
save("tick", mix(.06, (0, hp(noise(.006), 3000) * env(int(.006 * SR), d=.004)), (0, tone(2100, .03) * env(int(.03 * SR), d=.008) * .3)), .3)
def bell(f, d=1.4): return sum(tone(f * r, d) * env(int(d * SR), d=d * k) * a for r, k, a in ((1, 1, 1), (2.01, .7, .6), (2.76, .5, .45), (5.4, .25, .3), (8.9, .12, .2)))
save("bell_open", mix(2.2, *[(i * .13, bell(740, 1.3) * .8) for i in range(6)]), .5); save("bell_close", mix(2.6, *[(i * .42, bell(560, 1.7)) for i in range(3)]), .5)
# ---- market
save("tick_up", mix(.05, (0, tone(1400, .035, "sq") * env(int(.035 * SR), d=.014))), .16); save("tick_down", mix(.05, (0, tone(620, .035, "sq") * env(int(.035 * SR), d=.014))), .16)
save("reel", mix(.05, (0, hp(noise(.01), 1200) * env(int(.01 * SR), d=.005)), (0, tone(520, .03, "tri") * env(int(.03 * SR), d=.01))), .5)
save("cash", mix(.9, (0, key(300) * 1.2), (.08, bell(2093, .7) * .5), (.15, bell(2637, .7) * .5), *[(.16 + i * .035, hp(noise(.03), 5000) * env(int(.03 * SR), d=.012) * .25) for i in range(7)]), .5)
w = np.zeros(int(2.4 * SR))
for i, f in enumerate((261.6, 329.6, 392, 523.3, 659.3, 784, 1046.5)): w += mix(2.4, (i * .07, lp(tone(f, 2.0, "saw") + tone(f * 1.005, 2.0, "saw"), 2600) * env(int(2.0 * SR), a=.02, d=1.1, curve=3) * .3), (i * .07, bell(f * 2, .8) * .15))
save("win", reverb(w, 1.0, .3)[:int(2.8 * SR)], .7)
kl = lp(tone(np.where((t(1.5) * 3.2 % 1) < .5, 370, 277), 1.5, "saw"), 1900) * .5; kl += tone(np.linspace(95, 32, int(1.5 * SR)), 1.5) * env(int(1.5 * SR), d=1.2) * 1.3
save("lose", kl * np.minimum(1, (1.5 - t(1.5)) / .3), .7)
save("alarm", mix(.8, *[(i * .2, tone(1244, .1, "sq")) for i in range(4)]), .35); save("news", mix(.6, (0, tone(1568, .09, "sq")), (.11, tone(1568, .09, "sq")), (.22, tone(2093, .25, "sq") * env(int(.25 * SR), d=.2))), .3)
# ---- phone
bz = tone(150, .42, "sq") * .5 + tone(75, .42, "saw") * .5; save("buzz", mix(1.3, (0, lp(bz, 900) * np.hanning(int(.42 * SR)) ** .3), (.6, lp(bz, 900) * np.hanning(int(.42 * SR)) ** .3)), .5)
save("phone_key", mix(.12, (0, tone(697, .08) * .5 + tone(1336, .08) * .5)), .25); save("blip", tone(520, .03, "sq") * env(int(.03 * SR), d=.02), .12); save("blip_low", tone(170, .035, "saw") * env(int(.035 * SR), d=.03), .2)
# ---- the law
save("boot", mix(.45, (0, lp(noise(.2), 180, 3) * env(int(.2 * SR), d=.08) * 4), (0, tone(np.linspace(80, 40, int(.2 * SR)), .2) * env(int(.2 * SR), d=.1)), (.09, bp(noise(.06), 400, 1500) * env(int(.06 * SR), d=.03) * .5)), .85)
ram = mix(1.5, (0, lp(noise(.5), 350, 3) * env(int(.5 * SR), d=.2) * 5), (0, tone(np.linspace(110, 28, int(.5 * SR)), .5) * env(int(.5 * SR), d=.25) * 1.5), *[(.02 + rng.uniform(0, .35), bp(noise(.05), 800, 5000) * env(int(.05 * SR), d=.02) * rng.uniform(.4, 1.2)) for _ in range(22)])
save("ram", np.tanh(reverb(ram, .9, .3)[:int(2.0 * SR)] * 1.4), .98)
sr = tone(620 + 260 * np.sin(2 * np.pi * .55 * t(4)), 4, "tri"); save("siren", reverb(lp(sr, 1700) * np.minimum(1, t(4) / 1.2) * np.minimum(1, (4 - t(4)) / 1.0), 1.0, .5), .45)
save("powerdown", tone(np.geomspace(420, 24, int(1.6 * SR)), 1.6, "saw") * np.linspace(1, 0, int(1.6 * SR)) + mix(1.6, (0, lp(noise(.1), 600) * env(int(.1 * SR), d=.04) * 4)), .6)
save("thunder", lp(noise(3.6), 170, 2) * (env(int(3.6 * SR), a=.05, d=2.2, curve=4) + .4 * np.roll(env(int(3.6 * SR), a=.1, d=1.6, curve=4), int(.7 * SR))), .75)


# ---- beds and music
def rain(d):
    x = bp(noise(d), 700, 7000) * .22 + lp(noise(d), 420) * .8
    for _ in range(int(d * 42)):
        i = rng.integers(0, len(x) - 800); f = rng.uniform(1500, 4600); x[i:i + 480] += np.sin(2 * np.pi * f * np.arange(480) / SR) * np.exp(-np.arange(480) / 70) * rng.uniform(.05, .32)
    return x
loop("rain", rain(11), 1.0, .5)
loop("waves", (bp(noise(17), 250, 3200) * (.35 + .65 * np.clip(np.sin(2 * np.pi * t(17) / 8), 0, 1) ** 2)), 1.0, .5)
loop("drone", (tone(41.2, 13) + .7 * tone(43.6, 13) + .35 * tone(61.7, 13) + .5 * lp(noise(13), 90)) * (.75 + .25 * np.sin(2 * np.pi * t(13) / 6)), 1.0, .7)

NOTE = {n: i for i, n in enumerate("C C# D D# E F F# G G# A A# B".split())}
def hz(s): return 440 * 2 ** ((NOTE[s[:-1]] + 12 * (int(s[-1]) + 1) - 69) / 12)
def pad(ns, d, cut=700, a=1.2):
    x = sum(tone(hz(n) * (1 + dt), d, "saw") for n in ns for dt in (-.004, 0, .0045)); e = np.minimum(1, t(d) / a) * np.minimum(1, (d - t(d)) / a); return lp(x, cut) * e / len(ns)
def pluck(n, d=1.6, cut=1500): x = tone(hz(n), d, "tri") + .3 * tone(hz(n) * 2, d); return lp(x, cut) * env(int(d * SR), a=.004, d=d * .5, curve=4)
def ep(n, d=2.6): f = hz(n); return (np.sin(2 * np.pi * f * t(d) + 1.6 * np.sin(2 * np.pi * f * 2 * t(d)) * np.exp(-4 * t(d)))) * env(int(d * SR), a=.006, d=1.6, curve=4)
def bass(n, d=.4): return lp(tone(hz(n), d, "saw") + tone(hz(n) / 2, d, "sq"), 420) * env(int(d * SR), a=.005, d=d, curve=4)
def hat(d=.04): return hp(noise(d), 7000) * env(int(d * SR), d=d * .4)
def kick(): return tone(np.geomspace(130, 42, int(.22 * SR)), .22) * env(int(.22 * SR), d=.13)

# desk: slow noir electric piano over a held pad
B = 60 / 66
parts = []
for i, (ch, mel) in enumerate(((("A2", "C3", "E3", "B3"), ("E4", "B4", "A4")), (("F2", "C3", "E3", "A3"), ("C5", "A4")), (("D2", "A2", "F3", "C4"), ("F4", "E4", "D4")), (("E2", "G#2", "D3", "B3"), ("G#4", "B4", "E4")))):
    T0 = i * 8 * B; parts.append((T0, pad(ch, 8 * B + 1.2, 520) * .55)); parts += [(T0 + k * .03, ep(n) * .22) for k, n in enumerate(ch)]
    parts += [(T0 + (2 + k * 1.5 + (.5 if k == 1 else 0)) * B, ep(n) * .3) for k, n in enumerate(mel)]; parts += [(T0 + k * B * 4, bass(ch[0], 1.2) * .3) for k in range(2)]
L = 32 * B; x = mix(L + 1.2, *parts); loop("mus_desk", reverb(x, 2.0, .45)[:int((L + 1.0) * SR)], 1.0, .55)
# market: nervous 16th pulse
B = 60 / 118; parts = []
arp = [("D2", "D3 F3 A3 C4 A3 F3 E3 F3"), ("D2", "D3 F3 A3 D4 A3 F3 E3 C3"), ("A#1", "D3 F3 A#3 D4 A#3 F3 E3 F3"), ("A1", "C#3 E3 A3 C#4 A3 G3 E3 C#3")]
for i, (b, a) in enumerate(arp * 2):
    T0 = i * 4 * B
    for s in range(16): parts.append((T0 + s * B / 4, pluck(a.split()[s % 8], .35, 900 + 90 * i) * (.34 if s % 4 else .5))); parts.append((T0 + s * B / 4, hat() * (.10 if s % 2 else .05)))
    for s in range(8): parts.append((T0 + s * B / 2, bass(b, .24) * .55))
    for s in range(4): parts.append((T0 + s * B, kick() * .7))
    parts.append((T0, pad([b[:-1] + "3", a.split()[2], a.split()[3]], 4 * B + .5, 900 + i * 80, .3) * .22))
L = 32 * B; x = mix(L + .5, *parts); x[:int(.5 * SR)] += x[-int(.5 * SR):] * 0; loop("mus_market", x[:int((L + .06) * SR)], .06, .55)
# night: two chords and a lonely lead
B = 60 / 56; parts = []
for i, (ch, mel) in enumerate(((("A2", "E3", "G3", "C4"), ("E5", "D5", "C5")), (("D2", "A2", "F3", "C4"), ("A4", "C5")), (("F2", "C3", "E3", "A3"), ("G4", "A4", "E4")), (("E2", "B2", "D3", "G3"), ("B4",)))):
    T0 = i * 6 * B; parts.append((T0, pad(ch, 6 * B + 1.5, 600, 1.6) * .7)); parts += [(T0 + (1 + k * 1.5) * B, pluck(n, 2.4, 1900) * .22) for k, n in enumerate(mel)]
L = 24 * B; x = mix(L + 1.5, *parts); loop("mus_night", reverb(x, 2.6, .55)[:int((L + 1.2) * SR)], 1.2, .5)
# dawn: the only major-key piece in the game
B = 60 / 72; parts = []
for i, (ch, mel) in enumerate(((("C3", "G3", "B3", "E4"), ("G4", "E5", "D5")), (("A2", "E3", "G3", "C4"), ("C5", "B4")), (("F2", "C3", "A3", "E4"), ("A4", "C5", "E5")), (("G2", "D3", "B3", "F4"), ("D5", "B4", "G4")))):
    T0 = i * 8 * B; parts.append((T0, pad(ch, 8 * B + 1.2, 900) * .5)); parts += [(T0 + k * .05, ep(n, 3.2) * .25) for k, n in enumerate(ch)]; parts += [(T0 + (2 + 1.5 * k) * B, ep(n) * .3) for k, n in enumerate(mel)]
L = 32 * B; x = mix(L + 1.2, *parts); loop("mus_dawn", reverb(x, 2.2, .45)[:int((L + 1.0) * SR)], 1.0, .55)
print(len(os.listdir(OUT)), "files")
