"""Draw the words shown over people's heads as pictures (Mods/OverkillCoop/Words):
the Dusk Demon font, in the Destroy All Humans! logo's colours (a yellow-to-orange fill,
a dark brown outline, a red-brown drop shadow down and to the left).
python3 make_word_pictures.py <font.otf> <out dir>"""
import os, sys
from PIL import Image, ImageDraw, ImageFont
font_path, out = sys.argv[1], sys.argv[2]
WORDS = ("BERSERK OVERLOAD BOUNCY BURNING SCARED GROOVY FROZEN FLOATING TETHERED LIMP SMITTEN "
         "STUNNED SHOVED PUPPET DISLOCATED MARKED IN OUT THROW DROP DEAD").split()
os.makedirs(out, exist_ok=True)
font = ImageFont.truetype(font_path, 110)
TOP, BOT = (255, 214, 40), (247, 160, 25)
index = []
for w in WORDS:
    txt = w + "!"   # (every word shouts, as the logo does)
    bb = font.getbbox(txt, stroke_width=6)
    W, H = bb[2] - bb[0] + 40, bb[3] - bb[1] + 40
    ox, oy = 20 - bb[0], 20 - bb[1]
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.text((ox - 5, oy + 7), txt, font=font, fill=(150, 35, 20, 255), stroke_width=6, stroke_fill=(150, 35, 20, 255))
    d.text((ox, oy), txt, font=font, fill=(0, 0, 0, 0), stroke_width=6, stroke_fill=(70, 18, 10, 255))
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).text((ox, oy), txt, font=font, fill=255)
    grad = Image.new("RGBA", (W, H))
    gd = ImageDraw.Draw(grad)
    y0, y1 = oy + bb[1], oy + bb[3]
    for y in range(H):
        t = min(1, max(0, (y - y0) / max(1, y1 - y0)))
        gd.line([(0, y), (W, y)], fill=tuple(int(TOP[k] + (BOT[k] - TOP[k]) * t) for k in range(3)) + (255,))
    img.paste(grad, (0, 0), mask)
    img.save(os.path.join(out, w + ".png"))
    index.append(f"{w} {W} {H}")
open(os.path.join(out, "words.txt"), "w").write("\n".join(index) + "\n")
print(len(WORDS), "words")
