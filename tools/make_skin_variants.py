import sys, os, glob, colorsys
from PIL import Image, ImageOps
import numpy as np
src, out = sys.argv[1], sys.argv[2]
def hue(a, deg):
    import numpy as np
    rgb = a.astype(np.float32)/255
    mx, mn = rgb.max(2), rgb.min(2)
    # rotate hue via YIQ-free matrix rotation (keeps brightness)
    t = np.deg2rad(deg); c, s = np.cos(t), np.sin(t)
    m = np.array([[0.213+c*0.787-s*0.213, 0.715-c*0.715-s*0.715, 0.072-c*0.072+s*0.928],
                  [0.213-c*0.213+s*0.143, 0.715+c*0.285+s*0.140, 0.072-c*0.072-s*0.283],
                  [0.213-c*0.213-s*0.787, 0.715-c*0.715+s*0.715, 0.072+c*0.928+s*0.072]])
    return np.clip(rgb @ m.T, 0, 1)*255
def sat(a, k, bright=1.0):
    g = (a@[0.299,0.587,0.114])[...,None]
    return (g + (a-g)*k) * bright
V = {
 "Hue60":    lambda a: hue(a,60),
 "Hue180":   lambda a: hue(a,180),
 "Hue300":   lambda a: hue(a,300),
 "SwapRG":   lambda a: a[...,[1,0,2]],
 "SwapGB":   lambda a: a[...,[0,2,1]],
 "XRay":     lambda a: 255-np.repeat((a@[0.299,0.587,0.114])[...,None],3,2),
 "Sepia":    lambda a: a@np.array([[0.393,0.769,0.189],[0.349,0.686,0.168],[0.272,0.534,0.131]]).T,
 "Neon":     lambda a: sat(a,2.2,1.1),
 "Pastel":   lambda a: sat(a,0.45)*0.6+255*0.4,
 "Dark":     lambda a: sat(a,1.2,0.45),
 "Inverted": lambda a: 255-a,
 "Hue120":   lambda a: hue(a,120),
 "Hue240":   lambda a: hue(a,240),
 "NoRed":    lambda a: a*[0,1,1],
 "NoGreen":  lambda a: a*[1,0,1],
 "NoBlue":   lambda a: a*[1,1,0],
 "Grey":     lambda a: np.repeat((a@[0.299,0.587,0.114])[...,None],3,2),
 "SwapRB":   lambda a: a[...,::-1],
}
if len(sys.argv) > 3: V = {k: v for k, v in V.items() if k in sys.argv[3].split(",")}
files = [f for f in glob.glob(os.path.join(src,'**','*_c.png'), recursive=True)]
for f in files:
    a = np.asarray(Image.open(f).convert('RGB')).astype(np.float32)
    name = os.path.splitext(os.path.basename(f))[0]
    for v, fn in V.items():
        os.makedirs(os.path.join(out,v), exist_ok=True)
        Image.fromarray(np.clip(fn(a),0,255).astype(np.uint8)).save(os.path.join(out,v,name+'.jpg'), quality=90)
print(len(files), "pictures x", len(V), "variants")
