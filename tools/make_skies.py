"""Sky pictures for the mod's "Sky picture" trainer row (Mods/OverkillCoop/skies).

Each is an equirectangular panorama, 2048 x 1024: across = all the way round (azimuth), down =
straight up (top row) to straight down (bottom row), the horizon on the middle row. Made from
scratch here (noise, gradients and shapes) - nothing taken from the game - so this script can
live in the repository; the pictures themselves go only to the user's own install.

python3 make_skies.py <out dir> [name ...]      (no names: all of them)
"""
import math, os, sys
import numpy as np
import cv2

# Drawn as a whole sphere 4096 x 4096, then only the top half is kept (4096 x 2048): the
# game's sky dome lays the whole picture from straight up down to the horizon, so a normal
# panorama's horizon landed half way up the sky and its ground filled the rest (seen with the
# Calibration_Grid picture). Saved mirrored left-right too: the dome is seen from inside.
W, H = 8192, 8192
HH = H // 2          # (only the top half - the sky - is ever worked out: rows 0 .. HH-1)
RNG = np.random.default_rng(1956)

# ---------------------------------------------------------------- directions of every pixel
u = (np.arange(W, dtype=np.float32) + 0.5) / W
v = (np.arange(HH, dtype=np.float32) + 0.5) / H
AZ = (u * 2 * np.pi)[None, :].repeat(HH, 0)                 # 0 .. 2pi
EL = (np.pi / 2 - v * np.pi)[:, None].repeat(W, 1)         # +pi/2 (up) .. -pi/2 (down)
CE, SE = np.cos(EL), np.sin(EL)
DX, DY, DZ = CE * np.cos(AZ), CE * np.sin(AZ), SE


def direction(az_deg, el_deg):
    a, e = math.radians(az_deg), math.radians(el_deg)
    return np.array([math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e)], np.float32)


def ang_to(az_deg, el_deg):
    """angle (radians) of every pixel from a direction"""
    d = direction(az_deg, el_deg)
    c = np.clip(DX * d[0] + DY * d[1] + DZ * d[2], -1, 1)
    return np.arccos(c)


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def col(*c):
    return np.array(c, np.float32) / 255.0


# ---------------------------------------------------------------- noise (tiles seamlessly)
def tile_noise(size=1024, octaves=7, base=4, persistence=0.5, seed=0):
    rng = np.random.default_rng(seed)
    out = np.zeros((size, size), np.float32)
    amp, tot = 1.0, 0.0
    for k in range(octaves):
        g = base * (2 ** k)
        if g > size:
            break
        grid = rng.random((g, g)).astype(np.float32)
        big = cv2.resize(np.tile(grid, (3, 3)), (size * 3, size * 3), interpolation=cv2.INTER_CUBIC)
        out += big[size:2 * size, size:2 * size] * amp
        tot += amp
        amp *= persistence
    out /= tot
    out = (out - out.min()) / (out.max() - out.min() + 1e-6)
    return out


def sample(tex, x, y):
    """sample a tiling texture at float pixel coords (wraps)"""
    return cv2.remap(tex, x.astype(np.float32), y.astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)


def cloud_plane(tex, scale=900.0, height=1.0, drift=(0, 0), sharp_tex=None):
    """clouds on a flat layer above: perspective-correct, thinning into the haze at the horizon"""
    el = np.maximum(EL, 0.012)
    d = height / np.tan(el)                       # distance along the ground to the cloud point
    x = DX / np.maximum(CE, 1e-4) * d * scale + drift[0]
    y = DY / np.maximum(CE, 1e-4) * d * scale + drift[1]
    s = sample(tex, x, y)
    # fine detail on top (the base noise alone gave soft, smeared cloud edges up close): a
    # small-grained noise at 6x the scale, strongest overhead where clouds are seen biggest
    global _FINE
    try:
        _FINE
    except NameError:
        _FINE = tile_noise(1024, 6, 16, 0.6, 999)
    fine = sample(_FINE, x * 6.0, y * 6.0)
    s = np.clip(s + (fine - 0.5) * 0.22 * (1 - smooth(d, 1.0, 3.0)), 0, 1)
    # far away: ever more blurred noise (no shimmer or stripes toward the horizon), and at the
    # very horizon just its average
    b1 = sample(cv2.GaussianBlur(tex, (0, 0), 4), x, y)
    b2 = sample(cv2.GaussianBlur(tex, (0, 0), 14), x, y)
    out = lerp(s, b1, smooth(d, 1.5, 4.0))
    out = lerp(out, b2, smooth(d, 4.0, 10.0))
    out = lerp(out, np.full_like(out, float(tex.mean())), smooth(d, 10.0, 30.0))
    return out, d


def stars(img, count=9000, band=None, seed=2, mag=1.0, upper_only=True):
    rng = np.random.default_rng(seed)
    n = count
    az = rng.random(n) * 2 * np.pi
    z = rng.random(n) * (1 if upper_only else 2) - (0 if upper_only else 1)
    el = np.arcsin(z)
    if band is not None:
        # more of them in a band across the sky (the Milky Way)
        extra = int(n * 0.8)
        a2 = rng.random(extra) * 2 * np.pi
        e2 = np.clip(np.sin(a2 + band) * 0.55 + rng.normal(0, 0.12, extra), -0.2, 1.45)
        az, el = np.concatenate([az, a2]), np.concatenate([el, e2])
    xs = (az / (2 * np.pi) * W).astype(int) % W
    ys = ((np.pi / 2 - el) / np.pi * H).astype(int)
    keep = (ys >= 0) & (ys < H // 2 - 4)
    xs, ys = xs[keep], ys[keep]
    b = (rng.random(len(xs)) ** 6) * 1.6 * mag + 0.08
    b = b * np.clip((H // 2 - ys) / (H * 0.04), 0.05, 1.0)     # (dimmer in the haze low down)
    tint = rng.random(len(xs))
    layer = np.zeros((HH, W, 3), np.float32)
    for (x, y, bb, t) in zip(xs, ys, b, tint):
        c = np.array([1.0, 0.95, 0.9]) if t < 0.6 else (np.array([0.75, 0.85, 1.0]) if t < 0.85 else np.array([1.0, 0.8, 0.6]))
        layer[y, x] += c * bb
    # a little glow round the bright ones; stretched across near the top (the projection)
    glow = cv2.GaussianBlur(layer, (0, 0), 1.2)
    layer = layer * 0.7 + glow * 2.2
    return img + layer


def milky_way(img, tilt=0.6, strength=0.25, seed=5):
    n = tile_noise(1024, 8, 6, 0.55, seed)
    band_center = np.sin(AZ + tilt) * 0.55
    dist = np.abs(EL - band_center)
    band = np.exp(-(dist / 0.18) ** 2)
    x = AZ / (2 * np.pi) * 2048
    y = (EL + 1.6) / 3.2 * 1024
    detail = sample(n, x, y)
    neb = band * smooth(detail, 0.35, 0.85) * strength
    tint = np.stack([0.85 + 0.15 * detail, 0.8 + 0.1 * detail, 1.0 - 0.1 * detail], -1)
    return img + neb[..., None] * tint * (EL[..., None] > -0.05)


def below_horizon(img, ground=(0.03, 0.03, 0.035), haze=None):
    """under the horizon: a dark ground with the horizon haze carried over a little"""
    g = np.array(ground, np.float32)
    t = smooth(-EL, 0.0, 0.25)[..., None]
    hz = img[H // 2 - 40:H // 2 - 2, :, :].mean(0, keepdims=True)   # the colour just above the horizon
    hz = cv2.GaussianBlur(hz, (0, 0), 40)
    hz = np.repeat(hz, HH, 0)
    base = lerp(hz, g[None, None, :], t)
    mask = (EL < 0)[..., None]
    return np.where(mask, base, img)


def tonemap(img, exposure=1.0, gamma=1.0):
    x = img * exposure
    x = x / (1 + 0.15 * x)            # soft roll-off of the brightest parts
    x = np.clip(x, 0, 1) ** gamma
    return x


def dither_save(img, path):
    noise = (RNG.random(img.shape[:2]).astype(np.float32)[..., None] - 0.5) / 255.0
    out = np.clip((img + noise) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    cv2.imwrite(path, cv2.cvtColor(out, cv2.COLOR_RGB2BGR), [cv2.IMWRITE_PNG_COMPRESSION, 6])


def sky_gradient(stops):
    """stops: [(elevation degrees, rgb 0..1)], from low to high"""
    el = np.degrees(EL)
    out = np.zeros((HH, W, 3), np.float32)
    es = [s[0] for s in stops]
    for c in range(3):
        out[..., c] = np.interp(el, es, [s[1][c] for s in stops])
    return out


def sun_disc(img, az, el, radius_deg=1.2, color=(1.0, 0.95, 0.8), glow=0.6, glow_w=12.0, core=8.0):
    a = np.degrees(ang_to(az, el))
    disc = smooth(-a, -radius_deg, -radius_deg * 0.8) * core
    g = np.exp(-(a / glow_w) ** 2) * glow + np.exp(-(a / (glow_w * 4)) ** 2) * glow * 0.35
    return img + (disc + g)[..., None] * np.array(color, np.float32)


def gnomonic_paste(img, canvas_rgba, az, el, fov_deg, roll_deg=0.0):
    """lay a flat picture (RGBA float 0..1) on the sky, centred on a direction, fov_deg wide"""
    ch, cw = canvas_rgba.shape[:2]
    c = direction(az, el)
    up0 = np.array([0, 0, 1], np.float32)
    right = np.cross(c, up0)
    right /= np.linalg.norm(right) + 1e-9
    up = np.cross(right, c)
    r = math.radians(roll_deg)
    right, up = right * math.cos(r) + up * math.sin(r), up * math.cos(r) - right * math.sin(r)
    dot = DX * c[0] + DY * c[1] + DZ * c[2]
    front = dot > 0.05
    px = (DX * right[0] + DY * right[1] + DZ * right[2]) / np.maximum(dot, 1e-3)
    py = (DX * up[0] + DY * up[1] + DZ * up[2]) / np.maximum(dot, 1e-3)
    half = math.tan(math.radians(fov_deg / 2))
    mx = (px / half * 0.5 + 0.5) * cw
    my = (0.5 - py / half * 0.5 * (cw / ch)) * ch
    m = cv2.remap(canvas_rgba.astype(np.float32), mx.astype(np.float32), my.astype(np.float32), cv2.INTER_LINEAR,
                  borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    a = m[..., 3:4] * front[..., None]
    return img * (1 - a) + m[..., :3] * a


# ---------------------------------------------------------------- pieces
def lightning_bolt(canvas, x0, y0, length, seed, width=3, depth=0):
    rng = np.random.default_rng(seed)
    if length < 20 or depth > 3:
        return
    pts = [(x0, y0)]
    x, y = x0, y0
    while y < y0 + length:
        x += rng.normal(0, length * 0.035)
        y += rng.uniform(length * 0.02, length * 0.06)
        pts.append((x, y))
        if rng.random() < 0.08:
            lightning_bolt(canvas, x, y, (y0 + length - y) * 0.6, seed * 7 + int(y), max(1, width - 1), depth + 1)
    for (a, b) in zip(pts[:-1], pts[1:]):
        cv2.line(canvas, (int(a[0] * 4), int(a[1] * 4)), (int(b[0] * 4), int(b[1] * 4)), (1, 1, 1, 1), width * 4, cv2.LINE_AA, 2)


def mothership_canvas(size=2048):
    """the Furon mothership as seen from the ground: a vast saucer hanging overhead - its dark
    underside in rings of plating, small green lights round its rings, a few big glowing ports,
    a lit core, and its rim catching the sunset"""
    S = size
    cnv = np.zeros((S, S, 4), np.float32)
    cx, cy = S / 2, S * 0.46
    rx, ry = S * 0.47, S * 0.15
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    nx, ny = (xx - cx) / rx, (yy - cy) / ry
    r = np.sqrt(nx * nx + ny * ny)
    th = np.arctan2(ny, nx)
    body = smooth(-r, -1.0, -0.99)
    # the edge seen side-on: a thin band of hull above the underside's ellipse
    rim_band = smooth(-np.sqrt(nx * nx + ((yy - (cy - ry * 0.18)) / ry) ** 2), -1.0, -0.99) * (yy < cy)
    body = np.maximum(body, rim_band)
    # plating: rings and spokes, faint
    rings = 0.5 + 0.5 * np.cos(r * 2 * np.pi * 7)
    plates = (np.abs(np.sin(th * 36)) < 0.035) * smooth(r, 0.3, 0.32) * 0.06
    grooves = (np.abs(np.sin(r * np.pi * 7)) < 0.06) * 0.07
    shade = 0.06 + 0.05 * rings * smooth(r, 0.25, 1.0) + plates - grooves * 0.6
    # lit from the low sun on one side, and toward the rim
    shade = shade + 0.12 * smooth(r, 0.7, 1.0) * (0.5 + 0.5 * np.cos(th - 2.6))
    metal = np.stack([shade * 1.05, shade * 0.95, shade * 1.15], -1)
    rimlight = (rim_band * (1 - smooth(-r, -1.0, -0.99)))[..., None] * np.array([1.0, 0.6, 0.45])[None, None, :] * 0.5
    metal = metal + rimlight
    # small lights in rings (green, a few amber), and big round ports
    lights = np.zeros((S, S), np.float32)
    amber = np.zeros((S, S), np.float32)
    rng = np.random.default_rng(4)
    for rr, n, sz in [(0.96, 160, 0.0022), (0.80, 120, 0.0022), (0.64, 90, 0.0024), (0.47, 60, 0.0026)]:
        for j in range(n):
            a = j / n * 2 * np.pi
            lx, ly = cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr
            tgt = amber if rng.random() < 0.08 else lights
            cv2.circle(tgt, (int(lx * 4), int(ly * 4)), max(1, int(S * sz * 4)), 1.0, -1, cv2.LINE_AA, 2)
    for j in range(8):
        a = j / 8 * 2 * np.pi + 0.2
        lx, ly = cx + math.cos(a) * rx * 0.72, cy + math.sin(a) * ry * 0.72
        cv2.ellipse(lights, (int(lx * 4), int(ly * 4)), (int(S * 0.018 * 4), int(S * 0.018 * 4 * ry / rx)), 0, 0, 360, 0.7, -1, cv2.LINE_AA, 2)
    halo = cv2.GaussianBlur(lights, (0, 0), S * 0.006) + cv2.GaussianBlur(lights, (0, 0), S * 0.02) * 0.6
    ahalo = cv2.GaussianBlur(amber, (0, 0), S * 0.006)
    green = np.array([0.35, 1.0, 0.55], np.float32)
    orange = np.array([1.0, 0.6, 0.2], np.float32)
    core_r = np.sqrt(nx * nx + ny * ny)
    core = np.exp(-(core_r / 0.12) ** 2) * 1.4 + np.exp(-(core_r / 0.26) ** 2) * 0.3
    ring_core = np.exp(-((core_r - 0.2) / 0.02) ** 2) * 0.6
    corecol = np.array([0.55, 1.0, 0.75], np.float32)
    rgb = metal * body[..., None]
    rgb += (lights[..., None] * green * 2.0 + amber[..., None] * orange * 2.0) * body[..., None]
    rgb += (core + ring_core)[..., None] * corecol * body[..., None]
    rgb += halo[..., None] * green * 0.9 + ahalo[..., None] * orange * 0.8
    alpha = np.clip(body + np.clip(halo * 1.2 + ahalo, 0, 1) * 0.7, 0, 1)
    # a faint beam straight down from the core
    beam = np.exp(-(((xx - cx) / (S * 0.03)) ** 2)) * (yy > cy) * smooth(-(yy - cy), -S * 0.5, 0) * 0.35
    rgb += beam[..., None] * corecol * 0.5
    alpha = np.clip(alpha + beam * 0.5, 0, 1)
    cnv[..., :3] = rgb
    cnv[..., 3] = alpha
    return cnv


def moon_surface(seed=9, W2=2048):
    """a moon's surface as a lat/long map: dark seas, a lighter highland, and hundreds of
    craters with darker floors, bright rims and a few with rays; (albedo, crater relief)"""
    rng = np.random.default_rng(seed)
    H2 = W2 // 2
    lon = (np.arange(W2, dtype=np.float32) + 0.5) / W2 * 2 * np.pi
    lat = np.pi / 2 - (np.arange(H2, dtype=np.float32) + 0.5) / H2 * np.pi
    LON, LAT = np.meshgrid(lon, lat)
    big = cv2.resize(tile_noise(512, 6, 3, 0.55, seed), (W2, H2))
    mid = cv2.resize(tile_noise(512, 7, 12, 0.55, seed + 1), (W2, H2))
    seas = smooth(big + (mid - 0.5) * 0.3, 0.46, 0.6)
    albedo = 0.8 - 0.42 * seas + (mid - 0.5) * 0.14
    relief = np.zeros((H2, W2), np.float32)
    rays = np.zeros((H2, W2), np.float32)
    for k in range(520):
        r = (rng.pareto(2.0) + 1) * 2.8
        age = 0.25 + 0.75 * rng.random()          # (old craters worn down, fainter)
        if r > 70:
            continue
        cx, cy = rng.random() * W2, H2 / 2 + (rng.random() - 0.5) * H2 * 0.9
        sx = 1.0 / max(0.25, math.cos((0.5 - cy / H2) * math.pi))     # (wider near the poles on the map)
        x0, x1 = int(cx - r * sx * 2.5), int(cx + r * sx * 2.5) + 1
        y0, y1 = int(max(0, cy - r * 2.5)), min(H2, int(cy + r * 2.5) + 1)
        xs = np.arange(x0, x1) % W2
        dx = (np.arange(x0, x1)[None, :] - cx) / (r * sx)
        dy = (np.arange(y0, y1)[:, None] - cy) / r
        d = np.sqrt(dx * dx + dy * dy)
        bowl = -np.clip(1 - d, 0, 1) ** 1.5 * 0.9
        rim = np.exp(-((d - 1.0) / 0.18) ** 2) * 0.55
        relief[y0:y1][:, xs] += (bowl + rim) * min(1.0, r / 6) * age * 0.6
        albedo[y0:y1][:, xs] -= np.clip(1 - d, 0, 1) * 0.04 * age * (1 if r > 8 else 0.4)
        if r > 18 and age > 0.85:                                # a young crater: a soft bright splash round it
            rays[y0:y1][:, xs] += np.exp(-np.clip(d - 0.9, 0, None) / 0.9) * (d > 0.9) * 0.12
    albedo = np.clip(albedo + rays, 0.05, 1.2)
    return albedo, relief, LON, LAT


def moon_canvas(size=2048, tint=(1, 1, 1), phase=1.0, seed=9, light_dir=(-0.45, 0.25), eclipse=False):
    """a realistic moon disc (RGBA): the surface map wrapped onto a ball, lit from one side
    (the craters' rims and bowls shaded by that light), a soft clean edge, no halo"""
    S = size
    albedo, relief, _, _ = moon_surface(seed)
    H2, W2 = albedo.shape
    # relief -> slopes for shading
    gy, gx = np.gradient(cv2.GaussianBlur(relief, (0, 0), 0.8))
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    nx, ny = (xx - S / 2) / (S * 0.48), -(yy - S / 2) / (S * 0.48)
    r2 = nx * nx + ny * ny
    nz = np.sqrt(np.clip(1 - r2, 0, 1))
    lat = np.arcsin(np.clip(ny, -1, 1))
    lon = np.arctan2(nx, nz) + np.pi                     # (the near side faces us)
    mx = (lon / (2 * np.pi) * W2).astype(np.float32)
    my = ((np.pi / 2 - lat) / np.pi * H2).astype(np.float32)
    A = cv2.remap(albedo, mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_WRAP)
    GX = cv2.remap(gx.astype(np.float32), mx, my, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)
    GY = cv2.remap(gy.astype(np.float32), mx, my, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)
    lx, ly = light_dir
    lz = math.sqrt(max(0.0, 1 - lx * lx - ly * ly))
    if phase < 1.0:                                      # (a crescent: the light swings round behind)
        a = math.pi * (1 - phase)
        lx, lz = -math.sin(a) * 0.98, math.cos(a)
        ly = 0.1
    # surface normal bent by the crater slopes
    sx, sy, sz = nx - GX * 3.0, ny + GY * 3.0, nz
    sl = np.sqrt(sx * sx + sy * sy + sz * sz) + 1e-6
    lam = np.clip((sx * lx + sy * ly + sz * lz) / sl, 0, 1)
    # the moon's dust scatters back toward the light: flatter than a plain ball
    lit = lam ** 0.75 * (0.85 + 0.15 * nz)
    earth = 0.025 * (1 - lam)                            # (faint earthshine on the dark part)
    lum = A * (lit + earth)
    if eclipse:                                          # (in the earth's shadow: one edge darker)
        lum = lum * (0.35 + 0.65 * np.clip(0.55 + 0.7 * (nx * 0.75 + ny * 0.35), 0, 1))
    disc = smooth(1.0 - np.sqrt(r2), 0.0, 2.5 / S * 2)   # (anti-aliased edge, one or two pixels)
    rgb = lum[..., None] * np.array(tint, np.float32)
    # (the unlit part: the sky's own glow is in front of it, so it barely shows)
    if phase < 1.0:
        disc = disc * np.clip(lit * 4.0 + 0.12, 0, 1)
    return np.dstack([rgb * 1.15, disc])


def ringed_planet_canvas(size=2048):
    S = size
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx, cy = S / 2, S / 2
    pr = S * 0.22
    nx, ny = (xx - cx) / pr, (yy - cy) / pr
    r = np.sqrt(nx * nx + ny * ny)
    disc = smooth(-r, -1.0, -0.99)
    bands = np.sin(ny * 9 + np.sin(nx * 3) * 0.4) * 0.5 + 0.5
    nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
    light = np.clip(0.15 + 0.85 * (nx * 0.5 + nz * 0.8 - ny * 0.2), 0, 1)
    pc = lerp(np.array([0.85, 0.55, 0.35]), np.array([0.95, 0.85, 0.6]), bands[..., None]) * light[..., None]
    # rings: a tilted ellipse
    ang = math.radians(-18)
    rx_ = (xx - cx) * math.cos(ang) - (yy - cy) * math.sin(ang)
    ry_ = (xx - cx) * math.sin(ang) + (yy - cy) * math.cos(ang)
    rr = np.sqrt((rx_ / (S * 0.46)) ** 2 + (ry_ / (S * 0.1)) ** 2)
    ring = smooth(rr, 0.55, 0.58) * smooth(-rr, -1.0, -0.97) * (0.6 + 0.4 * np.sin(rr * 90) ** 2)
    behind = (ry_ < 0) & (r < 1.0)
    ring_a = ring * (~behind)
    rc = np.array([0.95, 0.85, 0.7]) * 0.9
    rgb = pc * disc[..., None]
    a = disc
    rgb = rgb * (1 - ring_a[..., None]) + rc * ring_a[..., None]
    a = np.clip(a + ring_a, 0, 1)
    return np.concatenate([rgb, a[..., None]], -1)


# ---------------------------------------------------------------- the skies
def sky_mothership():
    img = sky_gradient([(-5, col(40, 30, 50)), (0, col(255, 140, 90)), (5, col(220, 110, 110)), (15, col(120, 70, 120)),
                        (35, col(40, 30, 80)), (90, col(8, 10, 30))])
    img = stars(img, 7000, seed=11, mag=0.8) * 1.0
    img = milky_way(img, 1.4, 0.12)
    tex = tile_noise(1024, 8, 4, 0.55, 21)
    cl, d = cloud_plane(tex, 320, 1.0)
    clouds = smooth(cl, 0.55, 0.8) * smooth(np.degrees(EL), 0, 3)
    lit = np.array([1.0, 0.55, 0.45]) * 0.6
    img = lerp(img, (img * 0.3 + lit * (0.4 + 0.6 * smooth(-np.degrees(EL), -30, 0))[..., None]), clouds[..., None] * 0.85)
    img = sun_disc(img, 200, 2, 1.0, (1.0, 0.55, 0.3), 0.5, 10, 6)
    ms = mothership_canvas(2048)
    sky_under = img.copy()
    img = gnomonic_paste(img, ms, 20, 38, 95, 0)
    # (a little of the sky's haze over it: it's far up)
    img = lerp(img, sky_under, 0.12)
    return below_horizon(img, (0.04, 0.025, 0.03))


def sky_aurora():
    img = sky_gradient([(-5, col(5, 8, 14)), (0, col(14, 26, 38)), (20, col(6, 12, 24)), (90, col(2, 3, 10))])
    img = stars(img, 14000, band=0.9, seed=3, mag=1.2)
    img = milky_way(img, 0.9, 0.28)
    el = np.degrees(EL)
    n1 = tile_noise(1024, 6, 3, 0.6, 31)
    n2 = tile_noise(1024, 7, 8, 0.6, 32)
    x = AZ / (2 * np.pi) * 1024
    total = np.zeros((HH, W), np.float32)
    mixes = np.zeros((HH, W), np.float32)
    # three folded ribbons at different heights and places round the sky
    for k, (base, amp, freq, strength, centre) in enumerate([(14, 9, 2.0, 1.0, 0.3), (24, 7, 3.0, 0.7, 2.2), (34, 6, 2.5, 0.45, 4.2)]):
        wav = sample(n1, x * freq + k * 170, np.full_like(x, 150 + k * 260)) * amp * 2 - amp + base
        # bright lower fringe, fading up into the rays
        below = el - wav
        lower = np.exp(-np.clip(-below, 0, None) / 0.8) * (below < 0) * 0.0 + smooth(below, -0.5, 1.5)
        up = np.exp(-np.clip(below, 0, None) / (9 + 4 * k))
        rays = 0.35 + 1.4 * sample(n2, x * (10 + 4 * k) + k * 50, np.full_like(x, 300 + k * 50)) ** 2.5
        flicker = 0.6 + 0.8 * sample(n1, x * 0.7 + 400, np.full_like(x, 900 - k * 100))
        reach = (np.cos(AZ - centre) * 0.5 + 0.5) ** 1.2
        band = lower * up * rays * flicker * reach * strength
        total += band
        mixes += band * smooth(below, 2, 16)
    mix = (mixes / (total + 1e-3))[..., None]
    green = np.array([0.18, 1.0, 0.5], np.float32)
    teal = np.array([0.1, 0.7, 0.85], np.float32)
    pink = np.array([0.85, 0.3, 0.75], np.float32)
    colr = lerp(lerp(green, teal, smooth(mix, 0.0, 0.4)), pink, smooth(mix, 0.35, 0.9))
    img = img + total[..., None] * colr * 0.55
    # its glow on the sky low down
    img = img + cv2.GaussianBlur(total, (0, 0), 40)[..., None] * green * 0.12
    img = below_horizon(img, (0.01, 0.015, 0.02))
    return img


def sky_storm():
    img = sky_gradient([(-5, col(20, 22, 24)), (0, col(70, 75, 80)), (10, col(50, 55, 62)), (40, col(32, 35, 42)), (90, col(22, 24, 30))])
    tex = tile_noise(1024, 9, 3, 0.6, 41)
    cl, d = cloud_plane(tex, 260, 0.6)
    tex2 = tile_noise(1024, 9, 5, 0.55, 42)
    cl2, _ = cloud_plane(tex2, 420, 0.9, (300, 100))
    dens = smooth(cl * 0.6 + cl2 * 0.5, 0.35, 0.8)
    dark = np.array([0.08, 0.09, 0.1], np.float32)
    rim = np.array([0.35, 0.38, 0.42], np.float32)
    shade = lerp(rim, dark, smooth(cl2, 0.4, 0.9)[..., None])
    img = lerp(img, shade, dens[..., None] * 0.95)
    return below_horizon(img, (0.03, 0.03, 0.035))


def sky_sunset():
    img = sky_gradient([(-5, col(60, 30, 25)), (0, col(255, 150, 60)), (4, col(250, 120, 70)), (12, col(210, 100, 110)),
                        (30, col(90, 90, 160)), (90, col(30, 50, 110))])
    tex = tile_noise(1024, 8, 4, 0.55, 51)
    cl, d = cloud_plane(tex, 330, 1.0)
    streak = tile_noise(1024, 6, 2, 0.5, 52)
    st, _ = cloud_plane(cv2.resize(streak, (1024, 1024)), 300, 1.6)
    dens = smooth(cl, 0.5, 0.78) * 0.9 + smooth(st, 0.6, 0.85) * 0.5
    dens = np.clip(dens, 0, 1) * smooth(np.degrees(EL), 0.3, 4)
    sun_a = ang_to(250, 3)
    toward = np.exp(-(sun_a / 1.2) ** 2)
    under = lerp(np.array([0.55, 0.25, 0.35]), np.array([1.0, 0.55, 0.25]), toward[..., None])
    img = lerp(img, under * (0.6 + 0.6 * toward[..., None]), dens[..., None] * 0.85)
    img = sun_disc(img, 250, 3, 1.4, (1.0, 0.75, 0.4), 0.9, 9, 10)
    return below_horizon(img, (0.06, 0.035, 0.03))


def sky_sunrise():
    img = sky_gradient([(-5, col(50, 45, 60)), (0, col(255, 200, 170)), (5, col(255, 180, 190)), (15, col(190, 170, 220)),
                        (40, col(120, 160, 220)), (90, col(70, 120, 200))])
    tex = tile_noise(1024, 8, 6, 0.5, 61)
    cl, d = cloud_plane(tex, 380, 1.2)
    dens = smooth(cl, 0.6, 0.85) * smooth(np.degrees(EL), 0.5, 5)
    sun_a = ang_to(90, 4)
    toward = np.exp(-(sun_a / 1.0) ** 2)
    cc = lerp(np.array([0.95, 0.8, 0.9]), np.array([1.0, 0.85, 0.6]), toward[..., None])
    img = lerp(img, cc, dens[..., None] * 0.7)
    img = sun_disc(img, 90, 4, 1.0, (1.0, 0.9, 0.75), 0.45, 7, 6)
    return below_horizon(img, (0.06, 0.06, 0.07))


def sky_blood_moon():
    img = sky_gradient([(-5, col(10, 4, 6)), (0, col(60, 18, 20)), (10, col(30, 10, 16)), (90, col(5, 3, 8))])
    img = stars(img, 9000, seed=71, mag=0.9)
    moon = moon_canvas(2048, (1.0, 0.36, 0.24), 1.0, 72, (-0.2, 0.15), True)
    img = gnomonic_paste(img, moon, 300, 30, 16)
    halo = np.exp(-(ang_to(300, 30) / 0.2) ** 2) * 0.12
    img = img + halo[..., None] * np.array([0.8, 0.2, 0.15])
    tex = tile_noise(1024, 8, 4, 0.55, 73)
    cl, d = cloud_plane(tex, 700, 1.0)
    dens = smooth(cl, 0.62, 0.85) * smooth(np.degrees(EL), 0.3, 4)
    img = lerp(img, img * 0.3 + np.array([0.12, 0.03, 0.04]), dens[..., None] * 0.8)
    return below_horizon(img, (0.02, 0.01, 0.012))


def sky_twin_moons():
    img = sky_gradient([(-5, col(10, 20, 20)), (0, col(30, 90, 90)), (15, col(20, 50, 70)), (90, col(5, 8, 25))])
    img = stars(img, 12000, band=2.2, seed=81, mag=1.1)
    img = milky_way(img, 2.2, 0.22, 82)
    return below_horizon(img, (0.015, 0.02, 0.02))


def sky_pulp_planet():
    img = sky_gradient([(-5, col(30, 10, 40)), (0, col(255, 120, 90)), (8, col(180, 60, 120)), (30, col(70, 30, 110)), (90, col(15, 10, 40))])
    img = stars(img, 8000, seed=91, mag=0.9)
    img = gnomonic_paste(img, moon_canvas(2048, (0.95, 0.93, 0.9), 0.35, 92), 60, 50, 8)
    return below_horizon(img, (0.04, 0.02, 0.04))


def sky_winter():
    img = sky_gradient([(-5, col(150, 155, 165)), (0, col(205, 210, 220)), (20, col(170, 180, 195)), (90, col(120, 135, 160))])
    tex = tile_noise(1024, 9, 4, 0.6, 101)
    cl, d = cloud_plane(tex, 260, 0.8)
    dens = smooth(cl, 0.3, 0.75)
    img = lerp(img, np.array([0.62, 0.65, 0.7]), dens[..., None] * 0.6)
    img = sun_disc(img, 160, 18, 1.5, (1.0, 1.0, 0.95), 0.15, 8, 1.2)
    return below_horizon(img, (0.55, 0.56, 0.6))


def sky_autumn():
    img = sky_gradient([(-5, col(90, 70, 50)), (0, col(255, 205, 140)), (10, col(235, 190, 140)), (40, col(150, 170, 200)), (90, col(90, 130, 190))])
    tex = tile_noise(1024, 8, 5, 0.5, 111)
    cl, d = cloud_plane(tex, 400, 1.3)
    dens = smooth(cl, 0.58, 0.85) * smooth(np.degrees(EL), 0.5, 5)
    img = lerp(img, np.array([1.0, 0.92, 0.8]), dens[..., None] * 0.75)
    img = sun_disc(img, 230, 14, 1.1, (1.0, 0.85, 0.6), 0.35, 7, 6)
    return below_horizon(img, (0.12, 0.09, 0.06))


def sky_furon_nebula():
    img = sky_gradient([(-5, col(4, 2, 10)), (0, col(30, 10, 50)), (90, col(4, 3, 14))])
    img = stars(img, 16000, band=1.5, seed=121, mag=1.2)
    n1 = tile_noise(1024, 8, 3, 0.6, 122)
    n2 = tile_noise(1024, 8, 5, 0.55, 123)
    x, y = AZ / (2 * np.pi) * 1024, (EL + 1.6) / 3.2 * 1024
    a = sample(n1, x, y)
    b = sample(n2, x * 2, y * 2)
    neb = smooth(a, 0.45, 0.85) * (0.6 + 0.6 * b) * smooth(np.degrees(EL), -2, 12)
    c1, c2 = np.array([0.55, 0.15, 0.85]), np.array([0.1, 0.85, 0.55])
    img = img + neb[..., None] * lerp(c1, c2, smooth(b, 0.3, 0.8)[..., None]) * 0.7
    dust = smooth(sample(n2, x * 3 + 100, y * 3), 0.6, 0.8) * neb
    img = img * (1 - dust[..., None] * 0.6)
    return below_horizon(img, (0.01, 0.005, 0.02))


def thunderhead_canvas(seed, cw=2400, ch=1200, light=(-0.7, -0.55), base_col=(0.36, 0.3, 0.4),
                       lit_col=(1.0, 0.66, 0.48), anvil_dir=1):
    """a cumulonimbus: a density field built from many soft blobs (a broad billowing tower, a
    flat anvil blown out to one side at the top), lit from its own bumps so the lumps catch the
    light on one side, rain under its base. RGBA float on a cw x ch canvas, foot at the bottom"""
    rng = np.random.default_rng(seed)
    S = 2                                          # (the density is built at half size)
    w2, h2 = cw // S, ch // S
    yy, xx = np.mgrid[0:h2, 0:w2].astype(np.float32)
    D = np.zeros((h2, w2), np.float32)
    cx0, foot, top = w2 * 0.5, h2 * 0.98, h2 * 0.14

    def blob(x, y, r, sq=1.0, wgt=1.0):
        x0, x1 = int(max(0, x - 3 * r)), int(min(w2, x + 3 * r))
        y0, y1 = int(max(0, y - 3 * r * sq)), int(min(h2, y + 3 * r * sq))
        if x1 <= x0 or y1 <= y0:
            return
        dx = (xx[y0:y1, x0:x1] - x) / r
        dy = (yy[y0:y1, x0:x1] - y) / (r * sq)
        D[y0:y1, x0:x1] += np.exp(-(dx * dx + dy * dy) * 1.6) * wgt

    for k in range(900):                           # the tower
        t = rng.random() ** 0.9
        y = foot - t * (foot - top)
        half = w2 * (0.2 - 0.08 * t)
        x = cx0 + rng.normal(0, 0.42) * half + math.sin(t * 4 + seed) * w2 * 0.025
        r = w2 * (0.04 - 0.018 * t) * (0.5 + rng.random())
        blob(x, y, r, 1.0, 0.55)
    for k in range(260):                           # the domed top
        a = rng.random() * math.pi
        rr = rng.random() ** 0.5
        blob(cx0 + math.cos(a) * w2 * 0.13 * rr, top + h2 * 0.03 - math.sin(a) * h2 * 0.07 * rr, w2 * 0.022 * (0.5 + rng.random()), 1.0, 0.6)
    for k in range(700):                           # the anvil: a thin sheet, longer downwind
        s_ = rng.random() ** 0.8
        side = anvil_dir if rng.random() < 0.8 else -anvil_dir
        reach = 0.44 if side == anvil_dir else 0.16
        x = cx0 + side * s_ * w2 * reach
        y = top + rng.normal(0, h2 * 0.018) + s_ * h2 * 0.015
        blob(x, y, w2 * 0.03 * (1 - 0.55 * s_) * (0.5 + rng.random()), 0.32, 0.5 * (1 - 0.5 * s_))
    D = cv2.GaussianBlur(D, (0, 0), 0.8)
    n = cv2.resize(tile_noise(512, 7, 10, 0.55, seed + 3), (w2, h2))
    D = D * (0.75 + 0.5 * n)
    alpha = smooth(D, 0.18, 0.55)
    # light: from the slope of the (blurred) density, as though it were a lumpy surface
    Db = cv2.GaussianBlur(D, (0, 0), 2.0)
    gy, gx = np.gradient(Db)
    lx, ly = light
    ln = math.hypot(lx, ly) or 1
    bump = np.clip(0.5 - (gx * lx + gy * ly) / ln * 3.0, 0, 1)
    height = np.clip((foot - yy) / (foot - top), 0, 1)
    # the whole cloud brighter toward the light's side and toward the top, the lumps adding
    # a softer light-and-shade on top of that
    sidew = np.clip(0.5 + (xx - cx0) / (w2 * 0.35) * (lx / ln) * 0.5, 0, 1)
    lam = (0.25 + 0.75 * height) * (0.45 + 0.55 * sidew) * (0.55 + 0.6 * bump)
    base_c, lit_c = np.array(base_col, np.float32), np.array(lit_col, np.float32)
    rgb = lerp(base_c, lit_c, np.clip(lam, 0, 1)[..., None])
    rgb = rgb * (0.9 + 0.2 * n)[..., None]
    # rain hanging under the base, streaked
    streak = cv2.resize(tile_noise(512, 5, 64, 0.5, seed + 4), (w2, h2))
    rain = smooth(w2 * 0.15 - np.abs(xx - cx0), 0, w2 * 0.06) * smooth(yy, foot - h2 * 0.14, foot) * (0.35 + 0.45 * streak)
    rgb = lerp(rgb, base_c * 0.85, (rain * (1 - alpha))[..., None])
    alpha = np.maximum(alpha, rain * 0.65)
    rgba = np.dstack([rgb, alpha])
    return cv2.resize(rgba, (cw, ch), interpolation=cv2.INTER_CUBIC).clip(0, 3)


def paste_thunderhead(img, az, height_deg, seed, light=(-0.7, -0.55), anvil_dir=1, **kw):
    """a thunderhead standing on the horizon at an azimuth, its top height_deg above it"""
    can = thunderhead_canvas(seed, light=light, anvil_dir=anvil_dir, **kw)
    ch, cw = can.shape[:2]
    # the canvas (2:1) centred so its bottom edge sits on the horizon
    fov = height_deg * 2.0 * 1.04
    el_c = height_deg / 2.0 * 0.97
    out = gnomonic_paste(img, can, az, el_c, fov)
    # haze: the cloud's foot fades into the horizon colour
    hz = img[H // 2 - 30:H // 2 - 2].mean(0, keepdims=True)
    fade = (1 - smooth(np.degrees(EL), 0, height_deg * 0.3))[..., None] * 0.5
    diff = np.abs(out - img).sum(-1, keepdims=True) > 1e-4
    return np.where(diff, lerp(out, np.repeat(hz, HH, 0), fade), out)


def sky_distant_storm_dusk():
    """clear overhead at dusk, thunderstorms standing far off round the horizon"""
    img = sky_gradient([(-5, col(40, 30, 40)), (0, col(250, 150, 95)), (6, col(220, 120, 110)), (18, col(120, 100, 150)),
                        (45, col(50, 60, 120)), (90, col(20, 28, 70))])
    img = stars(img, 3000, seed=121, mag=0.4)
    img = sun_disc(img, 265, 2, 1.3, (1.0, 0.7, 0.4), 0.7, 9, 8)
    img = paste_thunderhead(img, 70, 26, 122, light=(-0.8, -0.45), anvil_dir=1)
    img = paste_thunderhead(img, 150, 16, 123, light=(-0.8, -0.4), anvil_dir=1)
    img = paste_thunderhead(img, 215, 10, 124, light=(0.8, -0.4), anvil_dir=-1)
    return below_horizon(img, (0.05, 0.035, 0.04))


def sky_storm_front():
    """a dark shelf of storm cloud rolling in from one side, the other side still clear"""
    img = sky_gradient([(-5, col(40, 45, 40)), (0, col(190, 200, 190)), (10, col(150, 175, 200)), (40, col(90, 130, 190)), (90, col(60, 100, 170))])
    tex = tile_noise(1024, 9, 3, 0.6, 131)
    cl, d = cloud_plane(tex, 300, 0.7)
    # the storm's half of the sky, its edge ragged
    edge = sample(tile_noise(1024, 6, 4, 0.5, 133), AZ / (2 * np.pi) * 2048, np.degrees(EL) * 12)
    front = smooth(np.cos(AZ - math.radians(20)) + (edge - 0.5) * 0.9 + (cl - 0.5) * 0.5, -0.4, 0.5)
    dens = np.clip(smooth(cl, 0.25, 0.75) * 0.6 + 0.45, 0, 1) * front
    dark = lerp(np.array([0.1, 0.12, 0.14], np.float32), np.array([0.28, 0.32, 0.34], np.float32), smooth(cl, 0.3, 0.9)[..., None])
    img = lerp(img, dark, dens[..., None] * 0.95)
    # the shelf: a lighter lip low down along the storm's leading edge
    eld = np.degrees(EL)
    lip = np.exp(-((eld - 7) / 2.5) ** 2) * front * (0.6 + 0.4 * cl)
    img = lerp(img, np.array([0.55, 0.6, 0.62], np.float32), lip[..., None] * 0.6)
    # rain under it, greyed toward the horizon
    rain = smooth(6 - eld, 0, 5) * front * (eld > -0.5)
    img = lerp(img, np.array([0.3, 0.33, 0.36], np.float32), rain[..., None] * 0.7)
    # fair-weather clouds on the clear side
    tex2 = tile_noise(1024, 8, 5, 0.5, 132)
    cl2, _ = cloud_plane(tex2, 400, 1.2)
    fair = smooth(cl2, 0.62, 0.8) * (1 - front) * smooth(eld, 1, 6)
    img = lerp(img, np.array([0.95, 0.96, 0.98], np.float32), fair[..., None] * 0.85)
    return below_horizon(img, (0.04, 0.05, 0.04))


def sky_gathering_storm():
    """low grey overcast, darker banks of storm cloud and rain curtains far off all round"""
    img = sky_gradient([(-5, col(30, 32, 34)), (0, col(120, 125, 130)), (15, col(85, 90, 98)), (90, col(55, 60, 70))])
    tex = tile_noise(1024, 9, 4, 0.6, 141)
    cl, d = cloud_plane(tex, 350, 0.8)
    img = lerp(img, lerp(np.array([0.18, 0.19, 0.21], np.float32), np.array([0.42, 0.44, 0.47], np.float32), cl[..., None]), 0.85)
    eld = np.degrees(EL)
    n = tile_noise(1024, 6, 8, 0.5, 142)
    x = np.degrees(AZ) / 360 * 4096
    curtains = smooth(sample(n, x * 0.5, np.zeros_like(x)), 0.55, 0.75) * smooth(9 - eld, 0, 7) * (eld > -0.5)
    streak = sample(tile_noise(1024, 5, 48, 0.5, 143), x * 0.3, eld * 2)
    img = lerp(img, np.array([0.2, 0.22, 0.25], np.float32), (curtains * (0.6 + 0.4 * streak))[..., None] * 0.8)
    return below_horizon(img, (0.04, 0.04, 0.045))


def jellyship_canvas(size=2048, seed=303):
    """an original Furon mothership seen from below and a little to the side: a broad saucer
    with radial ribs and teal light strips, magenta engine pods under its rim, a segmented
    spine hanging from its middle with curling arms, a pink beam trailing from the tip"""
    S = size
    rgb = np.zeros((S, S, 3), np.float32)
    a = np.zeros((S, S), np.float32)
    emis = np.zeros((S, S, 3), np.float32)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx, cy = S * 0.5, S * 0.3
    RX, RY = S * 0.46, S * 0.13                    # the saucer's rim, squashed by the angle
    hull = np.array([0.42, 0.42, 0.55], np.float32)
    dark = np.array([0.13, 0.12, 0.2], np.float32)
    teal = np.array([0.25, 1.0, 0.9], np.float32)
    pink = np.array([1.0, 0.25, 0.85], np.float32)
    n = cv2.resize(tile_noise(512, 7, 8, 0.55, seed), (S, S))

    def put(mask, color, alpha=1.0):
        m = np.clip(mask, 0, 1)[..., None] * alpha
        rgb[:] = rgb * (1 - m) + np.asarray(color, np.float32) * m
        a[:] = np.maximum(a, m[..., 0])

    # the upper dome, just showing above the rim (we're below it)
    e_top = ((xx - cx) / (RX * 0.82)) ** 2 + ((yy - (cy - RY * 0.35)) / (RY * 1.1)) ** 2
    put(smooth(1 - e_top, 0, 0.02) * (yy < cy), hull * 1.15)
    # the underside: a darker dish, lighter toward the rim
    e = ((xx - cx) / RX) ** 2 + ((yy - cy) / RY) ** 2
    under = smooth(1 - e, 0, 0.01)
    shade = lerp(dark, hull * 0.9, np.clip(e, 0, 1)[..., None] ** 1.5) * (0.85 + 0.3 * n)[..., None]
    rgb[:] = rgb * (1 - under[..., None]) + shade * under[..., None]
    a[:] = np.maximum(a, under)
    # the rim band: a bright edge all round
    rim = smooth(1 - np.abs(e - 0.93) / 0.07, 0, 0.3) * (e < 1.0)
    put(rim, hull * 1.35, 0.8)
    # radial ribs with teal light strips (12, alternating)
    ang = np.arctan2((yy - cy) / RY, (xx - cx) / RX)
    for k in range(12):
        th = k / 12 * 2 * np.pi
        dth = np.abs(((ang - th) + np.pi) % (2 * np.pi) - np.pi)
        rib = smooth(0.035 - dth, 0, 0.01) * (e < 0.92) * (e > 0.12)
        put(rib, hull * 0.7, 0.9)
        if k % 2 == 0:
            strip = smooth(0.009 - dth, 0, 0.004) * (e < 0.88) * (e > 0.18)
            emis[:] += strip[..., None] * teal * 1.6
    # panel lines: rings
    for r0 in (0.3, 0.55, 0.78):
        ring = smooth(0.012 - np.abs(np.sqrt(e) - r0), 0, 0.006) * (e < 1)
        put(ring, dark * 0.8, 0.7)
    # magenta engine pods under the rim (6), glowing
    for k in range(6):
        th = k / 6 * 2 * np.pi + 0.3
        px, py = cx + np.cos(th) * RX * 0.8, cy + np.sin(th) * RY * 0.8
        pe = ((xx - px) / (S * 0.04)) ** 2 + ((yy - py) / (S * 0.018)) ** 2
        put(smooth(1 - pe, 0, 0.1), dark * 1.2)
        emis[:] += (smooth(1 - pe * 2.2, 0, 0.3))[..., None] * pink * 2.0
    # the hub: rings and a ring of cyan lights
    he = ((xx - cx) / (RX * 0.2)) ** 2 + ((yy - cy) / (RY * 0.2)) ** 2
    put(smooth(1 - he, 0, 0.05), hull * 0.55)
    for k in range(8):
        th = k / 8 * 2 * np.pi
        lx_, ly_ = cx + np.cos(th) * RX * 0.15, cy + np.sin(th) * RY * 0.15
        d = ((xx - lx_) / (S * 0.008)) ** 2 + ((yy - ly_) / (S * 0.005)) ** 2
        emis[:] += np.exp(-d)[..., None] * teal * 2.5
    # the spine: segments hanging from the hub, narrowing, a light on each
    top_y, bot_y = cy + RY * 0.1, S * 0.86
    segs = 9
    for i in range(segs):
        t0, t1 = i / segs, (i + 1) / segs
        y0, y1 = lerp(top_y, bot_y, t0), lerp(top_y, bot_y, t1)
        w = S * (0.045 - 0.03 * t0)
        sway = math.sin(t0 * 2.4) * S * 0.015
        ym = (y0 + y1) / 2
        se = ((xx - cx - sway) / w) ** 2 + ((yy - ym) / ((y1 - y0) * 0.62)) ** 2
        put(smooth(1 - se, 0, 0.08), lerp(hull * 0.85, dark, 0.3 + 0.5 * t0))
        d = ((xx - cx - sway) / (w * 0.35)) ** 2 + ((yy - ym) / ((y1 - y0) * 0.12)) ** 2
        emis[:] += np.exp(-d * 1.5)[..., None] * teal * 1.4
    # curling arms off the upper spine, both sides, drooping then sweeping out
    rng = np.random.default_rng(seed)
    for side in (-1, 1):
        for j, (yb, reach, droop) in enumerate([(0.36, 0.36, 0.12), (0.42, 0.28, 0.2), (0.5, 0.2, 0.26), (0.6, 0.13, 0.2)]):
            pts = []
            for t in np.linspace(0, 1, 160):
                x = cx + side * (S * 0.02 + t * S * reach)
                y = S * yb + droop * S * math.sin(t * math.pi * 0.8) - t * t * S * 0.05
                pts.append((x, y, (1 - t) * S * 0.014 + S * 0.003))
            for (x, y, r) in pts:
                x0, x1, y0, y1 = int(max(0, x - r - 2)), int(min(S, x + r + 2)), int(max(0, y - r - 2)), int(min(S, y + r + 2))
                if x1 <= x0 or y1 <= y0:
                    continue
                d = ((xx[y0:y1, x0:x1] - x) ** 2 + (yy[y0:y1, x0:x1] - y) ** 2) / (r * r)
                m = smooth(1 - d, 0, 0.3)[..., None]
                c = np.asarray(hull * (0.75 + 0.1 * j) * (0.8 + 0.4 * (1 - d.clip(0, 1)))[..., None], np.float32)
                rgb[y0:y1, x0:x1] = rgb[y0:y1, x0:x1] * (1 - m) + c * m
                a[y0:y1, x0:x1] = np.maximum(a[y0:y1, x0:x1], m[..., 0])
            for (x, y, r) in pts[::12]:
                d = ((xx - x) ** 2 + (yy - y) ** 2) / ((r * 0.3) ** 2)
                emis[:] += np.exp(-d)[..., None] * teal * 1.0
    # the beam from the tip: a soft pink streak downward
    bx = cx + math.sin(2.4) * S * 0.015
    beam = np.exp(-((xx - bx) / (S * 0.012)) ** 2) * smooth(yy, bot_y - S * 0.02, bot_y + S * 0.01) * (1 - smooth(yy, bot_y, S))
    emis[:] += beam[..., None] * pink * 1.6
    # glow round every light
    glow = cv2.GaussianBlur(emis, (0, 0), S * 0.006) * 1.5 + cv2.GaussianBlur(emis, (0, 0), S * 0.025) * 1.2
    out = rgb + emis * 0.8
    aa = np.clip(a + np.clip(glow.max(-1), 0, 1) * 0.9, 0, 1)
    out = (out * a[..., None] + glow) / np.maximum(aa[..., None], 1e-3)
    return np.dstack([out, aa])


def sky_furon_mothership():
    """dusk over the town, the mothership hanging high in the sky"""
    img = sky_gradient([(-5, col(30, 20, 40)), (0, col(240, 140, 120)), (6, col(190, 110, 150)), (20, col(90, 80, 150)),
                        (50, col(40, 50, 110)), (90, col(18, 22, 60))])
    img = stars(img, 5000, seed=311, mag=0.6)
    tex = tile_noise(1024, 8, 4, 0.55, 312)
    cl, d = cloud_plane(tex, 380, 1.0)
    dens = smooth(cl, 0.58, 0.82) * smooth(np.degrees(EL), 0.5, 6)
    toward = np.exp(-(ang_to(250, 3) / 1.2) ** 2)
    under = lerp(np.array([0.45, 0.3, 0.5]), np.array([1.0, 0.6, 0.5]), toward[..., None])
    img = lerp(img, under, dens[..., None] * 0.8)
    img = sun_disc(img, 250, 2, 1.2, (1.0, 0.7, 0.5), 0.6, 9, 6)
    ship = jellyship_canvas(2048)
    # (seen through some air: a touch of the sky's colour over it)
    ship[..., :3] = ship[..., :3] * 0.9 + np.array([0.06, 0.05, 0.1], np.float32)
    img = gnomonic_paste(img, ship, 40, 48, 62)
    # the beam's pink lighting the haze below it
    img = img + (np.exp(-(ang_to(40, 22) / 0.3) ** 2) * 0.12)[..., None] * np.array([1.0, 0.3, 0.8])
    return below_horizon(img, (0.04, 0.03, 0.05))


def sky_calibration():
    """for checking how the sky's own sphere lays a picture: labelled lines every 30 degrees"""
    img = sky_gradient([(-90, col(60, 20, 20)), (0, col(40, 40, 40)), (90, col(20, 30, 70))])
    out = (img * 255).astype(np.uint8).copy()
    for k in range(0, 360, 30):
        x = int(k / 360 * W)
        cv2.line(out, (x, 0), (x, H), (255, 255, 0) if k else (255, 0, 0), 6)
        for e in (-30, 0, 30, 60):
            y = int((90 - e) / 180 * H)
            cv2.putText(out, "AZ %d EL %d" % (k, e), (x + 12, y - 12), cv2.FONT_HERSHEY_SIMPLEX, 2.0, (255, 255, 255), 5, cv2.LINE_AA)
    for e in range(-60, 90, 30):
        y = int((90 - e) / 180 * H)
        cv2.line(out, (0, y), (W, y), (0, 255, 0) if e == 0 else (180, 180, 180), 8 if e == 0 else 3)
    cv2.putText(out, "UP (zenith)", (W // 2 - 300, 90), cv2.FONT_HERSHEY_SIMPLEX, 3, (255, 255, 255), 8, cv2.LINE_AA)
    cv2.putText(out, "HORIZON", (W // 2 - 200, H // 2 - 30), cv2.FONT_HERSHEY_SIMPLEX, 3, (0, 255, 0), 8, cv2.LINE_AA)
    return out.astype(np.float32) / 255.0


SKIES = {
    "Mothership_Overhead": (sky_mothership, 1.1),
    "Aurora_Night": (sky_aurora, 1.2),
    "Thunderstorm": (sky_storm, 1.0),
    "Golden_Sunset": (sky_sunset, 1.0),
    "Pastel_Sunrise": (sky_sunrise, 1.0),
    "Blood_Moon": (sky_blood_moon, 1.1),
    "Twin_Moons": (sky_twin_moons, 1.1),
    "Pulp_Ringed_Planet": (sky_pulp_planet, 1.0),
    "Winter_Overcast": (sky_winter, 1.0),
    "Autumn_Afternoon": (sky_autumn, 1.0),
    "Furon_Nebula": (sky_furon_nebula, 1.1),
    "Distant_Storm_Dusk": (sky_distant_storm_dusk, 1.05),
    "Storm_Front": (sky_storm_front, 1.0),
    "Gathering_Storm": (sky_gathering_storm, 1.0),
    "Furon_Mothership_Dusk": (sky_furon_mothership, 1.05),
    "Calibration_Grid": (sky_calibration, None),
}

if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out, exist_ok=True)
    names = sys.argv[2:] or list(SKIES)
    for name in names:
        fn, exp = SKIES[name]
        img = fn()
        if exp is not None:
            img = tonemap(img, exp)
        # (the top half only, mirrored: see W, H above)
        img = np.ascontiguousarray(np.clip(img, 0, 1)[:HH, ::-1])
        # (a little crispness: the noise the clouds are made from is soft at this size)
        if name != "Calibration_Grid":
            blur = cv2.GaussianBlur(img, (0, 0), 3.0)
            img = np.clip(img + (img - blur) * 0.6, 0, 1)
        dither_save(img, os.path.join(out, name + ".png"))
        print("made", name)
