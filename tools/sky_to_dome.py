"""Turn a normal 360 panorama (equirectangular, 2:1, horizon across the middle) into the layout
the game's sky dome wants: only the sky half, stretched to the full height, mirrored left-right
(the dome is seen from inside). Without this the picture's horizon shows half way up the sky.

python3 sky_to_dome.py <in picture> <out picture> [width]      (width default 8192)
"""
import sys
import cv2

src, dst = sys.argv[1], sys.argv[2]
w = int(sys.argv[3]) if len(sys.argv) > 3 else 8192
im = cv2.imread(src, cv2.IMREAD_COLOR)
h = im.shape[0]
top = im[: h // 2, ::-1]
out = cv2.resize(top, (w, w // 2), interpolation=cv2.INTER_CUBIC)
if dst.lower().endswith((".jpg", ".jpeg")):
    cv2.imwrite(dst, out, [cv2.IMWRITE_JPEG_QUALITY, 93])
else:
    cv2.imwrite(dst, out)
print("made", dst, out.shape[1], "x", out.shape[0])
