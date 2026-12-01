import sys, os, glob
import numpy as np
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
def lum(a): return a @ np.array([0.299, 0.587, 0.114])
def ramp(l, stops):
    # stops: list of (pos 0..1, (r,g,b) 0..255)
    xs = [p for p, _ in stops]; out = np.zeros(l.shape + (3,))
    for c in range(3):
        out[..., c] = np.interp(l, xs, [col[c] for _, col in stops])
    return out
def kmeans(px, k=4, it=12, seed=1):
    rng = np.random.default_rng(seed)
    c = px[rng.choice(len(px), k, replace=False)].astype(float)
    for _ in range(it):
        d = ((px[:, None, :] - c[None]) ** 2).sum(2); lab = d.argmin(1)
        for j in range(k):
            m = px[lab == j]
            if len(m): c[j] = m.mean(0)
    return c
def palette(a, perm_kind):
    small = a[::16, ::16].reshape(-1, 3)
    c = kmeans(small, 4)
    order = np.argsort(lum(c))            # darkest .. brightest
    c = c[order]
    flat = a.reshape(-1, 3)
    lab = np.zeros(len(flat), dtype=int); best = np.full(len(flat), 1e18)
    for j in range(4):
        d = ((flat - c[j]) ** 2).sum(1); m = d < best; best[m] = d[m]; lab[m] = j
    perm = {"A": [1, 2, 3, 0], "B": [2, 3, 0, 1], "C": [3, 2, 1, 0]}[perm_kind]
    # keep each pixel's shading, give it another part's colour (brightness kept)
    newc = c[perm]
    shift = newc - c
    outp = flat + shift[lab]
    # keep the original brightness so shapes still read
    l0 = lum(flat); l1 = lum(outp) + 1e-3
    outp = outp * (l0 / l1)[:, None]
    return outp.reshape(a.shape)
def scan(img):
    o = img.copy(); o[::4] *= 0.55; return o
V = {
 "PaletteA": lambda a: palette(a, "A"),
 "PaletteB": lambda a: palette(a, "B"),
 "PaletteC": lambda a: palette(a, "C"),
 "Thermal":  lambda a: ramp(lum(a) / 255, [(0, (10, 0, 40)), (0.25, (60, 0, 160)), (0.45, (200, 0, 120)), (0.65, (255, 60, 0)), (0.85, (255, 210, 0)), (1, (255, 255, 230))]),
 "Hologram": lambda a: scan(ramp(lum(a) / 255, [(0, (0, 20, 40)), (0.5, (40, 200, 255)), (1, (220, 255, 255))])),
 "Gold":     lambda a: ramp(lum(a) / 255, [(0, (40, 20, 0)), (0.4, (160, 100, 20)), (0.75, (240, 190, 70)), (1, (255, 245, 200))]),
 "Chrome":   lambda a: ramp(np.clip((lum(a) / 255 - 0.5) * 1.8 + 0.5, 0, 1), [(0, (15, 18, 25)), (0.5, (150, 160, 175)), (0.8, (235, 240, 250)), (1, (255, 255, 255))]),
 "Comic":    lambda a: np.round(np.clip((lum(a)[..., None] + (a - lum(a)[..., None]) * 1.6), 0, 255) / 64) * 64,
 "NightVision": lambda a: ramp(np.clip(lum(a) / 255 * 1.3, 0, 1), [(0, (0, 10, 0)), (0.5, (40, 180, 40)), (1, (200, 255, 180))]),
 "Toxic":    lambda a: ramp(lum(a) / 255, [(0, (10, 25, 0)), (0.45, (110, 190, 0)), (0.8, (220, 255, 40)), (1, (250, 255, 190))]),
}
files = glob.glob(os.path.join(src, '**', '*_c.png'), recursive=True)
for f in files:
    a = np.asarray(Image.open(f).convert('RGB')).astype(np.float32)
    name = os.path.splitext(os.path.basename(f))[0]
    for v, fn in V.items():
        os.makedirs(os.path.join(out, v), exist_ok=True)
        Image.fromarray(np.clip(fn(a), 0, 255).astype(np.uint8)).save(os.path.join(out, v, name + '.jpg'), quality=88)
print(len(files), "pictures x", len(V))
