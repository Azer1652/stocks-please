"""Paper grain used by every document. usage: python tools/gen_paper.py"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
A = os.path.join(os.path.dirname(__file__), "..", "assets", "art")
r = np.random.default_rng(3); H, W = 220, 270
n = gaussian_filter(r.normal(0, 1, (H, W)), 9); n = n / np.abs(n).max(); f = gaussian_filter(r.normal(0, 1, (H, W)), (.4, 2.2)); f = f / np.abs(f).max()
v = n * .55 + f * .45 + (r.random((H, W)) > .9965) * -.9
for y in (59, 118, 177): v[y] -= .42; v[y + 1] += .34
q = np.round(v * 5) / 5
out = np.zeros((H, W, 4), np.uint8); out[..., 3] = (np.clip(np.abs(q), 0, 1) * 46).astype(np.uint8); out[q > 0, :3] = 255; out[q <= 0, :3] = (74, 52, 30)
Image.fromarray(out).save(os.path.join(A, "grain.png"), optimize=True)
yy, xx = np.mgrid[0:52, 0:52]; d = np.hypot(xx - 26, yy - 26); a = np.arctan2(yy - 26, xx - 26)
ring = np.where(np.abs(d - 21 - np.sin(a * 2) * .6) < 1.6 + np.sin(a * 3 + 1) * .7, .34, 0) + np.where((d < 20) & (r.random((52, 52)) > .8), .05, 0)
o = np.zeros((52, 52, 4), np.uint8); o[..., :3] = (96, 58, 24); o[..., 3] = (ring * 255).astype(np.uint8); Image.fromarray(o).save(os.path.join(A, "coffee.png"), optimize=True)
