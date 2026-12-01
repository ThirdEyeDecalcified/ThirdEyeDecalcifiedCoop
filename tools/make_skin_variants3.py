import sys, os, glob
import numpy as np
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
def lum(a): return a @ np.array([0.299, 0.587, 0.114])
def ramp(l, stops):
    xs = [p for p, _ in stops]; o = np.zeros(l.shape + (3,))
    for c in range(3): o[..., c] = np.interp(l, xs, [col[c] for _, col in stops])
    return o
def grid(a):
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    return x / w, y / h
def noise(h, w, seed, octaves=5):
    rng = np.random.default_rng(seed); tot = np.zeros((h, w)); amp = 1; s = 0
    for o in range(octaves):
        n = 4 * 2 ** o
        g = rng.random((n + 1, n + 1))
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        tot += np.asarray(im, dtype=np.float32) / 255 * amp; s += amp; amp *= 0.5
    return tot / s
def keep_shading(a, pattern, strength=0.85):
    l = lum(a)[..., None] / 255
    sh = 0.35 + 0.65 * l / (l.mean() + 1e-3) * 0.6
    return pattern * (1 - strength + strength * np.clip(sh, 0, 1.6))
def fire(a):
    h, w = a.shape[:2]; x, y = grid(a)
    n = noise(h, w, 7)
    f = np.clip((n * 1.4 + (1 - y) * 0.35 + np.sin(x * 40 + n * 9) * 0.08) - 0.25, 0, 1)
    pat = ramp(f, [(0, (20, 0, 0)), (0.35, (170, 20, 0)), (0.6, (255, 110, 0)), (0.8, (255, 210, 40)), (1, (255, 255, 200))])
    return keep_shading(a, pat)
def tiedye(a):
    h, w = a.shape[:2]; x, y = grid(a)
    cx, cy = 0.5, 0.5
    r = np.hypot(x - cx, y - cy); t = np.arctan2(y - cy, x - cx)
    n = noise(h, w, 3, 4)
    v = (r * 9 + np.sin(t * 6 + r * 10) * 0.6 + n * 2.5) % 1.0
    hsv = np.stack([v, np.full_like(v, 0.85), np.full_like(v, 1.0)], -1)
    rgb = np.asarray(Image.fromarray((hsv * 255).astype(np.uint8), 'HSV').convert('RGB'), dtype=np.float32)
    return keep_shading(a, rgb, 0.75)
def fractal(a):
    h, w = a.shape[:2]
    sw, shh = 512, 512
    y, x = np.mgrid[-1.2:1.2:shh * 1j, -1.9:0.7:sw * 1j]
    c = x + 1j * y; z = np.zeros_like(c); it = np.zeros(c.shape)
    for k in range(60):
        m = np.abs(z) <= 2; z[m] = z[m] ** 2 + c[m]; it[m] += 1
    v = (it / 60) ** 0.5
    pat = ramp(v, [(0, (10, 0, 40)), (0.3, (80, 0, 160)), (0.55, (0, 170, 255)), (0.8, (120, 255, 120)), (1, (255, 255, 255))])
    pat = np.asarray(Image.fromarray(pat.astype(np.uint8)).resize((w, h), Image.BICUBIC), dtype=np.float32)
    return keep_shading(a, pat, 0.8)
def fifties(a):
    # 1950s diner / atomic-age: turquoise, cherry red, cream, with polka dots
    h, w = a.shape[:2]; x, y = grid(a)
    l = lum(a) / 255
    base = ramp(l, [(0, (30, 60, 70)), (0.35, (40, 190, 180)), (0.6, (220, 40, 60)), (0.85, (245, 232, 200)), (1, (255, 250, 235))])
    sp = 72
    gx = (x * w) % sp - sp / 2; gy = (y * h + ((x * w // sp) % 2) * sp / 2) % sp - sp / 2
    dots = (np.hypot(gx, gy) < sp * 0.18)[..., None]
    return np.where(dots, base * 0.55 + np.array([245, 232, 200]) * 0.45, base)
def xray(a):
    # a radiograph: dense parts bright, soft parts dark blue, a little glow
    l = lum(a) / 255
    d = np.clip((1 - l) ** 1.4, 0, 1)
    img = ramp(d, [(0, (0, 4, 18)), (0.4, (20, 60, 110)), (0.75, (150, 200, 240)), (1, (245, 252, 255))])
    blur = np.asarray(Image.fromarray(img.astype(np.uint8)).resize((a.shape[1] // 8, a.shape[0] // 8)).resize((a.shape[1], a.shape[0]), Image.BICUBIC), dtype=np.float32)
    return np.clip(img * 0.8 + blur * 0.35, 0, 255)
V = {"Fire": fire, "TieDye": tiedye, "Fractal": fractal, "Fifties": fifties, "RealXRay": xray}
files = glob.glob(os.path.join(src, '**', '*_c.png'), recursive=True)
for f in files:
    a = np.asarray(Image.open(f).convert('RGB')).astype(np.float32)
    name = os.path.splitext(os.path.basename(f))[0]
    for v, fn in V.items():
        os.makedirs(os.path.join(out, v), exist_ok=True)
        Image.fromarray(np.clip(fn(a), 0, 255).astype(np.uint8)).save(os.path.join(out, v, name + '.jpg'), quality=86)
print(len(files), "x", len(V))
