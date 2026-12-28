"""Cuts the "Level Complete" art out of assets/source/reward.png.

Removes the phone frame and notch, clears what the app draws live, extends
the picture for taller screens, and cuts out the panda, stars and buttons.
Run from the project root:  python3 tools/build_reward_art.py
Needs Pillow, numpy and opencv-python-headless.
Coordinates match lib/features/game/presentation/reward_scene.dart.
"""
import os

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SRC, OUT = 'assets/source/reward.png', 'assets/images/reward/'
X0, Y0, X1, Y1 = 25, 16, 1816, 829  # picture area inside the drawn frame
TOP, BOTTOM = 255, 120
os.makedirs(OUT, exist_ok=True)
srcim = Image.open(SRC).convert('RGB')
src = np.asarray(srcim).astype(np.float32)
H, W, _ = src.shape
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)


def save(im, name):
    im.save(f'{OUT}{name}.webp', quality=92, method=4)


def hfill(a, l, t, r, b, blur=2):
    lc, rc = a[t:b, l - 3:l].mean(1, keepdims=True), a[t:b, r:r + 3].mean(1, keepdims=True)
    k = np.linspace(0, 1, r - l)[None, :, None]
    a[t:b, l:r] = cv2.GaussianBlur((lc * (1 - k) + rc * k).astype(np.float32), (0, 0), blur)


def patch(a, box, name, cut=None):
    """A piece of the picture, feathered so it melts back into the scene."""
    l, t, r, b = box
    e = np.zeros((b - t, r - l), np.float32)
    e[4:-4, 4:-4] = 1
    if cut:
        cut(e, l, t)
    im = Image.fromarray(a[t:b, l:r].clip(0, 255).astype(np.uint8)).resize(((r - l) * 2, (b - t) * 2), Image.LANCZOS)
    im.putalpha(Image.fromarray((cv2.GaussianBlur(e, (0, 0), 1.6) * 255).astype(np.uint8)).resize(im.size, Image.LANCZOS))
    save(im, name)


def star(box, name):
    Z = 3
    im = srcim.crop(box)
    im = im.resize((im.width * Z, im.height * Z), Image.LANCZOS)
    bg = np.pad(np.asarray(im).min(-1) > 140, 1, constant_values=True).astype(np.uint8)
    _, lab = cv2.connectedComponents(bg, connectivity=4)
    fg = (lab != lab[0, 0]).astype(np.uint8)
    n, lab, st, _ = cv2.connectedComponentsWithStats(fg)
    fg = (lab == 1 + st[1:, 4].argmax())[1:-1, 1:-1].astype(np.uint8)
    im.putalpha(Image.fromarray(cv2.erode(fg, np.ones((3, 3), np.uint8)) * 255).filter(ImageFilter.GaussianBlur(1)))
    save(im, name)


# ------------------------------------------------------------ cut-outs
star((932, 266, 1087, 418), 'star_l')
star((1090, 251, 1253, 411), 'star_m')
star((1257, 266, 1412, 418), 'star_r')


def panda(e, l, t):
    e[:303 - t, :440 - l] = 0  # bubble tail
    e[726 - t:, :425 - l] = 0  # present
    e[684 - t:726 - t, :433 - l] = 0
    e[620 - t:684 - t, :406 - l] = 0
    e[540 - t:620 - t, :370 - l] = 0  # basket
    e[405 - t:, :318 - l] = 0  # sparkles
    e[405 - t:480 - t, 646 - l:] = 0


patch(src, (300, 286, 676, 760), 'milo', panda)
patch(src, (778, 550, 1130, 700), 'home')
patch(src, (1136, 550, 1572, 700), 'next')
a = src.copy()
hfill(a, 1276, 590, 1526, 646, 1)
patch(a, (1136, 550, 1572, 700), 'again')
# Banner without its words, for free shopping: carry its ends across.
a = src.copy()
curve = lambda x: ((x - 1176) / 240) ** 2 * 26
ends = [np.mean([[src[int(round(131 + v + curve(x)))][x] for v in range(91)] for x in range(x0, x0 + 8)], 0) for x0 in (922, 1424)]
for x in range(928, 1428):
    k = (x - 928) / 500
    w = min(1, (x - 927) / 6, (1428 - x) / 6)
    y = int(round(131 + curve(x)))
    v = np.minimum(1, np.minimum(np.arange(91) / 3, (90 - np.arange(91)) / 5))[:, None] * w
    a[y:y + 91, x] = a[y:y + 91, x] * (1 - v) + (ends[0] * (1 - k) + ends[1] * k) * v


def banner(e, l, t):
    e[:142 - t, 1110 - l:1232 - l] = 0  # crown


patch(a, (918, 130, 1438, 256), 'banner', banner)

# --------------------------------------------------------------- scene
# 1. Frame: mirror the picture outwards across the rounded edge.
R = 134
cx, cy = np.clip(xx, X0 + R, X1 - R), np.clip(yy, Y0 + R, Y1 - R)
dx, dy = xx - cx, yy - cy
d = np.hypot(dx, dy)
k = np.where(d > R - 4, (2 * (R - 4) - d) / np.maximum(d, 1), 1)
# The top corners sit next to the counters, so hold the edge colour there.
k = np.where((d > R - 6) & (yy < H / 2), (R - 6) / np.maximum(d, 1), k)
a = src[np.clip(cy + dy * k, 0, H - 1).round().astype(int), np.clip(cx + dx * k, 0, W - 1).round().astype(int)]

# 2. Notch: the shelf beside it, mirrored, melting into the strip on its left.
t, b, l, r = 286, 556, 50, 131
mir = a[t:b, r:r + (r - l)][:, ::-1].copy()
fill = a.copy()
hfill(fill, l, t, r, b, 3)
k = np.clip((np.arange(r - l) - 4) / 34, 0, 1)[None, :, None]
k = k * np.clip((522 - np.arange(t, b)) / 16, 0, 1)[:, None, None]  # the basket starts below
a[t:b, l:r] = fill[t:b, l:r] * (1 - k) + mir * k

# 3. Panda: the plain wall and floor behind it.
right = a[:, 716:723].mean(1)
right[540:] = a[540:, 676:704].mean(1)
left = a[:, 296:300].mean(1)
left[395:500] = a[395:500, 317:320].mean(1)
left[492:] = right[492:]
q = np.linspace(0, 1, 60)[:, None]
left[372:432] = left[370] * (1 - q) + left[434] * q  # past the ear
left, right = (cv2.GaussianBlur(v[:, None].astype(np.float32), (1, 0), sigmaX=.01, sigmaY=4) for v in (left, right))
k = np.clip((np.arange(W) - 310) / 390, 0, 1)[None, :, None]
back = left * (1 - k) + right * k
m = np.zeros((H, W), np.float32)
for l, t, r, b in ((300, 304, 670, 405), (505, 287, 670, 305), (306, 396, 646, 408), (319, 405, 646, 480), (319, 478, 672, 540), (370, 540, 672, 620),
                   (406, 620, 672, 684), (432, 684, 660, 726), (424, 726, 660, 764)):
    m[t:b, l:r] = 1
m = cv2.GaussianBlur(m, (0, 0), 1)[..., None]
a = a * (1 - m) + back * m
for y in range(655, 764):  # leftovers of the panda along the present's edge
    row = a[y, 408:440]
    dark = (row.max(-1) < 120) | ((row[:, 1] > row[:, 0] + 8) & (row[:, 0] < 150))
    row[cv2.dilate(dark.astype(np.uint8)[None], np.ones((1, 5), np.uint8))[0] > 0] = back[y, 440]
floor = Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((W * 2, H * 2), Image.LANCZOS)
dr = ImageDraw.Draw(floor)
for x0, x1 in ((640, 532), (560, 440)):
    dr.line([(x0 * 2, 672 * 2), (x1 * 2, 764 * 2)], fill=(236, 178, 160), width=5)
floor = np.asarray(floor.resize((W, H), Image.LANCZOS)).astype(np.float32)
q = np.clip((yy - 650) / 40, 0, 1) * np.clip((xx - 436) / 8, 0, 1) * np.clip((664 - xx) / 8, 0, 1) * (yy < 764)
a = a * (1 - q[..., None]) + floor * q[..., None]
g = np.clip((yy - 655) / 108, 0, 1) * (m[..., 0] > 0)  # deepen towards the front like the tiles
a -= (g * np.clip((xx - 424) / 20, 0, 1))[..., None] * np.clip(a[760:761, 500:501] - a[768:772, 480:600].mean((0, 1)), -20, 60)
sh = np.exp(-(((xx - 525) / 92) ** 2 + ((yy - 742) / 15) ** 2)) * .3 * np.clip((xx - 432) / 6, 0, 1)
a = a * (1 - sh[..., None]) + np.array([170, 90, 100]) * sh[..., None]

# 4. Words, stars and buttons.
for box in ((208, 42, 562, 92), (296, 200, 692, 256), (1452, 44, 1514, 88), (1646, 44, 1706, 88), (1030, 450, 1410, 508),
            (1140, 251, 1204, 267), (1104, 267, 1240, 291), (980, 266, 1038, 291), (1304, 266, 1362, 291), (924, 290, 1422, 429), (774, 548, 1576, 702)):
    hfill(a, *box)

core = a[Y0:Y1, X0:X1]
CH, CW, _ = core.shape
green = lambda c: (c[..., 1] > c[..., 2] + 30) & (c[..., 1] > c[..., 0] - 12)

# 5. Taller: a big awning above the leaves, like the shops at the sides.
up = np.repeat(core[:2].mean(0)[None], TOP, 0)
Z, sw, edge = 3, CW / 16, TOP - 9
im = Image.fromarray(up.clip(0, 255).astype(np.uint8)).resize((CW * Z, TOP * Z), Image.BICUBIC)
dr = ImageDraw.Draw(im)
for i in range(16):
    x0, x1 = i * sw, (i + 1) * sw
    c = (250, 66, 122) if i % 2 == 0 else (255, 240, 240)
    e = (206, 34, 92) if i % 2 == 0 else (236, 196, 204)
    dr.rounded_rectangle([x0 * Z, -90, x1 * Z, edge * Z], sw * .46 * Z, fill=e)
    dr.rounded_rectangle([x0 * Z, -90, x1 * Z, (edge - 7) * Z], sw * .46 * Z, fill=c)
    dr.rectangle([x0 * Z, 0, x1 * Z, (edge - 66) * Z], fill=c)
    dr.line([(x0 * Z, 0), (x0 * Z, (edge - 40) * Z)], fill=(232, 120, 150), width=4)
aw = np.asarray(im.resize((CW, TOP), Image.LANCZOS)).astype(np.float32)
aw[:edge] *= (1 - .16 * np.linspace(1, 0, edge) ** 2)[:, None, None]
up = aw

# 6. More floor: tiles continuing to the same vanishing point.
row = core[-5:].mean(0)
row[:270], row[1470:] = row[270:300].mean(0), row[1440:1470].mean(0)
base = cv2.GaussianBlur(np.repeat(row[None], 3, 0), (0, 0), sigmaX=50, sigmaY=1)[1]
fl = Image.fromarray(np.repeat(base[None], BOTTOM, 0).clip(0, 255).astype(np.uint8)).resize((CW * 4, BOTTOM * 4))
dr = ImageDraw.Draw(fl)
at = lambda x, y: x + (x - 870) / 519 * y
lc = tuple(int(v) for v in base[870] * np.array([.93, .8, .82]))
for i in range(-8, 9):
    x = 870 + 137 * i
    dr.line([(at(x, 0) * 4, 0), (at(x, BOTTOM) * 4, BOTTOM * 4)], fill=lc, width=13)
for y in (34, 112):
    dr.line([(0, y * 4), (CW * 4, y * 4)], fill=lc, width=13)
down = np.asarray(fl.resize((CW, BOTTOM), Image.LANCZOS)).astype(np.float32)
ref = core[::-1][:BOTTOM]
bush = green(ref)
bush[:, 270:1430] = False
bush = cv2.morphologyEx(bush.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8)).astype(np.float32)
k = cv2.GaussianBlur(bush, (0, 0), 1)[..., None]
down = down * (1 - k) + ref * k

plate = np.concatenate([up, core, down])
save(Image.fromarray(plate.clip(0, 255).astype(np.uint8)), 'scene')
