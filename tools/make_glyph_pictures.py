"""Draw single letters as pictures for the loading screen's words (Mods/OverkillCoop/Glyphs):
the Dusk Demon font (the IN!/OUT! words' font), each character in two colours - white (c) for the
loading lines, pink for the Free Love line - with a dark outline.
python3 make_glyph_pictures.py <font.otf> <out dir> [height]
Writes c<code>.png (white) and p<code>.png (pink) per character, and glyphs.txt
(<code> <width> <height> <advance> per line: the next letter starts <advance> pixels on, so
the slanted letters overlap a little, as the font sets them)."""
import os, sys
from PIL import Image, ImageDraw, ImageFont
font_path, out = sys.argv[1], sys.argv[2]
size = int(sys.argv[3]) if len(sys.argv) > 3 else 30
CHARS = "".join(chr(c) for c in range(33, 127))
os.makedirs(out, exist_ok=True)
font = ImageFont.truetype(font_path, size)
COLS = {"c": ((255, 255, 255), (205, 215, 225), (10, 15, 25)), "p": ((255, 150, 210), (235, 70, 160), (60, 5, 35))}
asc, desc = font.getmetrics()
H = asc + desc + 12
index = []
for ch in CHARS + " ":
    code = ord(ch)
    if ch == " ":
        W = max(6, size // 3)
        for k in COLS:
            Image.new("RGBA", (W, H), (0, 0, 0, 0)).save(os.path.join(out, f"{k}{code}.png"))
        index.append(f"{code} {W} {H} {W}")
        continue
    adv = font.getlength(ch)
    bb = font.getbbox(ch, stroke_width=3)
    W = int(max(adv, bb[2]) - min(0, bb[0])) + 8
    ox = 4 - min(0, bb[0])
    for k, (top, bot, edge) in COLS.items():
        img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.text((ox, 6), ch, font=font, fill=(0, 0, 0, 0), stroke_width=3, stroke_fill=edge + (255,))
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).text((ox, 6), ch, font=font, fill=255)
        grad = Image.new("RGBA", (W, H))
        gd = ImageDraw.Draw(grad)
        for y in range(H):
            t = min(1, max(0, (y - 6) / max(1, asc)))
            gd.line([(0, y), (W, y)], fill=tuple(int(top[j] + (bot[j] - top[j]) * t) for j in range(3)) + (255,))
        img.paste(grad, (0, 0), mask)
        img.save(os.path.join(out, f"{k}{code}.png"))
    index.append(f"{code} {W} {H} {int(round(adv)) + 2}")
open(os.path.join(out, "glyphs.txt"), "w").write("\n".join(index) + "\n")
print(len(index), "characters")
