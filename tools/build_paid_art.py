"""Cuts the payment counter art out of assets/source/paid.png.

Removes the device frame, clears what the app draws live, extends the picture
for taller screens, and cuts out the turtle, presents and buttons. Run from
the project root:  python3 tools/build_paid_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/payment/presentation/payment_scene.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw

SRC, OUT = 'assets/source/paid.png', 'assets/images/paid/'
X0, Y0, X1, Y1 = 17, 14, 1821, 836  # picture area inside the drawn frame
TOP, BOTTOM = 255, 120
os.makedirs(OUT, exist_ok=True)
src = np.asarray(Image.open(SRC).convert('RGB')).astype(np.float32)


def save(im, name):
    if not isinstance(im, Image.Image):
        im = Image.fromarray(im.clip(0, 255).astype(np.uint8))
    im.save(f'{OUT}{name}.webp', quality=92, method=4)


def hfill(a, l, t, r, b, blur=1.5):
    """Wipes a box by blending each row from its left edge to its right."""
    lc, rc = a[t:b, l - 3:l].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), blur)


def patch(a, box, name):
    """A piece of the picture, feathered so it melts back into the scene."""
    l, t, r, b = box
    e = np.zeros((b - t, r - l), np.float32)
    e[4:-4, 4:-4] = 255
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)
    im.putalpha(Image.fromarray(cv2.GaussianBlur(e, (0, 0), 1.6).astype(np.uint8)).resize(im.size, Image.LANCZOS))
    save(im, name)


def pill(a, box, rad, name):
    l, t, r, b = box
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)
    m = Image.new('L', (im.width * 2, im.height * 2))
    ImageDraw.Draw(m).rounded_rectangle((3, 3, m.width - 4, m.height - 4), rad * 4, fill=255)
    im.putalpha(m.resize(im.size, Image.LANCZOS))
    save(im, name)


# ------------------------------------------------------------ cut-outs
a = src.copy()
R = 134  # carry each row on past the rounded corners
for y in range(Y0, Y1):
    d = max(Y0 + R - y, y - (Y1 - 1 - R), 0)
    ins = int(np.ceil(R - np.sqrt(max(R * R - d * d, 0)))) + (4 if d else 0)
    a[y, :X0 + ins] = a[y, X0 + ins:X0 + ins + 3].mean(0)
    a[y, X1 - ins:] = a[y, X1 - ins - 3:X1 - ins].mean(0)

TURTLE, GIFT, TITLE, BUTTON = (132, 340, 424, 676), (890, 440, 1202, 662), (706, 104, 1222, 200), (1232, 475, 1722, 643)
patch(a, TURTLE, 'tutu')
patch(a, GIFT, 'gift')
patch(a, TITLE, 'complete')
pill(a, BUTTON, 83, 'thanks')
b = a.copy()
hfill(b, 1370, 518, 1676, 592)
pill(b, BUTTON, 83, 'done')
pill(a, (69, 26, 172, 127), 50, 'home')

# --------------------------------------------------------------- plate
# Words and numbers.
for box in ((300, 54, 570, 98), (1446, 54, 1498, 96), (1654, 54, 1706, 96), (700, 420, 758, 462)):
    hfill(a, *box)


def hold(l, t, r, b, x):
    """Wipes a box with the colours of column x, melting into its right edge."""
    lc, rc = a[t:b, x:x + 5].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.clip((np.arange(l, r) - r + 60) / 60, 0, 1)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), 2)


def settle(l, t, r, b):
    """Softens the step a wiped box leaves above and below itself."""
    a[t:b, l:r] = cv2.GaussianBlur(a[t - 12:b + 12, l:r], (1, 0), sigmaX=.01, sigmaY=5)[12:-12]


hfill(a, 214, 216, 440, 278)
settle(226, 206, 428, 288)
hold(724, 226, 1226, 356, 1236)
hold(672, 312, 730, 356, 1236)
settle(740, 224, 1220, 236)
# The ribbon is bent: carry its clean ends along the bend.
bend = lambda x: ((x - 964) / 264) ** 2
rows = np.linspace(0, 1, 60)
end = lambda x: np.stack([np.interp(99 + 30 * bend(x) + rows * (82 - 8 * bend(x)), np.arange(len(a)), a[:, x, c]) for c in range(3)], -1)
prof = np.mean([end(x) for x in (*range(698, 705), *range(1224, 1231))], 0)
for x in range(700, 1230):
    t, b = 99 + 30 * bend(x), 181 + 22 * bend(x)
    y = np.arange(int(t) + 7, int(b) - 5)
    v = (y - t) / (b - t)
    k = np.clip(np.minimum(y - y[0], y[-1] - y) / 4, 0, 1)[:, None] * min(1, (x - 699) / 8, (1230 - x) / 8)
    new = np.stack([np.interp(v, rows, prof[:, c]) for c in range(3)], -1)
    a[y, x] = a[y, x] * (1 - k) + new * k

# Behind the turtle: shop, then floor, then counter.
a[452:522, 139:170] = a[446:452, 139:170].mean(0)
a[522:552, 136:170] = a[522:552, 130:135].mean(1, keepdims=True)
hold(190, 346, 368, 396, 464)
hold(172, 372, 368, 396, 464)
hold(169, 394, 368, 456, 464)
hold(169, 452, 422, 552, 464)
edge = a[550:610, 130:135].mean(1, keepdims=True)
hold(136, 550, 422, 610, 464)
k = np.clip((np.arange(136, 260) - 136) / 124, 0, 1)[None, :, None]
a[550:610, 136:260] = edge * (1 - k) + a[550:610, 136:260] * k
for l, t, r, b, sx, sy in ((134, 450, 146, 524, 3, .01), (134, 514, 178, 560, 2, 4), (164, 395, 176, 552, 2.5, .01)):
    a[t:b, l:r] = cv2.GaussianBlur(a[t - 9:b + 9, l - 9:r + 9], (0, 0), sigmaX=sx, sigmaY=sy)[9:-9, 9:-9]
hfill(a, 172, 606, 374, 672, .8)
# Behind the presents.
hfill(a, 1020, 448, 1192, 504, 3)
hfill(a, 924, 500, 1192, 548, 3)
hfill(a, 897, 545, 1192, 610, 3)
hfill(a, 897, 606, 1198, 656, .8)
# Behind the button; the shelf's post carries on down.
hfill(a, 1204, 438, 1262, 492, 2)
a[474:562, 1662:1692] = a[466:472, 1662:1692].mean(0)
hfill(a, 1692, 474, 1727, 562, 1)
a[472:562, 1204:1662] = a[472:562, 1199:1204].mean(1, keepdims=True)
hfill(a, 1204, 560, 1727, 611, 3)
hfill(a, 1206, 606, 1727, 652, .8)
settle(1210, 466, 1540, 482)

core = a[Y0:Y1, X0:X1].copy()
CH, CW, _ = core.shape
leaves = np.asarray(Image.open('assets/source/leaves.png').convert('RGB')).astype(np.float32)
g = ((leaves[..., 1] > leaves[..., 2] + 40) & (leaves[..., 1] > leaves[..., 0] + 12)).astype(np.uint8)
g = cv2.morphologyEx(g, cv2.MORPH_CLOSE, np.ones((5, 5), np.uint8)) * 255

core[:4] = core[4:7].mean(0)
floor = np.median(core[-8:, 400:1400].reshape(-1, 3), 0)
Z = 4
fl = Image.new('RGB', (CW * Z, BOTTOM * Z), tuple(int(v) for v in floor))
dr = ImageDraw.Draw(fl)
lc = tuple(int(v) for v in floor * np.array([.94, .86, .9]))
for x in range(-90, CW + 200, 172):
    dr.line([(x * Z, 0), ((x + (x - CW / 2) / 420 * BOTTOM) * Z, BOTTOM * Z)], fill=lc, width=7)
for y in (26, 88):
    dr.line([(0, y * Z), (CW * Z, y * Z)], fill=lc, width=7)
down = np.asarray(fl.resize((CW, BOTTOM), Image.LANCZOS)).astype(np.float32)
k = np.linspace(1, 0, 24)[:, None, None]
down[:24] = down[:24] * (1 - k) + core[-3:].mean(0) * k
top = core[0].copy()  # the awning's stripes, right across
for x in range(121, -1, -1):
    top[x] = top[x + 145]
for x in range(1592, CW):
    top[x] = top[x - 150]
plate = np.concatenate([np.repeat(top[None], TOP, 0), core, down])
hang = cv2.resize(leaves, None, fx=1.2, fy=1.2, interpolation=cv2.INTER_CUBIC)[::-1]
k = cv2.GaussianBlur((cv2.resize(g, None, fx=1.2, fy=1.2)[::-1] > 127).astype(np.float32), (0, 0), .9)[..., None]
h, w = hang.shape[:2]
for y in range(TOP + 8 - h, -h, -45):
    c, q = hang[max(-y, 0):], k[max(-y, 0):]
    y = max(y, 0)
    plate[y:y + len(c), :w] = plate[y:y + len(c), :w] * (1 - q) + c * q
    plate[y:y + len(c), CW - w:] = plate[y:y + len(c), CW - w:] * (1 - q[:, ::-1]) + c[:, ::-1] * q[:, ::-1]
for bottom, z in ((TOP + CH, 1.05), (TOP + CH + 40, 1.25), (TOP + CH + 80, 1.45), (TOP + CH + BOTTOM, 1.7)):  # bushes in both corners
    c = cv2.resize(leaves, None, fx=z, fy=z, interpolation=cv2.INTER_CUBIC)
    k = cv2.GaussianBlur((cv2.resize(g, None, fx=z, fy=z) > 127).astype(np.float32), (0, 0), .9)[..., None]
    h, w = c.shape[:2]
    plate[bottom - h:bottom, :w] = plate[bottom - h:bottom, :w] * (1 - k) + c * k
    plate[bottom - h:bottom, CW - w:] = plate[bottom - h:bottom, CW - w:] * (1 - k[:, ::-1]) + c[:, ::-1] * k[:, ::-1]
save(plate, 'scene')
print('scene', plate.shape)
